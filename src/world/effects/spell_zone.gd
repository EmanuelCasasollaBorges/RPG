class_name SpellZone
extends Node2D
## Área de uma magia que continua no mapa. Fica no chão, sob os pés de todos.

const _FADE_DURATION := 0.4
const _CELL := float(BattleGround.CELL_SIZE)
const _FILL_ALPHA := 0.2
const _BORDER_ALPHA := 0.75
const _WISP_COUNT := 6

var _kind := ""
var _color := Color.WHITE
var _cells: Dictionary[Vector2i, bool] = {}
var _center := Vector2.ZERO


func _init(kind: String, color: Color) -> void:
	_kind = kind
	_color = color
	z_index = -1
	material = CanvasItemMaterial.new()
	material.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	modulate.a = 0.0


func _ready() -> void:
	create_tween().tween_property(self, "modulate:a", 1.0, _FADE_DURATION)


func _process(_delta: float) -> void:
	queue_redraw()


## Muda as casas, como as de uma área que acompanha alguém.
func cover(cells: Array) -> void:
	_cells.clear()
	_center = Vector2.ZERO
	for cell: Vector2i in cells:
		_cells[cell] = true
		_center += BattleGround.to_position(cell) / cells.size()
	queue_redraw()


func fade() -> void:
	var tween := create_tween()
	tween.tween_property(self, "modulate:a", 0.0, _FADE_DURATION)
	tween.tween_callback(queue_free)


func _draw() -> void:
	var time := Time.get_ticks_msec() / 1000.0
	for cell in _cells:
		var corner := Vector2(cell) * _CELL
		draw_rect(Rect2(corner, Vector2.ONE * _CELL), Color(_color, _FILL_ALPHA))
		_draw_border(cell, corner)
		if _kind == "grease":
			_draw_puddle(cell, corner)
	if _kind == "spirits":
		_draw_wisps(time)


## Só por fora, para a área parecer uma só.
func _draw_border(cell: Vector2i, corner: Vector2) -> void:
	var sides: Dictionary[Vector2i, Array] = {
		Vector2i.UP: [Vector2.ZERO, Vector2.RIGHT], Vector2i.DOWN: [Vector2.DOWN, Vector2.ONE],
		Vector2i.LEFT: [Vector2.ZERO, Vector2.DOWN], Vector2i.RIGHT: [Vector2.RIGHT, Vector2.ONE],
	}
	for side in sides:
		if not _cells.has(cell + side):
			draw_line(
				corner + sides[side][0] * _CELL, corner + sides[side][1] * _CELL,
				Color(_color, _BORDER_ALPHA), 2.0
			)


## Manchas que não mudam de lugar entre um quadro e outro.
func _draw_puddle(cell: Vector2i, corner: Vector2) -> void:
	for index in 3:
		var seed_value := hash(cell * 31 + Vector2i(index, index))
		var offset := Vector2(7 + seed_value % 18, 7 + (seed_value >> 5) % 18)
		var radius := 5.0 + seed_value % 4
		draw_circle(corner + offset, radius, Color(_color.darkened(0.5), 0.55))
		draw_rect(
			Rect2(corner + offset - Vector2(radius * 0.5, radius * 0.5), Vector2(4.0, 2.0)),
			Color(_color.lightened(0.6), 0.8)
		)


## Luzes que giram em volta de quem as chamou.
func _draw_wisps(time: float) -> void:
	for index in _WISP_COUNT:
		var angle := index * TAU / _WISP_COUNT + time * 0.9
		var radius := 62.0 + sin(time * 1.7 + index) * 12.0
		for tail in 5:
			var point := _center + Vector2.from_angle(angle - tail * 0.09) * radius * Vector2(1.0, 0.8)
			draw_circle(point - Vector2(0.0, 12.0), 5.0 - tail * 0.8, Color(
				_color.lightened(0.5 - tail * 0.1), 0.85 - tail * 0.16
			))
