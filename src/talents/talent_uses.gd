class_name TalentUses
extends RefCounted
## Quantas vezes um herói já usou cada talento desde o último descanso.

var _sheet: CharacterSheet
var _spent: Dictionary[String, int] = {}


func _init(sheet: CharacterSheet) -> void:
	_sheet = sheet


## Talentos que o herói já tem, na ordem em que vieram.
func list_known() -> Array[Talent]:
	return TalentCatalog.list_until(_sheet.character_class.id, _sheet.level).filter(
		func(talent: Talent) -> bool: return _sheet.growth.has(talent.id)
	)


func find(talent_id: String) -> Talent:
	if not _sheet.growth.has(talent_id):
		return null
	return TalentCatalog.find(_sheet.character_class.id, talent_id)


func get_max(talent: Talent) -> int:
	var owner := find(talent.uses_from)
	return 0 if owner == null else owner.get_uses(_sheet.level)


func get_left(talent: Talent) -> int:
	return maxi(get_max(talent) - _spent.get(talent.uses_from, 0), 0)


## Explica por que o talento não pode ser usado, ou retorna vazio. Um sem usos contados sempre pode.
func find_problem(talent_id: String) -> String:
	var talent := find(talent_id)
	if talent == null:
		return "Não tem esse talento."
	if get_max(talent) > 0 and get_left(talent) == 0:
		return "Já usou. Volta com um descanso%s." % (
			" longo" if find(talent.uses_from).recovery == "long" else ""
		)
	return ""


func spend(talent_id: String) -> void:
	var talent := find(talent_id)
	if get_max(talent) > 0:
		_spent[talent.uses_from] = _spent.get(talent.uses_from, 0) + 1


## Devolve os usos que um descanso devolve. O longo devolve todos.
func recover(is_long: bool) -> void:
	for talent_id: String in _spent.keys():
		if is_long or find(talent_id).recovery == "short":
			_spent.erase(talent_id)


## Verdadeiro se o descanso devolveria algo.
func needs_rest(is_long: bool) -> bool:
	return not list_spent(is_long).is_empty()


## Talentos gastos que o descanso devolveria.
func list_spent(is_long: bool) -> Array[Talent]:
	var talents: Array[Talent] = []
	for talent_id in _spent:
		if is_long or find(talent_id).recovery == "short":
			talents.append(find(talent_id))
	return talents


func to_dict() -> Dictionary:
	return _spent.duplicate()


func load_dict(data: Dictionary) -> void:
	_spent.assign(data)
