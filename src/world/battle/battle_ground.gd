class_name BattleGround
## Lê o cenário e o transforma nas casas de uma luta.
##
## Tudo o que impede de andar na exploração impede na luta. Quanto um obstáculo protege vem do grupo
## da cena dele: `cover_total`, `cover_half` ou, sem grupo, três quartos. O que está em
## `difficult_terrain` atrapalha o passo sem bloqueá-lo.

## Lado de uma casa, em pixels do mapa. São os 5 pés das regras.
const CELL_SIZE := 32

const COVER_TOTAL := &"cover_total"
const COVER_HALF := &"cover_half"
const DIFFICULT_TERRAIN := &"difficult_terrain"

## Casas livres em volta de quem começa a luta, e o tamanho que a arena nunca passa.
const _MARGIN := 7
const _MAX_SIZE := Vector2i(36, 20)
## Uma casa é bloqueada se algo ocupar este quadrado no meio dela.
const _PROBE_SIZE := 20.0
const _SOLID_LAYER := 1
const _MAX_RESULTS := 8


## Casas em volta dos pontos dados, já com os obstáculos do mapa. As posições são globais.
static func create(map: GameMap, points: Array[Vector2]) -> BattleGrid:
	var grid := BattleGrid.new(_choose_area(map, points))
	var probe := PhysicsShapeQueryParameters2D.new()
	probe.shape = RectangleShape2D.new()
	probe.shape.size = Vector2.ONE * _PROBE_SIZE
	probe.collision_mask = _SOLID_LAYER
	var space := map.get_world_2d().direct_space_state
	for y in range(grid.area.position.y, grid.area.end.y):
		for x in range(grid.area.position.x, grid.area.end.x):
			var cell := Vector2i(x, y)
			probe.transform = Transform2D(0.0, to_position(cell))
			var bodies := space.intersect_shape(probe, _MAX_RESULTS)
			if bodies.is_empty():
				continue
			var cover := BattleGrid.Cover.NONE
			for body in bodies:
				cover = maxi(cover, _get_cover(map, body.collider, cell)) as BattleGrid.Cover
			grid.block(cell, cover)
	_mark_difficult_terrain(map, grid)
	return grid


static func to_cell(position: Vector2) -> Vector2i:
	return Vector2i((position / CELL_SIZE).floor())


## Meio de um espaço, em coordenadas globais.
static func to_position(cell: Vector2i, size := 1) -> Vector2:
	return (Vector2(cell) + Vector2.ONE * size / 2.0) * CELL_SIZE


static func to_rect(cells: Rect2i) -> Rect2:
	return Rect2(cells.position * CELL_SIZE, cells.size * CELL_SIZE)


static func _choose_area(map: GameMap, points: Array[Vector2]) -> Rect2i:
	var bounds := map.get_bounds()
	var map_area := Rect2i(
		Vector2i((bounds.position / CELL_SIZE).ceil()), Vector2i((bounds.size / CELL_SIZE).floor())
	)
	var area := Rect2i(to_cell(points[0]), Vector2i.ONE)
	for point in points:
		area = area.merge(Rect2i(to_cell(point), Vector2i.ONE))
	var needed := area
	area = area.grow(_MARGIN)
	for axis: int in [Vector2i.AXIS_X, Vector2i.AXIS_Y]:
		# Nunca corta quem já está na luta.
		var length := mini(area.size[axis], maxi(_MAX_SIZE[axis], needed.size[axis] + 2))
		@warning_ignore("integer_division")
		area.position[axis] += (area.size[axis] - length) / 2
		area.size[axis] = length
	return area.intersection(map_area)


static func _get_cover(map: GameMap, collider: Object, cell: Vector2i) -> BattleGrid.Cover:
	if collider is TileMapLayer:
		# Um obstáculo sem chão é água: impede o passo, mas não a vista.
		return BattleGrid.Cover.TOTAL if map.has_ground(to_position(cell)) else BattleGrid.Cover.NONE
	var node := collider as Node
	while node != null and node != map.get_parent():
		if node.is_in_group(COVER_TOTAL):
			return BattleGrid.Cover.TOTAL
		if node.is_in_group(COVER_HALF) or node is Npc:
			return BattleGrid.Cover.HALF
		node = node.get_parent()
	return BattleGrid.Cover.THREE_QUARTERS


static func _mark_difficult_terrain(map: GameMap, grid: BattleGrid) -> void:
	for node: Node2D in map.get_tree().get_nodes_in_group(DIFFICULT_TERRAIN):
		# A origem das plantas fica na base do desenho, e não no meio da casa que elas cobrem.
		var cell := to_cell(node.global_position - Vector2(0.0, 8.0))
		if map.is_ancestor_of(node) and grid.area.has_point(cell) and not grid.is_blocked(cell):
			grid.set_difficult(cell)


## Casa livre mais próxima em que cabe alguém com esse lado. Marca o lugar como ocupado na grade,
## que por isso deve ser só de quem arruma os participantes.
static func find_place(grid: BattleGrid, near: Vector2i, size: int) -> Vector2i:
	for distance in maxi(grid.area.size.x, grid.area.size.y):
		for y in range(-distance, distance + 1):
			for x in range(-distance, distance + 1):
				var cell := near + Vector2i(x, y)
				if maxi(absi(x), absi(y)) == distance and grid.has_room(cell, size):
					for part in BattleGrid.list_cells(cell, size):
						grid.block(part)
					return cell
	return near
