extends Node
## Autoload `NarrationManager`: a voz do mestre. Ver `docs/NARRATION_DESIGN.md`.
##
## Quem mostra um texto pede a fala dele, e acompanha por ela as legendas e as páginas. Há sempre uma
## voz só para o grupo inteiro. Nada daqui muda a história: sem voz, tudo acontece igual.

signal settings_changed

## Folga para o fim do som, se ele atrasar em relação ao jogo, em segundos.
const _TAIL := 1.0
## Atraso do relógio do jogo em relação ao som que já merece correção. Acontece se a tela travar.
const _MAX_LAG := 0.15
const _DUCK_REASON := "voice"
## Quanto a voz espera, no máximo, a música e o ambiente abaixarem, em segundos. Sem isso, a primeira
## sílaba sairia por baixo da música.
const _MAX_LEAD := 0.4

var _directory := ""
var _language := NarrationSchema.DEFAULT_LANGUAGE
## Vozes de cada idioma já usado.
var _books: Dictionary[String, VoiceBook] = {}
var _settings: Dictionary[String, int] = {}
## A fala no ar, com voz, ou `null`.
var _current: Speech
## As que esperam a vez, na ordem em que serão ditas.
var _queue: Array[Speech] = []
## Falas sem voz. Só contam o tempo, então não esperam por ninguém.
var _silent: Array[Speech] = []
## Falas de um texto que saiu da tela por um tempo, ou que ainda não começaram.
var _paused: Array[Speech] = []
## A fala continua depois do fim do tempo, até o som acabar.
var _overtime := 0.0
## Tempo que a fala no ar já esperou a música abaixar, ou -1 se ela já está soando.
var _lead := -1.0
var _player := AudioStreamPlayer.new()


func _ready() -> void:
	# A pausa do jogo para a voz e as legendas juntas.
	process_mode = PROCESS_MODE_PAUSABLE
	_player.bus = AudioSchema.BUSES[AudioSettings.VOICE]
	add_child(_player)
	reload_settings()


func _exit_tree() -> void:
	_player.stop()


func _process(delta: float) -> void:
	for speech: Speech in _silent.duplicate():
		if speech.state == Speech.State.SPEAKING:
			speech.position += delta
			if speech.position >= speech.duration:
				_end(speech)
	if _current != null:
		_follow_voice(delta)
	_refresh_duck()


## Passa a usar as vozes da pasta de uma campanha. O que ainda era dito se cala.
func open(directory: String, language := NarrationSchema.DEFAULT_LANGUAGE) -> void:
	close()
	_directory = directory
	_language = language


## Cala tudo e esvazia a fila: a aventura acabou, foi trocada ou voltou no tempo.
func close() -> void:
	stop_all()
	_books.clear()
	_directory = ""


func stop_all() -> void:
	var speeches := _list_all()
	# Primeiro a fila: senão, a próxima começaria a cada uma que acaba.
	_queue.clear()
	for speech in speeches:
		_end(speech)
	_refresh_duck()


## Diz um texto, ou espera a vez. `voice` tem os campos de `NarrationSchema.VOICE`, e todos podem
## faltar. `book` é outra pasta onde procurar a voz, fora da campanha. Pedir de novo um texto que ainda não acabou retorna a mesma fala.
func say(text: String, voice: Dictionary = {}) -> Speech:
	var speech := _find(text)
	if speech == null:
		speech = _create(text, voice)
		_wait_turn(speech)
	return speech


## O mesmo, mas a fala só começa com `resume`. Assim se sabe antes quanto ela dura.
func prepare(text: String, voice: Dictionary = {}) -> Speech:
	var speech := _find(text)
	if speech == null:
		speech = _create(text, voice)
		speech.state = Speech.State.PAUSED
		_paused.append(speech)
	return speech


## Encerra a fala antes do fim. Se ela estava no ar, a próxima da fila começa.
func stop(speech: Speech) -> void:
	if speech != null and not speech.is_over():
		_end(speech)
		_start_next()


## Quem mostra o texto saiu da tela por um tempo. A vez passa para outra fala.
func pause(speech: Speech) -> void:
	if speech == null or speech.is_over() or speech.state == Speech.State.PAUSED:
		return
	_queue.erase(speech)
	_silent.erase(speech)
	if speech == _current:
		_rewind(speech)
		_silence()
	speech.state = Speech.State.PAUSED
	_paused.append(speech)
	_start_next()


## A fala continua, do começo da frase em que estava. Se outra estiver no ar, espera a vez dela.
func resume(speech: Speech) -> void:
	if speech != null and speech.state == Speech.State.PAUSED:
		_paused.erase(speech)
		_wait_turn(speech)


## Vai para o começo de uma frase, para a frente ou para trás.
func jump(speech: Speech, phrase: int) -> void:
	if speech == null or speech.is_over():
		return
	speech.position = speech.get_phrase_time(clampi(phrase, 0, speech.get_phrase_count() - 1))
	if speech == _current:
		_play(speech)


## Verdadeiro se há uma voz no ar.
func is_speaking() -> bool:
	return _current != null


## Verdadeiro se o jogador quer ouvir o narrador.
func is_enabled() -> bool:
	return _settings[NarrationSettings.VOICE] == 1


## Verdadeiro se dá para ouvir a fala: há voz, ela está ligada e tem volume.
func is_audible(speech: Speech) -> bool:
	return speech.has_voice() and is_enabled() and _has_volume()


func get_setting(key: String) -> int:
	return _settings[key]


func set_setting(key: String, value: int) -> void:
	_settings[key] = clampi(value, 0, NarrationSettings.count_choices(key) - 1)
	NarrationSettings.save(_settings)
	_apply_settings()


