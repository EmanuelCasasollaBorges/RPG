class_name NameStep
extends CreationStep
## Etapa do nome: teclado na tela para controles e digitação para o jogador 1.

const _COLUMNS := 8
const _LETTERS := "ABCDEFGHIJKLMNOPQRSTUVWXYZÁÂÃÉÊÍÓÔÕÚÜÇ-'"
const _SPACE := " "
const _ERASE := "erase"

var _field: LineEdit
## Teclas por linha. A última linha tem só as teclas largas.
var _key_rows: Array[Array] = []
var _cursor := Vector2i.ZERO


func _ready() -> void:
	_create_field()
	_create_keys()
	_select(Vector2i.ZERO)


func get_title() -> String:
	return "Nome"


func get_problem() -> String:
	sheet.trim_name()
	_show_name()
	return sheet.get_name_problem()


func wants_typing() -> bool:
	return true


func move(direction: Vector2i) -> void:
	var row := wrapi(_cursor.y + direction.y, 0, _key_rows.size())
	var column := _cursor.x
	if _key_rows[row].size() != _key_rows[_cursor.y].size():
		# Mantém a posição na tela ao passar entre letras e teclas largas.
		@warning_ignore("integer_division")
		column = column * _key_rows[row].size() / _key_rows[_cursor.y].size()
	column = wrapi(column + direction.x, 0, _key_rows[row].size())
	_select(Vector2i(column, row))


func press() -> bool:
	var key: Button = _key_rows[_cursor.y][_cursor.x]
	_type(key.get_meta("value"))
	return true


func _create_field() -> void:
	_field = LineEdit.new()
	_field.placeholder_text = "Nome do herói"
	_field.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_field.custom_minimum_size.y = 38.0
	_field.context_menu_enabled = false
	_field.editable = slot.accepts_keyboard()
	_field.focus_mode = Control.FOCUS_ALL if slot.accepts_keyboard() else Control.FOCUS_NONE
	_field.text_changed.connect(_on_text_changed)
	add_child(_field)
	_show_name()
	if slot.accepts_keyboard():
		_field.grab_focus()
		_field.edit()


func _create_keys() -> void:
	var row_box: HBoxContainer
	for index in _LETTERS.length():
		if index % _COLUMNS == 0:
			row_box = _add_key_row()
		_add_key(row_box, _LETTERS[index], _LETTERS[index])
	row_box = _add_key_row()
	_add_key(row_box, "Espaço", _SPACE)
	_add_key(row_box, "Apagar", _ERASE)


func _add_key_row() -> HBoxContainer:
	var row_box := HBoxContainer.new()
	row_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row_box.add_theme_constant_override("separation", 3)
	add_child(row_box)
	_key_rows.append([])
	return row_box


func _add_key(row_box: HBoxContainer, text: String, value: String) -> void:
	var key := Button.new()
	var cell := Vector2i(_key_rows[-1].size(), _key_rows.size() - 1)
	key.text = text
	key.theme_type_variation = &"KeyButton"
	key.focus_mode = Control.FOCUS_NONE
	key.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	key.size_flags_stretch_ratio = 1.0
	key.custom_minimum_size = Vector2(20, 28)
	key.set_meta("value", value)
	key.pressed.connect(_on_key_clicked.bind(cell))
	row_box.add_child(key)
	_key_rows[-1].append(key)


func _select(cell: Vector2i) -> void:
	MenuSounds.touch()
	_cursor = cell
	for row in _key_rows.size():
		for column in _key_rows[row].size():
			var key: Button = _key_rows[row][column]
			# Quem usa só teclado e mouse digita ou clica, então não precisa do cursor.
			var is_selected := (
				cell == Vector2i(column, row) and slot.device_id != InputDevice.KEYBOARD
			)
			key.theme_type_variation = &"SelectedKeyButton" if is_selected else &"KeyButton"


func _type(value: String) -> void:
	var current := sheet.character_name
	if value == _ERASE:
		sheet.character_name = current.left(-1)
	else:
		# Só a primeira letra de cada palavra fica maiúscula.
		var starts_word := current.is_empty() or current[-1] in [" ", "-", "'"]
		var letter := value if starts_word else value.to_lower()
		sheet.character_name = CharacterSheet.clean_name(current + letter)
	_show_name()
	changed.emit()


func _show_name() -> void:
	_field.text = sheet.character_name
	_field.caret_column = _field.text.length()


func _on_text_changed(text: String) -> void:
	var caret := _field.caret_column
	sheet.character_name = CharacterSheet.clean_name(text)
	if sheet.character_name != text:
		_field.text = sheet.character_name
		_field.caret_column = maxi(caret - (text.length() - sheet.character_name.length()), 0)
	changed.emit()


func _on_key_clicked(cell: Vector2i) -> void:
	MenuSounds.run(func() -> void:
		_select(cell)
		press()
	)
