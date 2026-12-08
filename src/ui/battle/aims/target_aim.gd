class_name TargetAim
extends BattleAim
## Escolha de quem recebe o comando. Algumas magias escolhem vários, e outras, o mesmo mais de uma
## vez.

var _index := 0
var _picks: Array[String] = []
## Quantos se podem escolher.
var _count: int
var _can_repeat: bool
## O comando leva uma lista, e não um só.
var _is_list: bool


func _init(battle: Battle, option: Dictionary) -> void:
	super(battle, option)
	_count = option.get("count", 1)
	_can_repeat = option.get("can_repeat", false)
	_is_list = option.has("count")
	for index: int in option.targets.size():
		if _find_problem(index).is_empty():
			_index = index
			break
	_move_cursor()


## Identificador de quem está apontado.
func get_target() -> String:
	return _option.targets[_index]


func get_picks() -> Array[String]:
	return _picks.duplicate()


func step(direction: Vector2i) -> void:
	_index = posmod(_index + direction.x + direction.y, _option.targets.size())
	_move_cursor()


func point_at(cell: Vector2i) -> bool:
	for index: int in _option.targets.size():
		var target := _battle.find(_option.targets[index])
		if cell in BattleGrid.list_cells(target.cell, target.size):
			_index = index
			_move_cursor()
			return true
	return false


## Cada confirmação escolhe um. Confirmar quem já foi escolhido encerra com menos do que o máximo.
func confirm() -> Dictionary:
	var target := get_target()
	if not _can_repeat and target in _picks:
		return _create_command(_picks)
	if not _find_problem(_index).is_empty():
		return {}
	var picks: Array[String] = _picks + ([target] as Array[String])
	if picks.size() >= _count or _is_everyone(picks):
		return _create_command(picks)
	_picks = picks
	if not _can_repeat:
		_point_at_next()
	return {}


func undo() -> bool:
	return _picks.pop_back() != null


func describe() -> Dictionary:
	var target := _battle.find(get_target())
	var problem := _find_problem(_index)
	var marks := {}
	for id in _picks:
		marks[id] = "×%d" % _picks.count(id) if _can_repeat else "Escolhido"
	var text: String = _option.text
	var is_picked := not _can_repeat and target.id in _picks
	if is_picked:
		problem = ""
	elif problem.is_empty():
		var chance := -1.0
		if _option.has("strike"):
			var preview := BattleAttacks.preview(_battle, _actor, _option.strike, target)
			text = BattleTexts.describe_preview(_option.strike, preview)
			chance = preview.chance
		elif _option.has("spell"):
			var command := _create_command([target.id])
			chance = BattleMagic.preview(_battle, _actor, command).targets[0].chance
		if chance >= 0.0:
			var sum := "%d%%" % roundi(chance * 100.0)
			marks[target.id] = "%s  %s" % [marks[target.id], sum] if marks.has(target.id) else sum
	if _count > 1:
		text = "Alvo %d de %d." % [_picks.size() + 1, _count]
		if is_picked:
			text = "Confirme de novo para conjurar só em quem escolheu."
		text += "\n%s" % _option.text.get_slice("\n", 0)
	return {
		"title": target.name, "text": text, "problem": problem, "marks": marks,
		"highlight": {
			"targets": list_cells(_battle, _option), "cursor": target.cell, "cursor_size": target.size,
		},
	}


## Casas de quem pode ser escolhido agora.
static func list_cells(battle: Battle, option: Dictionary) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for id: String in option.targets:
		var field := {"targets": [id]} if option.has("count") else {"target": id}
		if battle.find_problem(option.command.merged(field)).is_empty():
			var target := battle.find(id)
			cells.append_array(BattleGrid.list_cells(target.cell, target.size))
	return cells


func _find_problem(index: int) -> String:
	var picks: Array[String] = _picks + ([_option.targets[index]] as Array[String])
	return _battle.find_problem(_create_command(picks))


func _create_command(picks: Array[String]) -> Dictionary:
	if _is_list:
		return _option.command.merged({"targets": picks})
	return _option.command.merged({"target": picks[-1]})


## Verdadeiro se não sobrou ninguém para escolher.
func _is_everyone(picks: Array[String]) -> bool:
	if _can_repeat:
		return false
	return _option.targets.all(func(id: String) -> bool:
		return id in picks or not _battle.find_problem(
			_create_command(picks + ([id] as Array[String]))
		).is_empty()
	)


func _point_at_next() -> void:
	for offset: int in _option.targets.size():
		var index := posmod(_index + offset, _option.targets.size())
		if _option.targets[index] not in _picks and _find_problem(index).is_empty():
			_index = index
			break
	_move_cursor()


func _move_cursor() -> void:
	cursor = _battle.find(get_target()).cell
