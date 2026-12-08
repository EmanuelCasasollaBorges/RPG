class_name LoadBar
extends Control
## Quanto do que alguém aguenta já está sendo carregado.

const _INK := Color("1b1a2c")
const _EMPTY := Color("4a3340")
const _LIGHT := Color("c98a3d")
const _FULL := Color("d8453e")
const _BORDER := 2.0
## A partir daqui a barra avisa que está quase cheia.
const _ALMOST_FULL := 0.9

var _part := 0.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func show_load(weight: int, capacity: int) -> void:
	_part = clampf(weight / float(maxi(capacity, 1)), 0.0, 1.0)
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), _INK)
	var inner := Rect2(Vector2.ZERO, size).grow(-_BORDER)
	draw_rect(inner, _EMPTY)
	var color := _FULL if _part >= _ALMOST_FULL else _LIGHT
	var width := roundf(inner.size.x * _part)
	draw_rect(Rect2(inner.position, Vector2(width, inner.size.y)), color)
	draw_rect(Rect2(inner.position, Vector2(width, 2.0)), color.lightened(0.3))
