class_name CreatureCatalog
## Todas as criaturas do jogo, lidas de `data/creatures` na primeira consulta.

const DIRECTORY := "res://data/creatures"

static var _creatures: Dictionary[String, Creature] = {}


## Criatura com o identificador, ou `null` se não existir.
static func find(id: String) -> Creature:
	_load()
	return _creatures.get(id)


static func get_ids() -> Array[String]:
	_load()
	return _creatures.keys()


static func _load() -> void:
	if not _creatures.is_empty():
		return
	var catalog := JsonCatalog.new()
	var elements := catalog.load_from(DIRECTORY, CreatureSchema.CREATURE)
	for problem in catalog.problems + find_problems(elements):
		push_error("Catálogo de criaturas: %s" % problem)
	for id: String in elements:
		_creatures[id] = Creature.new(elements[id])


## Problemas que a forma de cada arquivo não mostra.
static func find_problems(elements: Dictionary) -> Array[String]:
	var problems: Array[String] = []
	for id: String in elements:
		var data: Dictionary = elements[id]
		if data.attributes.size() != Attributes.ALL.size():
			problems.append("%s: faltam atributos." % id)
		var attack_ids: Array = data.attacks.map(
			func(attack: Dictionary) -> String: return attack.id
		)
		for attack_id: String in data.multiattack:
			if attack_id not in attack_ids:
				problems.append("%s: 'multiattack' cita '%s', que não existe." % [id, attack_id])
		if not ResourceLoader.exists(Creature.new(data).get_sheet_path()):
			problems.append("%s: não existe a folha '%s'." % [id, data.art.sheet])
	return problems
