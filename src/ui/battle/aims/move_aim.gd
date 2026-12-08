class_name MoveAim
extends BattleAim
## Escolha da casa para onde andar.

var _reach: Dictionary[Vector2i, Dictionary]


func _init(battle: Battle, option: Dictionary) -> void:
	super(battle, option)
	_reach = BattleMoves.find_reach(battle, _actor)


## Casas em que dá para parar.
static func list_stops(reach: Dictionary[Vector2i, Dictionary]) -> Array[Vector2i]:
	return reach.keys().filter(func(cell: Vector2i) -> bool: return reach[cell].can_stop)


func step(direction: Vector2i) -> void:
	_step_cursor(direction)


func point_at(cell: Vector2i) -> bool:
	if _battle.grid.area.has_point(cell):
		cursor = cell
		return true
	return false


func confirm() -> Dictionary:
	var command := {"do": "move", "to": cursor}
	return command if _battle.find_problem(command).is_empty() else {}


func describe() -> Dictionary:
	var highlight := {
		"reach": list_stops(_reach), "cursor": cursor, "cursor_size": _actor.size,
	}
	var left := Strike.to_meters(_actor.get_movement_left())
	var text := "Escolha uma casa. Restam %s m." % left
	var problem := ""
	if cursor != _actor.cell:
		problem = _battle.find_problem({"do": "move", "to": cursor})
		if problem.is_empty():
			var path := BattleGrid.trace_path(_reach, cursor)
			highlight.path = path
			text = "Gasta %s m de %s m." % [Strike.to_meters(_reach[cursor].cost), left]
			var threats := BattleMoves.list_threats(_battle, _actor, path)
			if not threats.is_empty():
				text += "\nCuidado: %s pode atacar quando você sair de perto." % _get_names(threats)
	return {
		"title": "Mover", "text": text, "problem": problem, "marks": {}, "highlight": highlight,
	}
