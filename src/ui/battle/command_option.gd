class_name CommandOption
extends PanelContainer
## Uma opção da barra de comandos: um ícone na moldura, aceso se for possível escolhê-la.

signal hovered
signal clicked

const _ICONS_FOLDER := "res://assets/icons/actions"
const _SIZE := 50.0
const _IMPOSSIBLE_COLOR := Color(0.62, 0.58, 0.62, 0.55)
const _LETTER_SIZE := 32
const _FADED_ALPHA := 0.45

var is_selected := false:
	set(value):
		is_selected = value
		if value:
			MenuSounds.touch()
		theme_type_variation = &"SelectedIconPanel" if value else &"IconPanel"

## Há mais opções depois dela.
var is_faded := false:
	set(value):
		is_faded = value
		modulate.a = _FADED_ALPHA if value and not is_selected else 1.0


func _init(option: Dictionary) -> void:
	custom_minimum_size = Vector2.ONE * _SIZE
	is_selected = false
	mouse_entered.connect(hovered.emit)
	if option.has("letter"):
		_add_letter(option)
	else:
		_add_icon(option)


func _add_icon(option: Dictionary) -> void:
	var icon := TextureRect.new()
	icon.texture = load(get_icon_path(option.icon))
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.modulate = Color.WHITE if option.problem.is_empty() else _IMPOSSIBLE_COLOR
	add_child(icon)


## Um número no lugar do desenho, como o nível de um espaço de magia.
func _add_letter(option: Dictionary) -> void:
	var label := Label.new()
	label.text = option.letter
	label.theme_type_variation = &"BannerLabel"
	label.add_theme_font_size_override("font_size", _LETTER_SIZE)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.modulate = Color.WHITE if option.problem.is_empty() else _IMPOSSIBLE_COLOR
	add_child(label)


func _gui_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
		MenuSounds.run(clicked.emit)


## Um ícone sem pasta é de uma ação.
static func get_icon_path(icon: String) -> String:
	if "/" in icon:
		return "res://assets/icons/%s.png" % icon
	return _ICONS_FOLDER.path_join(icon + ".png")
