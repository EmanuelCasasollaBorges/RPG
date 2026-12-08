class_name HealthBar
extends Control
## Barra de vida. A parte clara é a que acabou de ser perdida.

const _INK := Color("1b1a2c")
const _EMPTY := Color("4a3340")
const _LOST := Color("fff1c9")
const _TEMPORARY := Color("7fc4ee")
const _GOOD := Color("62b84f")
const _HURT := Color("e3a93b")
const _BAD := Color("d8453e")
const _DRAIN_SPEED := 0.9
const _BORDER := 2.0

var _part := 1.0
var _temporary := 0.0
var _shown := 1.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(delta: float) -> void:
	if _shown != _part:
		_shown = move_toward(_shown, _part, _DRAIN_SPEED * delta)
		queue_redraw()


func show_points(points: int, maximum: int, temporary := 0, is_instant := false) -> void:
	_part = clampf(points / float(maximum), 0.0, 1.0)
	_temporary = clampf(temporary / float(maximum), 0.0, 1.0)
	if is_instant or _part > _shown:
		_shown = _part
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), _INK)
	var inner := Rect2(Vector2.ZERO, size).grow(-_BORDER)
	draw_rect(inner, _EMPTY)
	_draw_part(inner, _shown, _LOST)
	var color := _GOOD
	if _part <= 0.25:
		color = _BAD
	elif _part <= 0.5:
		color = _HURT
	_draw_part(inner, _part, color)
	if _temporary > 0.0:
		var line := Rect2(inner.position, Vector2(inner.size.x * _temporary, inner.size.y / 2.0))
		draw_rect(line, _TEMPORARY)


## A linha de cima é mais clara, como nas outras peças da interface.
func _draw_part(inner: Rect2, part: float, color: Color) -> void:
	var width := roundf(inner.size.x * part)
	if part > 0.0:
		width = maxf(width, 2.0)
	draw_rect(Rect2(inner.position, Vector2(width, inner.size.y)), color)
	draw_rect(Rect2(inner.position, Vector2(width, 2.0)), color.lightened(0.3))
