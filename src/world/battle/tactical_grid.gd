class_name TacticalGrid
extends Node2D
## Casas da luta, desenhadas sobre o chão: a grade, até onde dá para ir, o caminho e o cursor.

const _CELL := preload("res://assets/battle/cell.png")
const _GRID := preload("res://assets/battle/grid.png")
const _STEP := preload("res://assets/battle/step.png")
const _CORNERS := preload("res://assets/battle/corners.png")

const _MARKS_HEIGHT := 5
const _FADE_DURATION := 0.35
const _REACH_COLOR := Color(0.4, 0.7, 1.0, 1.0)
const _TARGET_COLOR := Color(1.0, 0.3, 0.24, 1.0)
const _AREA_COLOR := Color(1.0, 0.6, 0.2, 1.0)
const _DIFFICULT_COLOR := Color(0.95, 0.85, 0.3, 0.45)
const _GRID_COLOR := Color(1, 1, 1, 0.9)
## Lado de cada canto do cursor na imagem, e quanto ele passa da casa.
const _CORNER := 12.0
const _CORNER_OUTSET := 4.0

var _grid: BattleGrid
## O que destacar, como em `BattleHud.highlight_changed`.
var _highlight: Dictionary = {}
var _time := 0.0
var _marks := Node2D.new()


func _ready() -> void:
	# No escuro da caverna, a grade continua legível.
	material = CanvasItemMaterial.new()
	material.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	z_index = -1
	modulate.a = 0.0
	_marks.use_parent_material = true
	_marks.z_index = _MARKS_HEIGHT
	_marks.z_as_relative = false
	_marks.draw.connect(_draw_marks)
	add_child(_marks)


func _process(delta: float) -> void:
	if _highlight.has("cursor"):
		_time += delta
		_marks.queue_redraw()


func open(grid: BattleGrid) -> void:
	_grid = grid
	_highlight = {}
	queue_redraw()
	_marks.queue_redraw()
	create_tween().tween_property(self, "modulate:a", 1.0, _FADE_DURATION)


func close() -> void:
	_highlight = {}
	queue_redraw()
	_marks.queue_redraw()
	create_tween().tween_property(self, "modulate:a", 0.0, _FADE_DURATION)


func show_highlight(highlight: Dictionary) -> void:
	_highlight = highlight
	queue_redraw()
	_marks.queue_redraw()


func _draw() -> void:
	if _grid == null:
		return
	for y in range(_grid.area.position.y, _grid.area.end.y):
		for x in range(_grid.area.position.x, _grid.area.end.x):
			var cell := Vector2i(x, y)
			if _grid.is_blocked(cell):
				continue
			_draw_cell(_GRID, cell, _GRID_COLOR)
			if _grid.is_difficult(cell):
				_draw_cell(_CELL, cell, _DIFFICULT_COLOR)
	for cell: Vector2i in _highlight.get("reach", []):
		_draw_cell(_CELL, cell, _REACH_COLOR)
	for cell: Vector2i in _highlight.get("area", []):
		_draw_cell(_CELL, cell, _AREA_COLOR)
	for cell: Vector2i in _highlight.get("targets", []):
		_draw_cell(_CELL, cell, _TARGET_COLOR)


## O caminho e o cursor ficam por cima de arbustos e pessoas.
func _draw_marks() -> void:
	for cell: Vector2i in _highlight.get("path", []):
		_marks.draw_texture(_STEP, Vector2(cell * BattleGround.CELL_SIZE))
	if _highlight.has("cursor"):
		_draw_cursor(_highlight.cursor, _highlight.get("cursor_size", 1))


func _draw_cell(texture: Texture2D, cell: Vector2i, color: Color) -> void:
	draw_texture(texture, Vector2(cell * BattleGround.CELL_SIZE), color)


func _draw_cursor(cell: Vector2i, size: int) -> void:
	var swell := _CORNER_OUTSET + roundf(sin(_time * 5.0) * 1.5)
	var rect := BattleGround.to_rect(Rect2i(cell, Vector2i.ONE * size)).grow(swell)
	var far := _CORNERS.get_width() - _CORNER
	for corner: Vector2 in [Vector2.ZERO, Vector2.RIGHT, Vector2.DOWN, Vector2.ONE]:
		_marks.draw_texture_rect_region(
			_CORNERS,
			Rect2(rect.position + corner * (rect.size - Vector2.ONE * _CORNER), Vector2.ONE * _CORNER),
			Rect2(corner * far, Vector2.ONE * _CORNER)
		)
