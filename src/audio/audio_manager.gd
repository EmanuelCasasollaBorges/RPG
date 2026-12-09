extends Node
## Autoload `AudioManager`: única porta do áudio do jogo. Ver `docs/AUDIO_DESIGN.md`.
##
## Os outros módulos pedem um som pelo identificador, nunca pelo arquivo. A música e o ambiente seguem
## a cena que a história anuncia, e nada daqui muda o jogo.

## Mudou um volume ou o silêncio geral.
signal volumes_changed

## Quanto cada canal abaixa, em decibéis.
const SOUND_DUCK: Dictionary[String, float] = {AudioSettings.MUSIC: -8.0}
const PAUSE_DUCK: Dictionary[String, float] = {AudioSettings.MUSIC: -8.0}

const _DUCKED_CHANNELS: Array[String] = [AudioSettings.MUSIC, AudioSettings.AMBIENCE]
## Decibéis por segundo: abaixa depressa e volta devagar.
const _DUCK_SPEED := 60.0
const _RETURN_SPEED := 12.0
## Diferença, em decibéis, que já conta como redução feita.
const _DUCK_TOLERANCE := 0.5
## Tempo para o Godot largar os sons que paravam de tocar, em milissegundos.
const _CLOSE_TIME := 60
const _NO_SCENE := {
	"setting": "", "place": "", "mood": "", "period": "", "music": "", "ambience": "",
	"transition": "smooth",
}

var sounds: SoundPlayer
var music: MusicPlayer
var ambience: AmbiencePlayer

var _cache := StreamCache.new()
var _volumes: Dictionary[String, int] = {}
var _is_muted := false
## Reduções pedidas, por motivo. Vale a maior de cada canal.
var _ducks: Dictionary[String, Dictionary] = {}
var _duck_levels: Dictionary[String, float] = {}
var _scene := _NO_SCENE
## Lista que toca no lugar da trilha, e os eventos que a encerram.
var _flourish := ""
var _flourish_ends: Array = []
var _cues: Dictionary[String, Array] = {}


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	sounds = SoundPlayer.new(_cache)
	music = MusicPlayer.new(_cache)
	ambience = AmbiencePlayer.new(_cache, sounds)
	for player: Node in [sounds, music, ambience]:
		add_child(player)
	for cue: Dictionary in AudioLibrary.get_cues():
		_cues.get_or_add(cue.on.event, []).append(cue)
	GameEvents.published.connect(_on_event_published)
	reload_settings()


## O jogo está fechando: o que ainda toca é encerrado antes de sair da memória.
func _exit_tree() -> void:
	for player: Node in sounds.get_players() + music.get_players() + ambience.get_players():
		player.stop()
	OS.delay_msec(_CLOSE_TIME)


func _process(delta: float) -> void:
	for channel in _DUCKED_CHANNELS:
		var target := get_duck(channel)
		var level: float = _duck_levels.get(channel, 0.0)
		if level != target:
			var speed := _DUCK_SPEED if target < level else _RETURN_SPEED
			_duck_levels[channel] = move_toward(level, target, speed * delta)
			_apply_volume(channel)


## Toca um som que não vem de um lugar do mapa. Um identificador vazio não faz nada.
func play(sound_id: String) -> void:
	_play(sound_id, null)


## Toca um som em um ponto do mapa.
func play_at(sound_id: String, point: Vector2) -> void:
	_play(sound_id, point)


## Toca o som de uma família em um momento, se ela tiver um.
func play_from(set_id: String, moment: String, point: Vector2) -> void:
	_play(AudioLibrary.find_in_set(set_id, moment), point)


## Muda o ponto do mapa de onde o grupo ouve.
func listen_from(point: Vector2) -> void:
	sounds.listening_point = point


## Passa para a música e o ambiente de uma cena, com os campos de `GameEvent.SOUNDSCAPE_CHANGED`.
func set_scene(scene: Dictionary) -> void:
	_scene = scene
	_refresh(AudioSchema.TRANSITIONS.get(scene.transition, -1.0))


## Passa para uma das telas de `AudioSchema.SCREENS`. O que ainda soava do mundo se cala.
func set_screen(screen: String) -> void:
	leave_world()
	set_scene(_NO_SCENE.merged({"setting": screen, "place": screen}, true))


## O mundo fechou: os sons dele e a música de vitória ou derrota não passam para a próxima tela.
func leave_world() -> void:
	sounds.stop_world()
	_flourish = ""


## Toca uma lista, ou `silence`, no lugar da trilha, até `end_flourish` ou um dos eventos de `ends`.
func begin_flourish(playlist_id: String, ends: Array = []) -> void:
	_flourish = playlist_id
	_flourish_ends = ends
	_refresh(-1.0)


func end_flourish() -> void:
	_flourish = ""
	_refresh(-1.0)


## Abaixa canais enquanto `reason` durar. `amounts` tem os decibéis de cada um. Pedir de novo com o
## mesmo motivo só troca os valores: nada se acumula.
func duck(reason: String, amounts: Dictionary) -> void:
	_ducks[reason] = amounts


