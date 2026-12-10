class_name PartsVoice
extends RefCounted
## Várias falas seguidas, cada uma com as suas páginas, como na recapitulação e na ajuda do mestre.
## Cada parte tem a própria voz; elas nunca se sobrepõem. Imita `PageVoice` para a janela.

## Fala da parte que está na tela.
var speech: Speech:
	get:
		return _voices[_part].speech

var _voices: Array[PageVoice] = []
## Primeira página de cada parte.
var _firsts: Array[int] = []
var _counts: Array[int] = []
var _part := 0
var _page := 0


func _init(parts: Array[String], pages: Array[Array]) -> void:
	var first := 0
	for index in parts.size():
		var part_pages: Array[String] = []
		part_pages.assign(pages[index])
		_voices.append(PageVoice.new(parts[index], part_pages, {}))
		_firsts.append(first)
		_counts.append(part_pages.size())
		first += part_pages.size()


func turn_to(page: int, is_again := false) -> void:
	var part := _find_part(page)
	if part != _part:
		_voices[_part].wait()
	_part = part
	_page = page
	_voices[part].turn_to(page - _firsts[part], is_again)


## Verdadeiro se a voz chegou ao fim da página e há outra, na mesma parte ou na seguinte.
func is_page_over() -> bool:
	var voice := _voices[_part]
	var is_last_of_part := _page == _firsts[_part] + _counts[_part] - 1
	if is_last_of_part and _part + 1 < _voices.size():
		return voice.speech.is_over()
	return voice.is_page_over()


func wait() -> void:
	_voices[_part].wait()


func stop() -> void:
	for voice in _voices:
		voice.stop()


func _find_part(page: int) -> int:
	var part := 0
	while part + 1 < _firsts.size() and _firsts[part + 1] <= page:
		part += 1
	return part
