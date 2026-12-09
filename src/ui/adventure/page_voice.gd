class_name PageVoice
extends RefCounted
## Leitura em voz alta de um texto dividido em páginas. A voz não passa da página que está na tela.

var speech: Speech

var _text: String
var _voice: Dictionary
## Letra do texto em que cada página começa.
var _starts: Array[int] = []
var _page := 0


func _init(text: String, pages: Array[String], voice: Dictionary) -> void:
	_text = text
	_voice = voice
	_starts = TextPages.find_starts(text, pages)
	speech = NarrationManager.prepare(text, voice)


## A tela mostra a página, e a voz vai para ela. Com `is_again`, recomeça do alto, mesmo que já tenha
## acabado.
func turn_to(page: int, is_again := false) -> void:
	_page = page
	if speech.is_over():
		if not is_again:
			return
		speech = NarrationManager.prepare(_text, _voice)
	if is_again or _find_page() < page:
		NarrationManager.jump(speech, speech.find_phrase(_starts[page]))
	NarrationManager.resume(speech)


## Verdadeiro se a voz chegou ao fim da página e há outra.
func is_page_over() -> bool:
	return _find_page() > _page


## Espera alguém virar a página.
func wait() -> void:
	NarrationManager.pause(speech)


func stop() -> void:
	NarrationManager.stop(speech)


## Página da letra que está sendo dita.
func _find_page() -> int:
	var page := 0
	while page + 1 < _starts.size() and speech.get_letter() >= _starts[page + 1]:
		page += 1
	return page
