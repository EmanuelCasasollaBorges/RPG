class_name StreamCache
extends RefCounted
## Abre os arquivos de som e guarda os curtos. Um arquivo ausente ou ilegível é avisado uma vez, e
## quem pediu fica em silêncio.

const DIRECTORY := "res://assets/audio"

var _streams: Dictionary[String, AudioStream] = {}
var _broken: Dictionary[String, bool] = {}


static func get_path_of(file: String) -> String:
	return DIRECTORY.path_join(file)


## Som curto, que fica na memória. Retorna `null` se não puder ser aberto.
func get_stream(file: String) -> AudioStream:
	if not _streams.has(file) and not is_broken(file):
		var stream := _open(file)
		if stream != null:
			_streams[file] = stream
	return _streams.get(file)


## Começa a abrir uma música em segundo plano. Ver `take_music`.
func request_music(file: String) -> void:
	if is_broken(file):
		return
	if not ResourceLoader.exists(get_path_of(file)):
		_report(file)
	elif ResourceLoader.load_threaded_request(get_path_of(file)) != OK:
		_report(file)


## Verdadeiro enquanto a música pedida ainda está sendo aberta.
func is_loading(file: String) -> bool:
	return not is_broken(file) and ResourceLoader.load_threaded_get_status(get_path_of(file)) \
			== ResourceLoader.THREAD_LOAD_IN_PROGRESS


## Entrega a música pedida em `request_music`, sem guardá-la: ela sai da memória quando para de ser
## usada. Retorna `null` se não puder ser aberta.
func take_music(file: String) -> AudioStream:
	if is_broken(file):
		return null
	var stream := ResourceLoader.load_threaded_get(get_path_of(file)) as AudioStream
	if not _is_playable(stream):
		_report(file)
		return null
	return stream


## Verdadeiro se o arquivo já falhou. Ele não é tentado de novo.
func is_broken(file: String) -> bool:
	return _broken.has(file)


func get_cached_count() -> int:
	return _streams.size()


func clear() -> void:
	_streams.clear()


func _open(file: String) -> AudioStream:
	var stream: AudioStream = null
	if ResourceLoader.exists(get_path_of(file)):
		stream = load(get_path_of(file)) as AudioStream
	if not _is_playable(stream):
		_report(file)
		return null
	return stream


func _is_playable(stream: AudioStream) -> bool:
	return stream != null and stream.get_length() > 0.0


func _report(file: String) -> void:
	_broken[file] = true
	push_warning("Som indisponível: %s" % file)
