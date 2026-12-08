class_name AreaAim
extends BattleAim
## Escolha de para onde vai uma magia: o centro de uma área, a direção de um cone ou onde surgir.

var _spell: Spell
## Casas em que dá para surgir. Só para quem se teleporta.
var _places: Array[Vector2i] = []


func _init(battle: Battle, option: Dictionary) -> void:
	super(battle, option)
	_spell = option.spell
	if _spell.has_effect("teleport"):
		_places = _list_places()
	elif not BattleMagic.is_centered(_spell):
		cursor = _suggest()


func step(direction: Vector2i) -> void:
	if BattleMagic.is_centered(_spell):
		return
	_step_cursor(direction)
	# Uma direção nunca é a própria casa.
	if _is_directed() and cursor == _actor.cell:
		_step_cursor(direction)


func point_at(cell: Vector2i) -> bool:
	if BattleMagic.is_centered(_spell):
		return true
	if not _battle.grid.area.has_point(cell):
		return false
	cursor = cell
	return true


func confirm() -> Dictionary:
	return _create_command() if _find_problem(_preview()).is_empty() else {}


func describe() -> Dictionary:
	var preview := _preview()
	var marks := {}
	for target: Dictionary in preview.targets:
		if target.is_spared:
			# Curto, para caber em uma casa: o grupo costuma estar lado a lado.
			marks[target.id] = "0%"
		elif target.chance >= 0.0:
			marks[target.id] = "%d%%" % roundi(target.chance * 100.0)
	return {
		"title": _spell.name, "text": _describe_targets(preview), "problem": _find_problem(preview),
		"marks": marks,
		"highlight": {
			"area": preview.cells, "reach": _places, "cursor": cursor, "cursor_size": _actor.size
			if _spell.has_effect("teleport") or BattleMagic.is_centered(_spell) else 1,
		},
	}


func _create_command() -> Dictionary:
	return _option.command.merged({"cell": cursor})


func _preview() -> Dictionary:
	return BattleMagic.preview(_battle, _actor, _create_command())


## Uma área em que não há ninguém só serve se ela ficar no lugar.
func _find_problem(preview: Dictionary) -> String:
	if not preview.problem.is_empty() or _spell.area.is_empty() or _spell.has_effect("zone"):
		return preview.problem
	var is_empty: bool = preview.targets.all(
		func(target: Dictionary) -> bool: return target.is_spared
	)
	return "Não atinge ninguém." if is_empty else ""


func _describe_targets(preview: Dictionary) -> String:
	if _spell.area.is_empty():
		return "Escolha onde surgir, a até %s m." % SpellTexts.to_meters(
			_spell.get_effect("teleport").teleport
		)
	var enemies: Array[Combatant] = []
	var friends: Array[Combatant] = []
	var spared: Array[Combatant] = []
	for target: Dictionary in preview.targets:
		var one := _battle.find(target.id)
		if _actor.is_against(one):
			enemies.append(one)
		elif target.is_spared:
			spared.append(one)
		else:
			friends.append(one)
	var text: String = _option.text.get_slice("\n", 0)
	if not enemies.is_empty():
		text = "Na área: %s." % _get_names(enemies)
	if not friends.is_empty() and not _spell.has_effect("grant"):
		text += "\nCuidado: também atinge %s." % _get_names(friends)
	elif not spared.is_empty():
		text += "\nA salvo: %s." % _get_names(spared)
	return text


## Verdadeiro se a área parte de quem conjura, e a casa só diz para que lado.
func _is_directed() -> bool:
	return not _spell.area.is_empty() and _spell.distance == 0


## Começa no inimigo mais perto que a magia alcance.
func _suggest() -> Vector2i:
	for id in BattleMenu.list_enemies(_battle, _actor):
		var cell := _battle.find(id).cell
		if BattleMagic.find_cell_problem(_battle, _actor, _spell, cell).is_empty():
			return cell
	return _actor.cell + Vector2i.DOWN if _is_directed() else _actor.cell


func _list_places() -> Array[Vector2i]:
	var places: Array[Vector2i] = []
	@warning_ignore("integer_division")
	var radius: int = _spell.get_effect("teleport").teleport / BattleGrid.FEET_PER_CELL
	for y in range(-radius, radius + 1):
		for x in range(-radius, radius + 1):
			var cell := _actor.cell + Vector2i(x, y)
			if BattleMagic.find_cell_problem(_battle, _actor, _spell, cell).is_empty():
				places.append(cell)
	return places