## Lê de novo as preferências gravadas.
func reload_settings() -> void:
	_settings = NarrationSettings.load_values()
	_apply_settings()


func _apply_settings() -> void:
	if not is_enabled():
		# O que estava sendo dito continua por escrito, do ponto em que está.
		for speech in _list_all():
			speech.stream = null
			if speech == _current or speech in _queue:
				speech.state = Speech.State.SPEAKING
				_silent.append(speech)
		_queue.clear()
		_silence()
	settings_changed.emit()


## Abre a voz do texto: a gravação que a campanha indicou ou a do índice. Retorna `null` sem nenhuma.
## Em `book`, outra pasta com vozes, como a das dicas do jogo.
func _open(text: String, options: Dictionary) -> Speech:
	var directory: String = options.get("book", _directory)
	if options.off or directory.is_empty():
		return null
	if options.file.is_empty():
		var language: String = _language if options.language.is_empty() else options.language
		var key := "%s|%s" % [directory, language]
		if not _books.has(key):
			_books[key] = VoiceBook.new(directory, language)
		return _books[key].open(text)
	var stream := ContentFiles.open_sound(_directory, options.file)
	if stream == null:
		push_warning("Voz indisponível: %s" % options.file)
		return null
	var letters: Array[int] = []
	var times: Array[float] = []
	for subtitle: Dictionary in options.subtitles:
		letters.append(text.find(subtitle.text, 0 if letters.is_empty() else letters[-1] + 1))
		times.append(subtitle.at / 1000.0)
	var speech := Speech.new(text, stream.get_length(), letters, times)
	speech.stream = stream
	return speech


func _list_all() -> Array[Speech]:
	var speeches: Array[Speech] = _queue + _silent + _paused
	if _current != null:
		speeches.append(_current)
	return speeches


## Fala do texto que ainda não acabou, ou `null`.
func _find(text: String) -> Speech:
	for speech in _list_all():
		if speech.text == text:
			return speech
	return null


func _create(text: String, voice: Dictionary) -> Speech:
	var options := NarrationSchema.DEFAULT_VOICE.merged(voice, true)
	var speech := _open(text, options) if is_enabled() else null
	if speech == null:
		return Speech.new(text, Speech.get_reading_time(text))
	speech.priority = NarrationSchema.PRIORITIES.find(options.priority)
	speech.duck = options.duck
	return speech


## A fala começa agora, se for só escrita ou mais importante que a atual. Senão, entra na fila.
func _wait_turn(speech: Speech) -> void:
	if not speech.has_voice():
		speech.state = Speech.State.SPEAKING
		_silent.append(speech)
		return
	_put_in_queue(speech)
	if _current != null and speech.priority > _current.priority:
		_hand_over()
	_start_next()


## Entra antes das de prioridade menor. Uma que já tinha começado vem antes das iguais.
func _put_in_queue(speech: Speech) -> void:
	var is_back := speech.state != Speech.State.WAITING
	speech.state = Speech.State.WAITING
	for index in _queue.size():
		var other := _queue[index]
		if other.priority < speech.priority or (is_back and other.priority == speech.priority):
			_queue.insert(index, speech)
			return
	_queue.append(speech)


## A fala no ar volta para a fila, e recomeçará da frase em que estava.
func _hand_over() -> void:
	var speech := _current
	_rewind(speech)
	_silence()
	_put_in_queue(speech)


func _start_next() -> void:
	if _current == null and not _queue.is_empty():
		_current = _queue.pop_front()
		_current.state = Speech.State.SPEAKING
		_play(_current)
	_refresh_duck()


func _play(speech: Speech) -> void:
	_overtime = 0.0
	_player.stream = speech.stream
	_refresh_duck()
	_lead = 0.0 if AudioManager.is_lowering() else -1.0
	if _lead < 0.0:
		_player.play(speech.position)


func _silence() -> void:
	_lead = -1.0
	_player.stop()
	_player.stream = null
	_current = null


## O relógio é o do jogo. O som só o corrige se a tela travou e ficou para trás.
func _follow_voice(delta: float) -> void:
	var speech := _current
	if _lead >= 0.0:
		# A fala e a legenda ficam paradas no começo até a música abaixar.
		_lead += delta
		if AudioManager.is_lowering() and _lead < _MAX_LEAD:
			return
		_lead = -1.0
		_player.play(speech.position)
	speech.position += delta
	if _player.playing and _player.get_playback_position() > speech.position + _MAX_LAG:
		speech.position = _player.get_playback_position()
	if speech.position < speech.duration:
		return
	_overtime += delta
	if not _player.playing or _overtime >= _TAIL:
		_end(speech)
		_start_next()


func _rewind(speech: Speech) -> void:
	speech.position = speech.get_phrase_time(speech.get_phrase())


func _end(speech: Speech) -> void:
	if speech == _current:
		_silence()
	for speeches: Array[Speech] in [_queue, _silent, _paused]:
		speeches.erase(speech)
	speech.state = Speech.State.ENDED
	speech.ended.emit()


func _has_volume() -> bool:
	return (
		not AudioManager.is_muted() and AudioManager.get_volume(AudioSettings.MASTER) > 0
		and AudioManager.get_volume(AudioSettings.VOICE) > 0
	)


## Refeito a cada quadro a partir da fala no ar: nenhuma interrupção pode deixar a música baixa.
func _refresh_duck() -> void:
	if _current != null and _has_volume():
		AudioManager.duck(_DUCK_REASON, NarrationSchema.DUCKS[_current.duck])
	else:
		AudioManager.release(_DUCK_REASON)
