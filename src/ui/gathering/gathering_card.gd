class_name GatheringCard
extends PanelContainer
## Cartão de um herói da aventura: quem ele é e quem joga com ele hoje.

signal clicked

const _SIZE := Vector2(272, 404)
const _FIGURE_SIZE := Vector2(160, 160)
const _NAME_WIDTH := 148.0
const _MIN_NAME_SIZE := 14
const _ABSENT_COLOR := Color(1.0, 1.0, 1.0, 0.45)

var _slot: PlayerSlot
var _figure := HeroFigure.new()
var _banner := PanelContainer.new()
var _owner_label: Label


func _init() -> void:
	theme_type_variation = &"CompactPanel"
	custom_minimum_size = _SIZE


func _gui_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
		clicked.emit()


func setup(slot: PlayerSlot) -> void:
	_slot = slot
	var content := VBoxContainer.new()
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_theme_constant_override("separation", 8)
	add_child(content)
	_banner.theme_type_variation = &"TintedRibbonPanel"
	_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner.self_modulate = slot.get_color()
	content.add_child(_banner)
	_fit(_add_label(_banner, slot.sheet.character_name, &"BannerLabel", 22))
	_figure.custom_minimum_size = _FIGURE_SIZE
	_figure.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	content.add_child(_figure)
	_figure.display(slot.sheet)
	_add_label(
		content, "%s, nível %d" % [slot.sheet.get_summary(), slot.sheet.level], &"InkStrongLabel", 20
	)
	_owner_label = _add_label(content, "", &"InkLabel", 20)
	_owner_label.custom_minimum_size.y = 84.0
	_owner_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_owner_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER


func refresh() -> void:
	_figure.modulate = _ABSENT_COLOR if _slot.is_absent else Color.WHITE
	if _slot.is_absent:
		_owner_label.text = "Ninguém por enquanto"
	else:
		_owner_label.text = "%s\n%s" % [
			_slot.get_label(), InputDevice.get_display_name(_slot.device_id)
		]


## Diminui a letra até o nome caber na fita.
func _fit(label: Label) -> void:
	var font := label.get_theme_font("font")
	var font_size := label.get_theme_font_size("font_size")
	while font_size > _MIN_NAME_SIZE and font.get_string_size(
		label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size
	).x > _NAME_WIDTH:
		font_size -= 1
	label.add_theme_font_size_override("font_size", font_size)


func _add_label(parent: Node, text: String, variation: StringName, font_size: int) -> Label:
	var label := Label.new()
	label.theme_type_variation = variation
	label.add_theme_font_size_override("font_size", font_size)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	label.clip_text = true
	label.text = text
	parent.add_child(label)
	return label
