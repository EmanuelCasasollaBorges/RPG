class_name CommandOption
extends PanelContainer
## Uma opção da barra de comandos: um ícone na moldura, aceso se for possível escolhê-la.

signal hovered
signal clicked

const _ICONS_FOLDER := "res://assets/icons/actions"
const _SIZE := 50.0
const _IMPOSSIBLE_COLOR := Color(0.62, 0.58, 0.62, 0.55)

var is_selected := false:
	set(value):
		is_selected = value
		theme_type_variation = &"SelectedIconPanel" if value else &"IconPanel"

var _icon := TextureRect.new()


func _init(option: Dictionary) -> void:
	custom_minimum_size = Vector2.ONE * _SIZE
	is_selected = false
	_icon.texture = load(get_icon_path(option.icon))
	_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_icon.modulate = Color.WHITE if option.problem.is_empty() else _IMPOSSIBLE_COLOR
	add_child(_icon)
	mouse_entered.connect(hovered.emit)


func _gui_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
		clicked.emit()


## Um ícone sem pasta é de uma ação.
static func get_icon_path(icon: String) -> String:
	if "/" in icon:
		return "res://assets/icons/%s.png" % icon
	return _ICONS_FOLDER.path_join(icon + ".png")
