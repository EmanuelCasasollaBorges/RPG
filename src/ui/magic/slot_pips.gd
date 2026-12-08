class_name SlotPips
extends Control
## Espaços de magia: o número de cada nível e uma gema por espaço, apagada se já foi gasto.

const _INK := Color("1b1a2c")
const _TEXT := Color("3d2a2e")
const _FULL := Color("4f8fe0")
const _SPENT := Color("8b7a72", 0.55)
const _FONT_SIZE := 18
const _GEM := 13.0
const _GEM_GAP := 2.0
const _LEVEL_GAP := 9.0
const _HEIGHT := 24.0

## Para cada nível, quantos restam e quantos há.
var _levels: Array[Vector2i] = []


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func display(magic: Spellcasting) -> void:
	_levels.clear()
	for level in range(1, magic.get_max_level() + 1 if magic != null else 0):
		_levels.append(Vector2i(magic.get_slots_left(level), magic.get_max_slots(level)))
	visible = not _levels.is_empty()
	custom_minimum_size = Vector2(_measure(), _HEIGHT)
	queue_redraw()


func _measure() -> float:
	var width := 0.0
	for index in _levels.size():
		width += _get_number_width(index) + _levels[index].y * (_GEM + _GEM_GAP) + _LEVEL_GAP
	return maxf(width - _LEVEL_GAP, 0.0)


func _get_number_width(index: int) -> float:
	return _get_font().get_string_size(
		str(index + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, _FONT_SIZE
	).x + 3.0


func _get_font() -> Font:
	return get_theme_font("font", &"InkStrongLabel")


func _draw() -> void:
	var x := 0.0
	var font := _get_font()
	var base := _HEIGHT / 2.0 + font.get_ascent(_FONT_SIZE) / 2.0 - 2.0
	for index in _levels.size():
		draw_string(
			font, Vector2(x, base), str(index + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, _FONT_SIZE, _TEXT
		)
		x += _get_number_width(index)
		for gem in _levels[index].y:
			_draw_gem(Vector2(x + _GEM / 2.0, _HEIGHT / 2.0), gem < _levels[index].x)
			x += _GEM + _GEM_GAP
		x += _LEVEL_GAP


func _draw_gem(center: Vector2, is_full: bool) -> void:
	var radius := _GEM / 2.0
	draw_colored_polygon(_create_diamond(center, radius), _INK)
	draw_colored_polygon(_create_diamond(center, radius - 2.0), _FULL if is_full else _SPENT)
	if is_full:
		draw_colored_polygon(
			_create_diamond(center - Vector2(1.5, 1.5), radius - 5.0), _FULL.lightened(0.6)
		)


func _create_diamond(center: Vector2, radius: float) -> PackedVector2Array:
	return PackedVector2Array([
		center + Vector2(0.0, -radius), center + Vector2(radius, 0.0), center + Vector2(0.0, radius),
		center + Vector2(-radius, 0.0),
	])
