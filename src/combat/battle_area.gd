class_name BattleArea
## Casas que uma magia atinge, conforme a forma dela.
##
## O que parte de um ponto usa `aim` como centro. O que parte de quem conjura vai na direção dela.

## Meia largura de um cone, em relação ao comprimento: ele é tão largo quanto comprido.
const _CONE_SLOPE := 0.5
const _TOLERANCE := 0.01


## Casas da área, sem as que um obstáculo protege.
static func list_cells(
	battle: Battle, caster: Combatant, spell: Spell, aim: Vector2i
) -> Dictionary[Vector2i, bool]:
	@warning_ignore("integer_division")
	var reach: int = spell.area.size / BattleGrid.FEET_PER_CELL
	var origin := caster.cell
	var cells: Array[Vector2i] = []
	match spell.area.shape:
		SpellSchema.SPHERE:
			if spell.distance > 0:
				origin = aim
				cells = _list_sphere(aim, 1, reach)
			else:
				cells = _list_sphere(caster.cell, caster.size, reach)
		SpellSchema.SQUARE:
			origin = aim
			cells = BattleGrid.list_cells(aim, reach)
		SpellSchema.CONE:
			cells = _list_cone(caster.cell, aim, reach)
		SpellSchema.CUBE:
			cells = _list_cube(caster.cell, aim, reach)
		SpellSchema.LINE:
			cells = _list_line(battle.grid, caster.cell, aim, reach)
	cells = cells.filter(
		func(cell: Vector2i) -> bool: return not battle.grid.is_blocked(cell)
	)
	if spell.area.spreads:
		return _flood(battle.grid, origin, cells)
	var found: Dictionary[Vector2i, bool] = {}
	for cell in cells:
		if battle.grid.get_cover(origin, cell) != BattleGrid.Cover.TOTAL:
			found[cell] = true
	return found


## Quem ocupa ao menos uma das casas.
static func list_inside(
	battle: Battle, cells: Dictionary[Vector2i, bool]
) -> Array[Combatant]:
	return battle.get_present().filter(
		func(one: Combatant) -> bool: return is_inside(one, one.cell, cells)
	)


static func is_inside(
	one: Combatant, cell: Vector2i, cells: Dictionary[Vector2i, bool]
) -> bool:
	return BattleGrid.list_cells(cell, one.size).any(
		func(part: Vector2i) -> bool: return cells.has(part)
	)


## Explica por que a área não pode ser apontada para a casa, ou retorna vazio.
static func find_problem(
	battle: Battle, caster: Combatant, spell: Spell, aim: Vector2i
) -> String:
	if spell.distance == 0:
		# A que gira em volta de quem conjura não tem direção.
		var needs_direction: bool = spell.area.shape != SpellSchema.SPHERE
		return "Escolha uma direção." if needs_direction and aim == caster.cell else ""
	if not battle.grid.area.has_point(aim) or battle.grid.is_blocked(aim):
		return "Há um obstáculo ali."
	if BattleGrid.get_distance(caster.cell, aim, caster.size) > spell.distance:
		return "Fora do alcance."
	if battle.grid.get_cover(caster.cell, aim, caster.size) == BattleGrid.Cover.TOTAL:
		return "Não dá para ver esse ponto."
	return ""


static func _list_sphere(center: Vector2i, size: int, reach: int) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for y in range(-reach, reach + size):
		for x in range(-reach, reach + size):
			# Distância até a casa mais próxima do centro, que pode ser uma criatura grande.
			var gap := Vector2(x - clampi(x, 0, size - 1), y - clampi(y, 0, size - 1))
			if gap.length() <= reach + _TOLERANCE:
				cells.append(center + Vector2i(x, y))
	return cells


static func _list_cone(from: Vector2i, aim: Vector2i, reach: int) -> Array[Vector2i]:
	var direction := Vector2(aim - from).normalized()
	var cells: Array[Vector2i] = []
	for y in range(-reach, reach + 1):
		for x in range(-reach, reach + 1):
			var offset := Vector2(x, y)
			var depth := offset.dot(direction)
			# Na diagonal, as casas ficam mais longe que o comprimento: meia casa de folga.
			if depth <= 0.0 or offset.length() > reach + 0.5:
				continue
			if absf(offset.cross(direction)) <= depth * _CONE_SLOPE + _TOLERANCE:
				cells.append(from + Vector2i(x, y))
	return cells


## Quadrado encostado em quem conjura, em uma das oito direções.
static func _list_cube(from: Vector2i, aim: Vector2i, side: int) -> Array[Vector2i]:
	var direction := _snap(Vector2(aim - from))
	var corner := from
	for axis: int in [Vector2i.AXIS_X, Vector2i.AXIS_Y]:
		match direction[axis]:
			1:
				corner[axis] += 1
			-1:
				corner[axis] -= side
			_:
				@warning_ignore("integer_division")
				corner[axis] -= side / 2
	return BattleGrid.list_cells(corner, side)


static func _list_line(
	grid: BattleGrid, from: Vector2i, aim: Vector2i, reach: int
) -> Array[Vector2i]:
	var direction := Vector2(aim - from)
	# O comprimento se conta em casas, como o alcance.
	var longest := maxf(absf(direction.x), absf(direction.y))
	var end := Vector2(from) + Vector2.ONE / 2.0 + direction / longest * reach
	var cells: Array[Vector2i] = []
	for cell in grid.list_line(Vector2(from) + Vector2.ONE / 2.0, end):
		if grid.is_blocked(cell):
			break
		if cell != from:
			cells.append(cell)
	return cells


static func _snap(direction: Vector2) -> Vector2i:
	var angle := snappedf(direction.angle(), PI / 4.0)
	return Vector2i(roundi(cos(angle)), roundi(sin(angle)))


## Casas da lista ligadas ao centro sem atravessar obstáculos.
static func _flood(
	grid: BattleGrid, origin: Vector2i, cells: Array[Vector2i]
) -> Dictionary[Vector2i, bool]:
	var open: Dictionary[Vector2i, bool] = {}
	for cell in cells:
		open[cell] = true
	var found: Dictionary[Vector2i, bool] = {}
	var queue: Array[Vector2i] = [origin]
	while not queue.is_empty():
		var cell: Vector2i = queue.pop_back()
		if not open.has(cell) or found.has(cell):
			continue
		found[cell] = true
		for direction in BattleGrid.DIRECTIONS:
			if grid.can_step(cell, direction):
				queue.append(cell + direction)
	return found
