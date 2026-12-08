class_name AmbiencePlayer
extends Node
## Toca o som do lugar: camadas contínuas, sons soltos e as fontes do mapa.
##
## O ponto de escuta é um só para o grupo. Fontes iguais formam um som só, com a força da mais
## próxima: nem muitas fontes nem muitos jogadores por perto o deixam mais alto.

## Intervalo entre duas leituras das fontes.
const SCAN_TIME := 0.1
## Distância em que um som solto aparece, para os lados.
const CALL_DISTANCE := 420.0

const _SOURCE_FADE := 0.8
const _CENTER_GAIN := 2.0

## Ambiente atual, ou vazio em silêncio.
var ambience_id := ""

var _cache: StreamCache
var _sounds: SoundPlayer
## Camadas e fontes contínuas que estão tocando, por identificador do som.
var _beds: Dictionary[String, _Layer] = {}
var _sources: Dictionary[String, _Layer] = {}
## Segundos até o próximo som solto, por identificador do som.
var _calls: Dictionary[String, float] = {}
var _source_calls: Dictionary[String, float] = {}
var _scan_left := 0.0


class _Layer:
	var player: Node
	var gain := 1.0
	var level := 0.0
	var target := 0.0
	## Quanto muda por segundo.
	var speed := 1.0

	func advance(delta: float) -> void:
		level = move_toward(level, target, speed * delta)
		player.volume_linear = level * gain


func _init(cache: StreamCache, sounds: SoundPlayer) -> void:
	_cache = cache
	_sounds = sounds
	process_mode = PROCESS_MODE_PAUSABLE


func _process(delta: float) -> void:
	_scan_left -= delta
	if _scan_left <= 0.0:
		_scan_left = SCAN_TIME
		_scan_sources()
	_advance(_beds, delta)
	_advance(_sources, delta)
	for call: Dictionary in AudioLibrary.find_ambience(ambience_id).get("calls", []):
		_calls[call.sound] -= delta
		if _calls[call.sound] <= 0.0:
			_calls[call.sound] = _draw_wait(call.every[0], call.every[1])
			_sounds.play(AudioLibrary.find_sound(call.sound), _draw_place(), call.volume)


## Passa para um ambiente de `AudioLibrary`, ou para o silêncio, se `id` for vazio. As camadas que os
## dois têm continuam sem recomeçar. `fade` é a duração em segundos; menor que zero, vale a dele.
func play(id: String, fade := -1.0) -> void:
	if id == ambience_id:
		return
	var ambience := AudioLibrary.find_ambience(id)
	if ambience.is_empty() and not id.is_empty():
		push_warning("O ambiente '%s' não existe." % id)
		return
	if fade < 0.0:
		fade = ambience.get("fade", 2500) / 1000.0
	ambience_id = id
	for layer: _Layer in _beds.values():
		layer.target = 0.0
		layer.speed = 1.0 / maxf(fade, 0.01)
	for bed: Dictionary in ambience.get("beds", []):
		_set_bed(bed, fade)
	_calls.clear()
	for call: Dictionary in ambience.get("calls", []):
		_calls[call.sound] = _draw_wait(0, call.every[1])


func get_players() -> Array[Node]:
	return get_children()


func get_playing_beds() -> Array[String]:
	return _beds.keys()


## Força de uma fonte contínua neste momento, de 0 a 1.
func get_source_level(sound_id: String) -> float:
	return _sources[sound_id].level if _sources.has(sound_id) else 0.0


func get_layer_count() -> int:
	return _beds.size() + _sources.size()


func _set_bed(bed: Dictionary, fade: float) -> void:
	var sound := AudioLibrary.find_sound(bed.sound)
	if not _beds.has(bed.sound):
		var layer := _create_layer(sound, AudioStreamPlayer.new())
		if layer == null:
			return
		_beds[bed.sound] = layer
	_beds[bed.sound].gain = db_to_linear(sound.volume + bed.volume)
	_beds[bed.sound].target = 1.0
	_beds[bed.sound].speed = 1.0 / maxf(fade, 0.01)


## Retorna `null` se o som não puder ser aberto.
func _create_layer(sound: Dictionary, player: Node) -> _Layer:
	var stream := _cache.get_stream(AudioLibrary.get_files(sound)[0])
	if stream == null:
		player.free()
		return null
	var layer := _Layer.new()
	layer.player = player
	player.stream = stream
	player.bus = AudioSchema.BUSES[AudioSettings.AMBIENCE]
	player.volume_linear = 0.0
	add_child(player)
	# Duas visitas ao mesmo lugar não começam no mesmo trecho.
	player.play(randf() * stream.get_length())
	return layer


func _advance(layers: Dictionary[String, _Layer], delta: float) -> void:
	for id: String in layers.keys():
		var layer := layers[id]
		layer.advance(delta)
		if layer.level <= 0.0 and layer.target <= 0.0:
			layer.player.stop()
			layer.player.queue_free()
			layers.erase(id)


func _scan_sources() -> void:
	var loudest: Dictionary[String, SoundSource] = {}
	var levels: Dictionary[String, float] = {}
	for source: SoundSource in get_tree().get_nodes_in_group(SoundSource.GROUP):
		var level := source.get_level(_sounds.listening_point)
		if level > levels.get(source.sound, 0.0):
			levels[source.sound] = level
			loudest[source.sound] = source
	for layer: _Layer in _sources.values():
		layer.target = 0.0
	for id in loudest:
		if loudest[id].is_continuous():
			_set_source(loudest[id], levels[id])
		else:
			_call_source(loudest[id], levels[id])
	for id: String in _source_calls.keys():
		if not loudest.has(id):
			_source_calls.erase(id)


func _set_source(source: SoundSource, level: float) -> void:
	var sound := AudioLibrary.find_sound(source.sound)
	if sound.is_empty():
		return
	if not _sources.has(source.sound):
		var layer := _create_layer(sound, SoundPlayer.create_placed_player())
		if layer == null:
			return
		layer.gain = _CENTER_GAIN * db_to_linear(sound.volume)
		layer.speed = 1.0 / _SOURCE_FADE
		_sources[source.sound] = layer
	_sources[source.sound].target = level
	_sources[source.sound].player.position = source.global_position


func _call_source(source: SoundSource, level: float) -> void:
	if not _source_calls.has(source.sound):
		_source_calls[source.sound] = _draw_wait(0, source.every.y)
	_source_calls[source.sound] -= SCAN_TIME
	if _source_calls[source.sound] > 0.0:
		return
	_source_calls[source.sound] = _draw_wait(source.every.x, source.every.y)
	_sounds.play(
		AudioLibrary.find_sound(source.sound), source.global_position, linear_to_db(level)
	)


func _draw_wait(shortest: int, longest: int) -> float:
	return randf_range(shortest, longest)


func _draw_place() -> Vector2:
	return _sounds.listening_point + Vector2(randf_range(-1.0, 1.0) * CALL_DISTANCE, 0.0)
