class_name BattleGrid
extends RefCounted
## Casas da arena: onde se pisa, o que atrapalha o passo e o que tapa a vista. Não conhece ninguém.
##
## As posições são casas inteiras. Uma criatura maior que uma casa é situada pela de cima, à
## esquerda.

## Quanto um obstáculo protege quem está atrás dele.
enum Cover { NONE, HALF, THREE_QUARTERS, TOTAL }

const FEET_PER_CELL := 5
## Bônus da cobertura na classe de armadura e ao resistir com Destreza.
const COVER_BONUS: Array[int] = [0, 2, 5, 0]

const DIRECTIONS: Array[Vector2i] = [
	Vector2i.UP, Vector2i.LEFT, Vector2i.DOWN, Vector2i.RIGHT,
	Vector2i(-1, -1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(1, 1),
]

## Quanto das linhas de visão fica dentro da casa, para não raspar na vizinha.
const _INSET := 0.1
## Linhas tapadas que cada cobertura exige, entre as 4.
const _LINES_FOR_COVER: Array[int] = [0, 2, 3, 4]

var area: Rect2i

var _blocked: Dictionary[Vector2i, bool] = {}
var _covers: Dictionary[Vector2i, Cover] = {}
var _difficult: Dictionary[Vector2i, bool] = {}
## Cobertura já calculada entre dois espaços.
var _known_covers: Dictionary[Array, Cover] = {}


func _init(arena: Rect2i) -> void:
	area = arena


## Impede de pisar na casa. `cover` é o máximo que ela protege.
func block(cell: Vector2i, cover := Cover.TOTAL) -> void:
	_blocked[cell] = true
	_covers[cell] = cover
	_known_covers.clear()


func unblock(cell: Vector2i) -> void:
	_blocked.erase(cell)
	_covers.erase(cell)
	_known_covers.clear()


func set_difficult(cell: Vector2i) -> void:
	_difficult[cell] = true


func is_difficult(cell: Vector2i) -> bool:
	return _difficult.has(cell)


func is_blocked(cell: Vector2i) -> bool:
	return _blocked.has(cell) or not area.has_point(cell)


## Verdadeiro se uma criatura com esse lado cabe ali, sem contar as outras.
func has_room(cell: Vector2i, size := 1) -> bool:
	return not list_cells(cell, size).any(is_blocked)


## Verdadeiro se alguma casa do espaço fica na borda da arena, por onde se foge.
func is_edge(cell: Vector2i, size := 1) -> bool:
	return not area.grow(-1).encloses(Rect2i(cell, Vector2i.ONE * size))


## Todas as casas de um espaço quadrado.
static func list_cells(cell: Vector2i, size := 1) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for y in size:
		for x in size:
			cells.append(cell + Vector2i(x, y))
	return cells


## Distância em pés entre as casas mais próximas de dois espaços. Vizinhos estão a 5.
static func get_distance(
	from: Vector2i, to: Vector2i, from_size := 1, to_size := 1
) -> int:
	var gap := Vector2i.ZERO
	for axis: int in [Vector2i.AXIS_X, Vector2i.AXIS_Y]:
		gap[axis] = maxi(maxi(to[axis] - from[axis] - from_size, from[axis] - to[axis] - to_size), -1)
	return (maxi(gap.x, gap.y) + 1) * FEET_PER_CELL


## Casas alcançáveis e o menor custo de cada uma, em pés, até `budget`.
##
## `occupied` são as casas de outras criaturas: `true` se dá para passar por elas, mas não parar.
## `slow` são as que custam o dobro além das difíceis do terreno. Cada casa traz `cost`, `from`, a
## anterior no caminho, e `can_stop`.
func find_reach(
	start: Vector2i, budget: int, occupied: Dictionary[Vector2i, bool], size := 1,
	is_crawling := false, slow: Dictionary[Vector2i, bool] = {}
) -> Dictionary[Vector2i, Dictionary]:
	var reach: Dictionary[Vector2i, Dictionary] = {
		start: {"cost": 0, "from": start, "can_stop": true}
	}
	# Os custos são múltiplos de 5: uma fila para cada um dispensa ordenar.
	@warning_ignore("integer_division")
	var steps := budget / FEET_PER_CELL
	var queues: Array[Array] = []
	queues.resize(steps + 1)
	queues[0] = [start]
	for step in steps + 1:
		for cell: Vector2i in queues[step]:
			if reach[cell].cost != step * FEET_PER_CELL:
				continue
			for direction in DIRECTIONS:
				var next := cell + direction
				if not can_step(cell, direction, size):
					continue
				var pass_kind := _get_passage(next, size, occupied)
				if pass_kind == _Passage.CLOSED:
					continue
				var is_hard := pass_kind == _Passage.SHARED or _is_hard(next, size, slow)
				var next_step := step + 1 + int(is_hard) + int(is_crawling)
				var cost := next_step * FEET_PER_CELL
				if next_step > steps or (reach.has(next) and reach[next].cost <= cost):
					continue
				reach[next] = {
					"cost": cost, "from": cell, "can_stop": pass_kind == _Passage.FREE
				}
				queues[next_step].append(next)
	return reach


## Caminho até uma casa de `find_reach`, sem contar a de partida.
static func trace_path(
	reach: Dictionary[Vector2i, Dictionary], to: Vector2i
) -> Array[Vector2i]:
	var path: Array[Vector2i] = []
	while reach.has(to) and reach[to].from != to:
		path.push_front(to)
		to = reach[to].from
	return path


## Cobertura que os obstáculos dão a quem está em `to` contra quem está em `from`.
func get_cover(from: Vector2i, to: Vector2i, from_size := 1, to_size := 1) -> Cover:
	var key := [from, to, from_size, to_size]
	if not _known_covers.has(key):
		_known_covers[key] = _measure_cover(from, to, from_size, to_size)
	return _known_covers[key]


## Verdadeiro se a linha entre os centros dos dois espaços passa por uma das casas.
func crosses_any(
	from: Vector2i, to: Vector2i, cells: Dictionary[Vector2i, bool], from_size := 1, to_size := 1
) -> bool:
	var line := list_line(
		Vector2(from) + Vector2.ONE * from_size / 2.0, Vector2(to) + Vector2.ONE * to_size / 2.0
	)
	var ends := list_cells(from, from_size) + list_cells(to, to_size)
	return line.any(
		func(cell: Vector2i) -> bool: return cells.has(cell) and cell not in ends
	)


enum _Passage { CLOSED, SHARED, FREE }


func _get_passage(cell: Vector2i, size: int, occupied: Dictionary[Vector2i, bool]) -> _Passage:
	var passage := _Passage.FREE
	for part in list_cells(cell, size):
		if is_blocked(part):
			return _Passage.CLOSED
		if occupied.has(part):
			if not occupied[part]:
				return _Passage.CLOSED
			passage = _Passage.SHARED
	return passage


func _is_hard(cell: Vector2i, size: int, slow: Dictionary[Vector2i, bool]) -> bool:
	return list_cells(cell, size).any(
		func(part: Vector2i) -> bool: return is_difficult(part) or slow.has(part)
	)


## Um passo na diagonal não corta a quina de um obstáculo.
func can_step(cell: Vector2i, direction: Vector2i, size := 1) -> bool:
	if direction.x == 0 or direction.y == 0:
		return true
	return (
		has_room(cell + Vector2i(direction.x, 0), size)
		and has_room(cell + Vector2i(0, direction.y), size)
	)


## Quem olha escolhe a melhor das suas quinas.
func _measure_cover(from: Vector2i, to: Vector2i, from_size: int, to_size: int) -> Cover:
	var ends := list_cells(from, from_size) + list_cells(to, to_size)
	var best := Cover.TOTAL
	for eye in _list_corners(from, from_size):
		var counts: Array[int] = [4, 0, 0, 0]
		for corner in _list_corners(to, to_size):
			var line_cover := Cover.NONE
			for cell in list_line(eye, corner):
				if cell not in ends:
					line_cover = maxi(line_cover, _covers.get(cell, Cover.NONE)) as Cover
			for level in range(1, line_cover + 1):
				counts[level] += 1
		var cover := Cover.NONE
		for level: int in [Cover.HALF, Cover.THREE_QUARTERS, Cover.TOTAL]:
			if counts[level] >= _LINES_FOR_COVER[level]:
				cover = level as Cover
		best = mini(best, cover) as Cover
		if best == Cover.NONE:
			break
	return best


func _list_corners(cell: Vector2i, size: int) -> Array[Vector2]:
	var near := Vector2(cell) + Vector2.ONE * _INSET
	var far := Vector2(cell) + Vector2.ONE * (size - _INSET)
	return [near, Vector2(far.x, near.y), Vector2(near.x, far.y), far]


## Casas por onde uma linha passa, na ordem.
func list_line(from: Vector2, to: Vector2) -> Array[Vector2i]:
	var cell := Vector2i(from.floor())
	var last := Vector2i(to.floor())
	var cells: Array[Vector2i] = [cell]
	var delta := to - from
	var step := Vector2i(signi(int(signf(delta.x))), signi(int(signf(delta.y))))
	var next := Vector2(INF, INF)
	var stride := Vector2(INF, INF)
	for axis: int in [Vector2i.AXIS_X, Vector2i.AXIS_Y]:
		if step[axis] != 0:
			stride[axis] = absf(1.0 / delta[axis])
			var border := cell[axis] + (1 if step[axis] > 0 else 0)
			next[axis] = (border - from[axis]) / delta[axis]
	while cell != last and minf(next.x, next.y) <= 1.0:
		var axis := Vector2i.AXIS_X if next.x < next.y else Vector2i.AXIS_Y
		cell[axis] += step[axis]
		next[axis] += stride[axis]
		cells.append(cell)
	return cells
