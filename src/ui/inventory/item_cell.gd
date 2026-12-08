class_name ItemCell
extends PanelContainer
## Um espaço na grade: o ícone do item, a quantidade e a cor da raridade. Sem item, só a moldura, com
## a sombra do que cabe ali.

signal clicked

const SIZE := 54.0

const _RARITY_COLORS: Dictionary[String, Color] = {
	"uncommon": Color("3f8f46"), "rare": Color("3a6fc4"), "very_rare": Color("8a4bc0"),
	"legendary": Color("d07a1e"),
}
const _SHADOW := preload("res://src/ui/inventory/item_shadow.tres")
const _RARITY_WIDTH := 4.0
const _COUNT_SIZE := 18

var is_selected := false:
	set(value):
		is_selected = value
		if value:
			MenuSounds.touch()
		theme_type_variation = &"SelectedIconPanel" if value else &"IconPanel"

var _icon := TextureRect.new()
var _count_label := Label.new()
var _rarity := ""


func _init() -> void:
	custom_minimum_size = Vector2.ONE * SIZE
	is_selected = false
	_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_icon)
	_count_label.theme_type_variation = &"BannerLabel"
	_count_label.add_theme_font_size_override("font_size", _COUNT_SIZE)
	_count_label.add_theme_color_override("font_outline_color", Color("1b1a2c"))
	_count_label.add_theme_constant_override("outline_size", 6)
	_count_label.size_flags_horizontal = Control.SIZE_SHRINK_END
	_count_label.size_flags_vertical = Control.SIZE_SHRINK_END
	_count_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_count_label)


func _gui_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
		MenuSounds.run(clicked.emit)


func _draw() -> void:
	if _RARITY_COLORS.has(_rarity):
		draw_rect(
			Rect2(4.0, size.y - _RARITY_WIDTH - 4.0, size.x - 8.0, _RARITY_WIDTH),
			_RARITY_COLORS[_rarity]
		)


## `count` só aparece se houver mais de um, ou se forem os usos que restam.
func show_item(item: Item, count := 1) -> void:
	_icon.texture = load(item.get_icon_path())
	_icon.material = null
	_count_label.text = str(count) if count > 1 or item.charges > 0 else ""
	_rarity = item.rarity
	queue_redraw()


## Só a moldura, de um espaço livre.
func show_blank() -> void:
	_icon.texture = null
	_count_label.text = ""
	_rarity = ""
	mouse_filter = MOUSE_FILTER_IGNORE


## Só a silhueta de `icon`, um dos ícones de itens.
func show_empty(icon: String) -> void:
	_icon.texture = load("res://assets/icons/items/%s.png" % icon)
	_icon.material = _SHADOW
	_count_label.text = ""
	_rarity = ""
	queue_redraw()
