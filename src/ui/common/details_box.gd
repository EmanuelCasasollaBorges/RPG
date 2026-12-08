class_name DetailsBox
extends VBoxContainer
## Coluna de textos sobre o que está escolhido: um título e o que se sabe dele.

const TITLE_SIZE := 24
const TEXT_SIZE := 19
const NOTE_SIZE := 18


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override("separation", 3)


func clear() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()


func show_text(title: String, text := "") -> void:
	clear()
	add_title(title)
	if not text.is_empty():
		add_text(text)


func add_title(text: String, font_size := TITLE_SIZE) -> void:
	_add(text, &"InkTitleLabel", font_size)


func add_text(text: String) -> void:
	_add(text, &"InkLabel", TEXT_SIZE)


## Um número ou uma regra, com destaque.
func add_fact(text: String) -> void:
	_add("• %s" % text, &"InkStrongLabel", TEXT_SIZE)


func add_note(text: String) -> void:
	_add(text, &"InkLabel", NOTE_SIZE)


func add_kind(text: String) -> void:
	_add(text, &"InkStrongLabel", NOTE_SIZE)


func add_warning(text: String) -> void:
	_add(text, &"WarningLabel", NOTE_SIZE)


func _add(text: String, style: StringName, font_size: int) -> Label:
	var label := Label.new()
	label.theme_type_variation = style
	label.add_theme_font_size_override("font_size", font_size)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.text = text
	add_child(label)
	return label
