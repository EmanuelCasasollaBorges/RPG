class_name ContentFiles
## Imagens e sons que vêm em uma pasta de conteúdo, como a de uma campanha baixada.
##
## A pasta pode ter sido feita por qualquer pessoa: o caminho nunca sai dela, e um arquivo que não
## seja o que diz ser, ou grande demais, é como um que falta.

const IMAGES: Array[String] = ["png", "jpg", "jpeg", "webp"]
const SOUNDS: Array[String] = ["ogg", "mp3", "wav"]

const _NAME_PATTERN := "[A-Za-z0-9_-][A-Za-z0-9_.-]*"
const _MAX_PATH_LENGTH := 120
const _MEGABYTE := 1024 * 1024
const _MAX_IMAGE_SIZE := 12 * _MEGABYTE
const _MAX_IMAGE_SIDE := 4096
const _MAX_SOUND_SIZE := 24 * _MEGABYTE


## Explica por que o caminho não serve, ou retorna vazio. Ele é relativo à pasta do conteúdo, sempre
## com `/`.
static func find_path_problem(path: String, extensions: Array[String]) -> String:
	if path.is_empty() or path.length() > _MAX_PATH_LENGTH:
		return "deve ser um caminho com até %d letras" % _MAX_PATH_LENGTH
	var pattern := RegEx.create_from_string("^%s(/%s)*\\z" % [_NAME_PATTERN, _NAME_PATTERN])
	if pattern.search(path) == null or path.contains(".."):
		return "só pode ter letras sem acento, números, '_', '-', '.' e '/', e ficar dentro da pasta"
	if path.get_extension().to_lower() not in extensions:
		return "deve terminar em %s" % ", ".join(PackedStringArray(extensions))
	return ""


static func has_file(directory: String, path: String) -> bool:
	var full_path := directory.path_join(path)
	return _is_resource(full_path) or FileAccess.file_exists(full_path)


## Retorna `null` se a imagem faltar ou não puder ser usada.
static func open_image(directory: String, path: String) -> Texture2D:
	if not find_path_problem(path, IMAGES).is_empty():
		return null
	var full_path := directory.path_join(path)
	if _is_resource(full_path):
		return load(full_path) as Texture2D
	if not _is_readable(full_path, _MAX_IMAGE_SIZE):
		return null
	var image := Image.load_from_file(full_path)
	if image == null or image.is_empty():
		return null
	if maxi(image.get_width(), image.get_height()) > _MAX_IMAGE_SIDE:
		return null
	return ImageTexture.create_from_image(image)


## Retorna `null` se o som faltar ou não puder ser tocado.
static func open_sound(directory: String, path: String) -> AudioStream:
	if not find_path_problem(path, SOUNDS).is_empty():
		return null
	var full_path := directory.path_join(path)
	var stream: AudioStream = null
	if _is_resource(full_path):
		stream = load(full_path) as AudioStream
	elif _is_readable(full_path, _MAX_SOUND_SIZE):
		match path.get_extension().to_lower():
			"ogg":
				stream = AudioStreamOggVorbis.load_from_file(full_path)
			"mp3":
				stream = AudioStreamMP3.load_from_file(full_path)
			"wav":
				stream = AudioStreamWAV.load_from_file(full_path)
	return stream if stream != null and stream.get_length() > 0.0 else null


## Verdadeiro para o que o Godot já importou. No jogo exportado, só isso existe.
static func _is_resource(full_path: String) -> bool:
	return full_path.begins_with("res://") and ResourceLoader.exists(full_path)


## Confere o tamanho e os primeiros bytes, que dizem o formato de verdade.
static func _is_readable(full_path: String, max_size: int) -> bool:
	var file := FileAccess.open(full_path, FileAccess.READ)
	if file == null or file.get_length() > max_size:
		return false
	var head := file.get_buffer(12)
	if head.size() < 12:
		return false
	var start := head.slice(0, 4).get_string_from_ascii()
	var kind := head.slice(8, 12).get_string_from_ascii()
	match full_path.get_extension().to_lower():
		"png":
			return head[0] == 0x89 and head.slice(1, 4).get_string_from_ascii() == "PNG"
		"jpg", "jpeg":
			return head[0] == 0xFF and head[1] == 0xD8
		"webp":
			return start == "RIFF" and kind == "WEBP"
		"wav":
			return start == "RIFF" and kind == "WAVE"
		"ogg":
			return start == "OggS"
		"mp3":
			return start.begins_with("ID3") or (head[0] == 0xFF and head[1] & 0xE0 == 0xE0)
	return false
