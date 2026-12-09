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


## Letra do texto em que começa cada uma das páginas dele.
static func find_starts(text: String, pages: Array[String]) -> Array[int]:
	var starts: Array[int] = []
	var end := 0
	for page in pages:
		starts.append(text.find(page, end))
		end = starts[-1] + page.length()
	return starts


## Divide em páginas uma lista de textos, sem cortar nenhum ao meio. Cada linha é um par de texto e
## estilo, e `box` é onde as páginas vão aparecer, com até `max_height` de altura.
static func split_lines(lines: Array[Array], box: Container, max_height: float) -> Array[Array]:
	var pages: Array[Array] = []
	var room := 0.0
	for line in lines:
		var height := box.get_theme_font("font", line[1]).get_multiline_string_size(
			line[0], HORIZONTAL_ALIGNMENT_LEFT, box.custom_minimum_size.x,
			box.get_theme_font_size("font_size", line[1]), -1,
			TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE
		).y + box.get_theme_constant("separation")
		if pages.is_empty() or height > room:
			pages.append([])
			room = max_height
		pages[-1].append(line)
		room -= height
	return pages


## Põe uma das páginas de `split_lines` no lugar do que houver em `box`.
static func show_lines(lines: Array, box: Container) -> void:
	for child in box.get_children():
		box.remove_child(child)
		child.queue_free()
	for line: Array in lines:
		var label := Label.new()
		label.theme_type_variation = line[1]
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.text = line[0]
		box.add_child(label)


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
