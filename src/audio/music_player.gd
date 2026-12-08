class_name MusicPlayer
extends Node
## Toca a trilha: uma lista de faixas por vez, com passagem suave de uma para outra.
##
## Pedir a lista que já toca não muda nada, e voltar a uma lista continua a faixa de onde ela parou.

## Uma faixa que estava a menos disto do fim não é retomada.
const MIN_LEFT := 20.0

const _SILENCE := -1.0

## Lista atual, ou vazio em silêncio.
var playlist_id := ""
## Faixa que toca ou que está sendo aberta, ou vazio.
var track_id := ""

var _cache: StreamCache
## A faixa atual usa um, e a que sai, o outro.
var _decks: Array[_Deck] = []
var _current := 0
var _loading_file := ""
var _start_at := 0.0
var _fade_in := 0.0
## Segundos até a próxima faixa, ou `_SILENCE` se não houver uma esperando.
var _wait := _SILENCE
## Onde cada lista parou, com `track` e `position`.
var _bookmarks: Dictionary[String, Dictionary] = {}


class _Deck:
	var player := AudioStreamPlayer.new()
	var gain := 1.0
	## De 0 a 1, e quanto muda por segundo.
	var level := 0.0
	var change := 0.0

	func fade(to_full: bool, seconds: float) -> void:
		change = (1.0 if to_full else -1.0) / maxf(seconds, 0.01)

	func advance(delta: float) -> void:
		level = clampf(level + change * delta, 0.0, 1.0)
		# A soma de duas faixas que se cruzam mantém a mesma força.
		player.volume_linear = sin(level * PI / 2.0) * gain
		if level <= 0.0 and change < 0.0:
			stop()

	func stop() -> void:
		level = 0.0
		change = 0.0
		player.stop()
		player.stream = null


func _init(cache: StreamCache) -> void:
	_cache = cache
	process_mode = PROCESS_MODE_ALWAYS
	for index in 2:
		var deck := _Deck.new()
		deck.player.bus = AudioSchema.BUSES[AudioSettings.MUSIC]
		deck.player.finished.connect(_on_deck_finished.bind(index))
		add_child(deck.player)
		_decks.append(deck)


func _process(delta: float) -> void:
	for deck in _decks:
		deck.advance(delta)
	if not _loading_file.is_empty() and not _cache.is_loading(_loading_file):
		_start_loaded_track()
	if _wait >= 0.0:
		_wait -= delta
		if _wait < 0.0:
			_wait = _SILENCE
			_open_track(_pick_next_track(), 0.0, 0.0)


## Passa para uma lista de `AudioLibrary`, ou para o silêncio, se `id` for vazio. `fade` é a duração
## da passagem em segundos; menor que zero, vale a da lista.
func play(id: String, fade := -1.0) -> void:
	if id == playlist_id:
		return
	var playlist := AudioLibrary.find_playlist(id)
	if playlist.is_empty() and not id.is_empty():
		push_warning("A lista de músicas '%s' não existe." % id)
		return
	if fade < 0.0:
		fade = playlist.get("fade", 2500) / 1000.0
	_keep_bookmark()
	_decks[_current].fade(false, fade)
	_loading_file = ""
	_wait = _SILENCE
	playlist_id = id
	track_id = ""
	if playlist.is_empty():
		return
	var bookmark: Dictionary = _bookmarks.get(id, {})
	if playlist.resume and not bookmark.is_empty():
		_open_track(bookmark.track, bookmark.position, fade)
	else:
		_open_track(_pick_next_track(), 0.0, fade)


func get_players() -> Array[Node]:
	return get_children()


## Verdadeiro se há uma faixa tocando, sem contar a que está saindo.
func is_sounding() -> bool:
	return _decks[_current].player.playing and _decks[_current].change >= 0.0


## Quantas faixas estão na memória.
func get_open_count() -> int:
	return _decks.filter(func(deck: _Deck) -> bool: return deck.player.stream != null).size()


func get_position() -> float:
	return _decks[_current].player.get_playback_position() if is_sounding() else 0.0


## Esquece onde cada lista parou, para uma aventura nova.
func clear_bookmarks() -> void:
	_bookmarks.clear()


func _keep_bookmark() -> void:
	if track_id.is_empty() or not is_sounding():
		return
	var player := _decks[_current].player
	var position := player.get_playback_position()
	if player.stream.get_length() - position > MIN_LEFT:
		_bookmarks[playlist_id] = {"track": track_id, "position": position}
	else:
		_bookmarks[playlist_id] = {"track": _pick_next_track(), "position": 0.0}


## Outra faixa da lista, sem repetir a que acabou de tocar. Retorna vazio se nenhuma puder tocar.
func _pick_next_track() -> String:
	var options: Array = AudioLibrary.find_playlist(playlist_id).tracks.filter(
		func(id: String) -> bool: return not _cache.is_broken(AudioLibrary.find_track(id).file)
	)
	if options.size() > 1:
		options = options.filter(func(id: String) -> bool: return id != track_id)
	return options.pick_random() if not options.is_empty() else ""


func _open_track(id: String, position: float, fade: float) -> void:
	track_id = id
	if id.is_empty():
		return
	_start_at = position
	_fade_in = fade
	_loading_file = AudioLibrary.find_track(id).file
	_cache.request_music(_loading_file)


func _start_loaded_track() -> void:
	var stream := _cache.take_music(_loading_file)
	_loading_file = ""
	if stream == null:
		# A lista segue com as faixas que abrem.
		_open_track(_pick_next_track(), 0.0, _fade_in)
		return
	_decks[_current].fade(false, maxf(_fade_in, 0.05))
	_current = 1 - _current
	var deck := _decks[_current]
	deck.stop()
	deck.gain = db_to_linear(AudioLibrary.find_track(track_id).volume)
	deck.player.stream = stream
	deck.fade(true, _fade_in)
	deck.advance(0.0)
	deck.player.play(_start_at)


func _on_deck_finished(index: int) -> void:
	var deck := _decks[index]
	if index != _current or deck.change < 0.0:
		deck.stop()
		return
	deck.stop()
	var playlist := AudioLibrary.find_playlist(playlist_id)
	if not playlist.once:
		_wait = randf_range(playlist.pause[0], playlist.pause[1])
