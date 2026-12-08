class_name MagicIcon
extends TextureRect
## Desenho de uma magia ou de um talento. Com moldura dourada, alguém se concentra nela.

const _GOLD := Color("ffcf4a")
const _INK := Color("1b1a2c")

var is_concentrated := false:
	set(value):
		is_concentrated = value
		queue_redraw()


func _init(side := 24.0, path := "") -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2.ONE * side
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if not path.is_empty():
		texture = load(path)


func _draw() -> void:
	if is_concentrated:
		draw_rect(Rect2(Vector2.ZERO, size).grow(1.0), _INK, false, 1.0)
		draw_rect(Rect2(Vector2.ZERO, size), _GOLD, false, 2.0)
