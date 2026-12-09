class_name VoiceBook
extends RefCounted
## Vozes geradas de uma campanha em um idioma, achadas pelo texto que dizem.
##
## Se o texto mudar, a voz antiga deixa de ser achada: o narrador nunca diz uma coisa enquanto a tela
## mostra outra. O arquivo é feito pelo gerador de `tools/voice`.

const FOLDER := "voice"
const INDEX := "index.json"
const FORMAT := 1

var _directory: String
var _folder: String
var _lines: Dictionary = {}


## Sem índice, ou com um que não dá para usar, o livro fica vazio.
func _init(directory: String, language: String) -> void:
	_directory = directory
	_folder = FOLDER.path_join(language)
	var path := _folder.path_join(INDEX)
	if not FileAccess.file_exists(directory.path_join(path)):
		return
	var problems: Array[String] = []
	var data: Variant = JsonFile.read(directory.path_join(path), path, problems)
	if data is Dictionary and data.get("format") == FORMAT and data.get("lines") is Dictionary:
		_lines = data.lines
	else:
		problems.append("%s: não é um índice de vozes." % path)
		push_warning("Vozes ignoradas:\n%s" % "\n".join(problems))


## Retorna a fala com a voz do texto, ou `null` se não houver uma que possa ser tocada.
func open(text: String) -> Speech:
	var line: Variant = _lines.get(get_key(text))
	if line is not Dictionary or line.get("file") is not String or line.get("marks") is not Array:
		return null
	var stream := ContentFiles.open_sound(_directory, _folder.path_join(line.file))
	if stream == null:
		push_warning("Voz indisponível: %s" % line.file)
		return null
	var letters: Array[int] = []
	var times: Array[float] = []
	for mark: Variant in line.marks:
		if not _is_mark(mark, letters, times, text.length(), stream.get_length()):
			# As marcas só servem às legendas. Sem elas, o tempo é estimado.
			letters = []
			times = []
			break
		times.append(mark[0] / 1000.0)
		letters.append(int(mark[1]))
	var speech := Speech.new(text, stream.get_length(), letters, times)
	speech.stream = stream
	return speech


static func get_key(text: String) -> String:
	return text.sha256_text()


## Uma marca tem o instante, em milissegundos, e a letra. Cada uma vem depois da anterior.
func _is_mark(
	mark: Variant, letters: Array[int], times: Array[float], length: int, duration: float
) -> bool:
	if mark is not Array or mark.size() != 2:
		return false
	for value: Variant in mark:
		if (value is not float and value is not int) or not is_finite(value):
			return false
	if letters.is_empty():
		return mark[1] == 0.0 and mark[0] >= 0.0
	return (
		mark[1] > letters[-1] and mark[1] < length
		and mark[0] / 1000.0 > times[-1] and mark[0] / 1000.0 < duration
	)
