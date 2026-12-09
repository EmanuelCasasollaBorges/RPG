class_name VoiceFixture
## Vozes de mentira para os testes: um zumbido do tamanho certo, com o índice que o gerador faria.

const LANGUAGE := NarrationSchema.DEFAULT_LANGUAGE

const _RATE := 8000
const _FOLDER := "voice/%s"


## Grava a voz de cada texto na pasta, com a duração em segundos. `marks` tem as marcas de cada um.
static func write(directory: String, lines: Dictionary[String, float], marks := {}) -> void:
	var folder := directory.path_join(_FOLDER % LANGUAGE)
	DirAccess.make_dir_recursive_absolute(folder)
	var index := {}
	for text in lines:
		var file := "line_%d.wav" % index.size()
		write_sound(folder.path_join(file), lines[text])
		index[VoiceBook.get_key(text)] = {
			"id": "line", "file": file, "duration": int(lines[text] * 1000.0),
			"marks": marks.get(text, [[0, 0]]),
		}
	write_index(directory, {"format": VoiceBook.FORMAT, "voice": "test", "lines": index})


static func write_index(directory: String, content: Variant) -> void:
	var folder := directory.path_join(_FOLDER % LANGUAGE)
	DirAccess.make_dir_recursive_absolute(folder)
	var file := FileAccess.open(folder.path_join(VoiceBook.INDEX), FileAccess.WRITE)
	file.store_string(content if content is String else JSON.stringify(content))


static func write_sound(path: String, duration: float) -> void:
	var samples := PackedByteArray()
	samples.resize(int(duration * _RATE) * 2)
	for index in int(duration * _RATE):
		samples.encode_s16(index * 2, int(800.0 * sin(index * 0.1)))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = _RATE
	stream.data = samples
	stream.save_to_wav(path)


static func write_image(path: String, size := Vector2i(64, 36), color := Color.RED) -> void:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var image := Image.create(size.x, size.y, false, Image.FORMAT_RGB8)
	image.fill(color)
	image.save_png(path)
