class_name TextPages
## Divide um texto longo em páginas, para a letra continuar grande em qualquer janela.


## Divide o texto sem perder nenhuma palavra, medindo com a letra e a largura de `label`.
static func split(text: String, label: Label, max_lines: int) -> Array[String]:
	var pages: Array[String] = []
	var rest := text.strip_edges()
	while not rest.is_empty():
		var length := _get_page_length(rest, label, max_lines)
		pages.append(rest.left(length).strip_edges())
		rest = rest.substr(length).strip_edges()
	return pages


## Quantas letras do começo do texto cabem em uma página. Se não couber tudo, prefere parar no
## fim de uma frase.
static func _get_page_length(text: String, label: Label, max_lines: int) -> int:
	var paragraph := TextParagraph.new()
	paragraph.width = label.custom_minimum_size.x
	paragraph.break_flags = (
		TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE
	)
	paragraph.add_string(
		text, label.get_theme_font("font"), label.get_theme_font_size("font_size")
	)
	if paragraph.get_line_count() <= max_lines:
		return text.length()

	var length := paragraph.get_line_range(max_lines - 1).y
	var page := text.left(length)
	var sentence_end := 0
	for ending: String in [". ", "! ", "? ", "… ", "\n"]:
		sentence_end = maxi(sentence_end, page.rfind(ending) + 1)
	# Uma página quase vazia seria pior do que uma frase dividida.
	return sentence_end if sentence_end > length / 2.0 else length
