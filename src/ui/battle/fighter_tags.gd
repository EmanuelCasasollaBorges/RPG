class_name FighterTags
extends Control
## O que acompanha cada participante no mapa: a vida, as condições e os números que sobem dele.
##
## Fica na interface, para ter sempre o mesmo tamanho na tela, com a câmera perto ou longe.

const DAMAGE_COLOR := Color("ff6a55")
const CRITICAL_COLOR := Color("ffd24a")
const HEAL_COLOR := Color("8ee06f")
const NOTE_COLOR := Color("fff6e0")

const _BAR_HEIGHT := 9.0
## Largura da barra para um corpo de uma casa, em pixels do mapa. Assim, as de vizinhos não se
## tocam.
const _BAR_WIDTH := 28.0
const _MAX_BAR_WIDTH := 56.0
const _GAP := 8.0
const _ICON_SIZE := 24.0
const _TEXT_DURATION := 1.1
const _TEXT_RISE := 46.0
## Sinais de estado que têm ícone.
const _ICONS: Dictionary[String, Texture2D] = {
	Conditions.PRONE: preload("res://assets/icons/actions/prone.png"),
	Conditions.POISONED: preload("res://assets/icons/actions/poisoned.png"),
	"dodging": preload("res://assets/icons/actions/dodge.png"),
	"hidden": preload("res://assets/icons/actions/hide.png"),
	"readied": preload("res://assets/icons/actions/ready.png"),
	"dying": preload("res://assets/icons/actions/death_save.png"),
}

## Um por participante: o desenho no mapa, a caixa na tela e a barra.
var _visuals: Dictionary[String, BodyVisual] = {}
var _boxes: Dictionary[String, VBoxContainer] = {}
var _bars: Dictionary[String, HealthBar] = {}
var _icon_rows: Dictionary[String, HBoxContainer] = {}
var _marks: Dictionary[String, Label] = {}


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(_delta: float) -> void:
	for id in _boxes:
		_place(id)


func add(combatant: Combatant, visual: BodyVisual) -> void:
	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.alignment = BoxContainer.ALIGNMENT_END
	box.add_theme_constant_override("separation", 2)
	var mark := _create_label("", 22, NOTE_COLOR)
	mark.hide()
	box.add_child(mark)
	var icons := HBoxContainer.new()
	icons.alignment = BoxContainer.ALIGNMENT_CENTER
	icons.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icons.add_theme_constant_override("separation", 0)
	box.add_child(icons)
	var bar := HealthBar.new()
	bar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.add_child(bar)
	add_child(box)
	bar.show_points(combatant.vitality.hit_points, combatant.vitality.max_hit_points, 0, true)
	_visuals[combatant.id] = visual
	_boxes[combatant.id] = box
	_bars[combatant.id] = bar
	_icon_rows[combatant.id] = icons
	_marks[combatant.id] = mark
	refresh(combatant)


func remove(id: String) -> void:
	if _boxes.has(id):
		_boxes[id].queue_free()
		for part: Dictionary in [_visuals, _boxes, _bars, _icon_rows, _marks]:
			part.erase(id)


func clear() -> void:
	for id: String in _boxes.keys():
		remove(id)


func show_points(combatant: Combatant, points: int, temporary: int) -> void:
	if _bars.has(combatant.id):
		_bars[combatant.id].show_points(points, combatant.vitality.max_hit_points, temporary)


## Troca os ícones de estado.
func refresh(combatant: Combatant) -> void:
	if not _icon_rows.has(combatant.id):
		return
	var row := _icon_rows[combatant.id]
	for icon in row.get_children():
		row.remove_child(icon)
		icon.queue_free()
	for state in _list_states(combatant):
		var icon := TextureRect.new()
		icon.texture = _ICONS[state]
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.custom_minimum_size = Vector2.ONE * _ICON_SIZE
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(icon)


## Texto fixo sobre alguém, como a chance de acerto. Vazio, para tirá-lo.
func mark(id: String, text: String) -> void:
	for other in _marks:
		_marks[other].visible = other == id and not text.is_empty()
		_marks[other].text = text


## Texto que sobe de alguém e some.
func float_text(id: String, text: String, color := NOTE_COLOR, font_size := 30) -> void:
	if not _visuals.has(id):
		return
	var label := _create_label(text, font_size, color)
	label.theme_type_variation = &"BannerLabel"
	label.add_theme_constant_override("outline_size", 10)
	add_child(label)
	var start := _get_top(id) - Vector2(label.get_minimum_size().x / 2.0, 34.0)
	label.position = start
	label.pivot_offset = label.get_minimum_size() / 2.0
	label.scale = Vector2.ONE * 0.6
	var tween := label.create_tween()
	tween.tween_property(label, "scale", Vector2.ONE, 0.12).set_trans(Tween.TRANS_BACK)
	tween.parallel().tween_property(
		label, "position:y", start.y - _TEXT_RISE, _TEXT_DURATION
	).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tween.parallel().tween_property(label, "modulate:a", 0.0, 0.35).set_delay(_TEXT_DURATION - 0.35)
	tween.tween_callback(label.queue_free)


func _list_states(combatant: Combatant) -> Array[String]:
	if combatant.vitality.is_dying:
		return ["dying"]
	var states: Array[String] = []
	if combatant.is_hidden:
		states.append("hidden")
	if combatant.is_dodging:
		states.append("dodging")
	if combatant.readied != null:
		states.append("readied")
	for condition: String in combatant.conditions.get_all():
		if _ICONS.has(condition):
			states.append(condition)
	return states


func _place(id: String) -> void:
	var box := _boxes[id]
	var zoom := _visuals[id].get_viewport().get_canvas_transform().get_scale().x
	_bars[id].custom_minimum_size = Vector2(minf(_BAR_WIDTH * zoom, _MAX_BAR_WIDTH), _BAR_HEIGHT)
	box.visible = _visuals[id].is_visible_in_tree()
	box.size = box.get_combined_minimum_size()
	box.position = (_get_top(id) - Vector2(box.size.x / 2.0, box.size.y)).round()


## Ponto da tela logo acima da cabeça. Quem está no chão é mais baixo.
func _get_top(id: String) -> Vector2:
	var visual := _visuals[id]
	var height := visual.get_height() * (0.6 if visual.is_down() else 1.0)
	var point := visual.global_position - Vector2(0.0, height)
	return visual.get_viewport().get_canvas_transform() * point - Vector2(0.0, _GAP)


func _create_label(text: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.theme_type_variation = &"BackdropLabel"
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label
