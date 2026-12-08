class_name SoundPlayer
extends Node
## Toca os sons curtos, com variações, prioridades e limites para que nada se acumule.
##
## Os do mundo param com o jogo pausado e continuam depois. Os dos menus nunca param.

signal played(id: String)

## Quantos sons tocam ao mesmo tempo, ao todo.
const MAX_VOICES := 24
## Distância do ponto de escuta em que um som no mapa começa a enfraquecer e em que chega ao mínimo.
## Ele nunca some: o que acontece fora da tela ainda precisa ser ouvido.
const NEAR := 320.0
const FAR := 1100.0
const FAR_LEVEL := 0.35

## O Godot divide por dois um som no centro da tela.
const _CENTER_GAIN := 2.0
const _PANNING := 0.6

var listening_point := Vector2.ZERO

var _cache: StreamCache
var _voices: Array[_Voice] = []
var _last_times: Dictionary[String, float] = {}
var _last_variations: Dictionary[String, int] = {}
## Tempo próprio, em milissegundos.
var _clock := 0.0
var _world_players := Node.new()
var _menu_players := Node.new()


class _Voice:
	var id := ""
	var group := ""
	var priority := 0
	var ducks := false
	var is_menu := false
	## Um `AudioStreamPlayer` ou, se vier de um ponto do mapa, um `AudioStreamPlayer2D`.
	var player: Node


func _init(cache: StreamCache) -> void:
	_cache = cache
	process_mode = PROCESS_MODE_ALWAYS
	_world_players.process_mode = PROCESS_MODE_PAUSABLE
	add_child(_world_players)
	add_child(_menu_players)


func _process(delta: float) -> void:
	_clock += delta * 1000.0


## Toca um som de `AudioLibrary`. `at` é um ponto do mapa, ou `null` se ele não vier de um lugar, e
## `gain` se soma ao volume dele. Retorna falso se não tocou.
func play(sound: Dictionary, at: Variant = null, gain := 0.0) -> bool:
	if sound.is_empty() or not _is_due(sound):
		return false
	var priority := AudioSchema.PRIORITIES.find(sound.priority)
	if _count(sound.id) >= sound.voices or not _clear_group(sound.group, priority):
		return false
	var variation := _pick_variation(sound)
	var stream := _cache.get_stream(AudioLibrary.get_files(sound)[variation])
	if stream == null or not _make_room(priority):
		return false
	_last_times[sound.id] = _clock
	_last_variations[sound.id] = variation

	var voice := _Voice.new()
	voice.id = sound.id
	voice.group = sound.group
	voice.priority = priority
	voice.ducks = sound.ducks
	voice.is_menu = sound.channel == AudioSettings.INTERFACE
	voice.player = _create_player(at)
	voice.player.stream = stream
	voice.player.bus = AudioSchema.BUSES[sound.channel]
	voice.player.volume_linear *= db_to_linear(sound.volume + gain)
	var change: float = sound.pitch / 100.0
	voice.player.pitch_scale = randf_range(1.0 - change, 1.0 + change)
	voice.player.finished.connect(_release.bind(voice))
	(_menu_players if voice.is_menu else _world_players).add_child(voice.player)
	_voices.append(voice)
	voice.player.play()
	played.emit(sound.id)
	return true


func is_playing(id: String) -> bool:
	return _count(id) > 0


## Verdadeiro enquanto toca um som que pede a música mais baixa.
func is_ducking() -> bool:
	return _voices.any(func(voice: _Voice) -> bool: return voice.ducks)


func get_voice_count() -> int:
	return _voices.size()


func get_players() -> Array[Node]:
	return _world_players.get_children() + _menu_players.get_children()


## Cala os sons do mundo, para quando ele deixa de existir.
func stop_world() -> void:
	for voice: _Voice in _voices.duplicate():
		if not voice.is_menu:
			_release(voice)


func stop(id: String) -> void:
	for voice: _Voice in _voices.duplicate():
		if voice.id == id:
			_release(voice)


func _is_due(sound: Dictionary) -> bool:
	return not _last_times.has(sound.id) or _clock - _last_times[sound.id] >= sound.gap


func _count(id: String) -> int:
	return _voices.reduce(
		func(count: int, voice: _Voice) -> int: return count + int(voice.id == id), 0
	)


## No mesmo grupo só um som toca. O novo só entra se for mais importante.
func _clear_group(group: String, priority: int) -> bool:
	if group.is_empty():
		return true
	for voice: _Voice in _voices.duplicate():
		if voice.group == group:
			if voice.priority >= priority:
				return false
			_release(voice)
	return true


## Com todas as vozes ocupadas, a menos importante e mais antiga dá lugar, se não for mais importante
## do que a nova.
func _make_room(priority: int) -> bool:
	if _voices.size() < MAX_VOICES:
		return true
	var weakest: _Voice = _voices[0]
	for voice in _voices:
		if voice.priority < weakest.priority:
			weakest = voice
	if weakest.priority > priority:
		return false
	_release(weakest)
	return true


func _pick_variation(sound: Dictionary) -> int:
	if sound.count == 1:
		return 0
	var last: int = _last_variations.get(sound.id, -1)
	if last < 0:
		return randi() % int(sound.count)
	return (last + 1 + randi() % int(sound.count - 1)) % int(sound.count)


func _create_player(at: Variant) -> Node:
	if at is not Vector2:
		return AudioStreamPlayer.new()
	var player := create_placed_player()
	player.position = at
	var distance := listening_point.distance_to(at)
	player.volume_linear = _CENTER_GAIN \
			* lerpf(1.0, FAR_LEVEL, smoothstep(NEAR, FAR, distance))
	return player


## Tocador que só muda de lado conforme a posição. A distância é contada a partir do grupo, por quem
## o usa, e não pela janela.
static func create_placed_player() -> AudioStreamPlayer2D:
	var player := AudioStreamPlayer2D.new()
	player.attenuation = 0.0
	player.max_distance = 100_000.0
	player.panning_strength = _PANNING
	player.area_mask = 0
	player.volume_linear = _CENTER_GAIN
	return player


func _release(voice: _Voice) -> void:
	_voices.erase(voice)
	voice.player.stop()
	voice.player.queue_free()