func release(reason: String) -> void:
	_ducks.erase(reason)


## Verdadeiro enquanto a música ou o ambiente, se estiverem soando, ainda não abaixaram o pedido.
func is_lowering() -> bool:
	for channel in _DUCKED_CHANNELS:
		var level: float = _duck_levels.get(channel, 0.0)
		if level > get_duck(channel) + _DUCK_TOLERANCE and _is_sounding(channel):
			return true
	return false


## Redução que um canal deve ter agora, em decibéis.
func get_duck(channel: String) -> float:
	var lowest := 0.0
	for amounts: Dictionary in _ducks.values():
		lowest = minf(lowest, amounts.get(channel, 0.0))
	if sounds.is_ducking():
		lowest = minf(lowest, SOUND_DUCK.get(channel, 0.0))
	if get_tree().paused:
		lowest = minf(lowest, PAUSE_DUCK.get(channel, 0.0))
	return lowest


func get_volume(channel: String) -> int:
	return _volumes[channel]


func set_volume(channel: String, volume: int) -> void:
	_volumes[channel] = clampi(volume, 0, AudioSettings.MAX_VOLUME)
	_apply_volume(channel)
	_keep_settings()


func is_muted() -> bool:
	return _is_muted


func set_muted(muted: bool) -> void:
	_is_muted = muted
	_apply_volume(AudioSettings.MASTER)
	_keep_settings()


func restore_default_volumes() -> void:
	_volumes = AudioSettings.DEFAULTS.duplicate()
	_is_muted = false
	for channel in AudioSettings.CHANNELS:
		_apply_volume(channel)
	_keep_settings()


## Lê de novo as preferências gravadas.
func reload_settings() -> void:
	_volumes = AudioSettings.load_volumes()
	_is_muted = AudioSettings.load_muted()
	for channel in AudioSettings.CHANNELS:
		_apply_volume(channel)
	volumes_changed.emit()


## Faixa que toca agora, com `title` e `author`, ou vazio em silêncio.
func get_current_track() -> Dictionary:
	return AudioLibrary.find_track(music.track_id) if music.is_sounding() else {}


func _play(sound_id: String, at: Variant) -> void:
	if sound_id.is_empty():
		return
	var sound := AudioLibrary.find_sound(sound_id)
	if sound.is_empty():
		push_warning("O som '%s' não existe." % sound_id)
	sounds.play(sound, at)


func _refresh(fade: float) -> void:
	if _flourish.is_empty():
		music.play(_choose("music", _scene.setting), fade)
	else:
		music.play("" if _flourish == AudioSchema.SILENCE else _flourish, fade)
	ambience.play(_choose("ambience", _scene.place), fade)
	_set_echo(AudioLibrary.find_ambience(ambience.ambience_id).get("echo", 0))


## Música ou ambiente da cena: o que a campanha pediu ou, sem pedido, o do lugar.
func _choose(kind: String, setting: String) -> String:
	if _scene[kind] == AudioSchema.SILENCE:
		return ""
	if not _scene[kind].is_empty():
		return _scene[kind]
	return AudioLibrary.choose(kind, setting, _scene.mood, _scene.period)


func _set_echo(percentage: int) -> void:
	var bus := AudioServer.get_bus_index(AudioSchema.BUSES[AudioSettings.EFFECTS])
	AudioServer.set_bus_effect_enabled(bus, 0, percentage > 0)
	var reverb := AudioServer.get_bus_effect(bus, 0) as AudioEffectReverb
	reverb.wet = percentage / 100.0


func _apply_volume(channel: String) -> void:
	var bus := AudioServer.get_bus_index(AudioSchema.BUSES[channel])
	var volume := _volumes[channel]
	# Ao quadrado, cada passo do volume parece ter o mesmo tamanho.
	var level := pow(volume / float(AudioSettings.MAX_VOLUME), 2.0)
	AudioServer.set_bus_mute(
		bus, volume == 0 or (channel == AudioSettings.MASTER and _is_muted)
	)
	AudioServer.set_bus_volume_linear(bus, level * db_to_linear(_duck_levels.get(channel, 0.0)))


func _is_sounding(channel: String) -> bool:
	if _is_muted or _volumes[AudioSettings.MASTER] == 0 or _volumes[channel] == 0:
		return false
	if channel == AudioSettings.MUSIC:
		return music.is_sounding()
	return not ambience.get_playing_beds().is_empty()


func _keep_settings() -> void:
	AudioSettings.save(_volumes, _is_muted)
	volumes_changed.emit()


func _on_event_published(event: GameEvent) -> void:
	match event.type:
		GameEvent.SOUNDSCAPE_CHANGED:
			set_scene(event.data)
		GameEvent.SOUND_REQUESTED:
			play(event.data.sound)
	if not _flourish.is_empty() and _flourish_ends.any(event.matches):
		end_flourish()
	for cue: Dictionary in _cues.get(event.type, []):
		if event.matches(cue.on):
			play(cue.sound)
			if not cue.music.is_empty():
				begin_flourish(cue.music, cue.until)
