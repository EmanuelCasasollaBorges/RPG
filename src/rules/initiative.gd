class_name Initiative
extends RefCounted
## Ordem em que cada um age em um combate. Só ordena: quem passa os turnos é o combate.

var _entries: Array[Dictionary] = []


## Teste de iniciativa: um teste de Destreza, sujeito às mesmas condições. Um 1 ou um 20 natural não
## têm nada de especial.
static func create_test(sheet: CharacterSheet) -> D20Test:
	var test := D20Test.for_ability(sheet, Attributes.DEXTERITY)
	test.title = "Iniciativa"
	return test


## Coloca alguém na ordem. `dexterity` é o valor do atributo, para os empates. Cada um entra uma só
## vez: repetir o `id` retorna `false`.
func add(id: String, result: D20Result, dexterity: int) -> bool:
	if _entries.any(func(entry: Dictionary) -> bool: return entry.id == id):
		return false
	_entries.append({
		"id": id, "total": result.total, "dexterity": dexterity, "position": _entries.size()
	})
	return true


## Do primeiro ao último: maior total, depois maior Destreza, depois quem entrou antes.
func get_order() -> Array[String]:
	var sorted := _entries.duplicate()
	sorted.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if a.total != b.total:
			return a.total > b.total
		if a.dexterity != b.dexterity:
			return a.dexterity > b.dexterity
		return a.position < b.position
	)
	var order: Array[String] = []
	order.assign(sorted.map(func(entry: Dictionary) -> String: return entry.id))
	return order
