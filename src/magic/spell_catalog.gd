class_name SpellCatalog
## Todas as magias do jogo, lidas de `data/spells` na primeira consulta.
##
## Uma magia nova é só um arquivo, se os efeitos dela já existirem. As do SRD que ainda não cabem no
## motor estão em `PENDING_PATH`, com o motivo, e ninguém as vê.

const DIRECTORY := "res://data/spells"
const PENDING_PATH := "res://data/pending_spells.json"

static var _spells: Dictionary[String, Spell] = {}


## Magia com o identificador, ou `null` se não existir.
static func find(id: String) -> Spell:
	_load()
	return _spells.get(id)


## Todas, por nível e nome.
static func get_all() -> Array[Spell]:
	_load()
	return _spells.values()


## As de uma classe e de um nível.
static func list_for(class_id: String, level: int) -> Array[Spell]:
	return get_all().filter(
		func(spell: Spell) -> bool: return spell.level == level and class_id in spell.classes
	)


## Problemas que a forma de cada magia não mostra.
static func find_problems(elements: Dictionary) -> Array[String]:
	var problems: Array[String] = []
	for id: String in elements:
		for problem in _find_spell_problems(elements[id], elements):
			problems.append("%s: %s" % [id, problem])
	return problems


static func _find_spell_problems(data: Dictionary, known: Dictionary) -> Array[String]:
	var spell := Spell.new(data)
	var problems: Array[String] = []
	for class_id: String in data.classes:
		if CharacterCatalog.find_class(class_id) == null:
			problems.append("não existe a classe '%s'." % class_id)
	if not spell.targets.is_empty() and not spell.area.is_empty():
		problems.append("use 'targets' ou 'area'.")
	if spell.targets.is_empty() and spell.area.is_empty() and spell.world.is_empty():
		problems.append("ninguém poderia conjurá-la.")
	if not spell.attack.is_empty() and not spell.save.is_empty():
		problems.append("use 'attack' ou 'save'.")
	if spell.attack == "ranged" and spell.distance == 0:
		problems.append("um ataque à distância precisa de 'range'.")
	if spell.needs_concentration and spell.duration in [SpellSchema.INSTANT, SpellSchema.ROUND]:
		problems.append("a concentração precisa de uma 'duration'.")
	if spell.components.contains("M") == spell.material.is_empty():
		problems.append("'material' e 'components' não combinam.")
	if not spell.cost.is_empty() and ItemCatalog.find_common(spell.cost.item) == null:
		problems.append("não existe o item '%s'." % spell.cost.item)
	if not spell.look.color.is_valid_html_color():
		problems.append("'%s' não é uma cor." % spell.look.color)
	if not ResourceLoader.exists(spell.get_icon_path()):
		problems.append("falta o ícone.")
	for effect: Dictionary in spell.effects:
		for blocked: String in effect.get("grant", {}).get("blocks", []):
			if not known.has(blocked):
				problems.append("não existe a magia '%s'." % blocked)
		var has_more: bool = (
			not effect.get("higher", "").is_empty() or effect.get("higher_amount", 0) > 0
		)
		if has_more and (spell.is_cantrip() or spell.higher_text.is_empty()):
			problems.append("'higher' precisa de 'higher_text', e não serve a um truque.")
		for dice: String in ["damage", "heal", "sleep", "weapon"]:
			if effect.has(dice) and not _matches(effect[dice], effect.get("higher", "")):
				problems.append("'higher' tem outro tipo de dado.")
	return problems


static func _matches(dice: String, higher: String) -> bool:
	return higher.is_empty() or (
		DiceExpression.parse(dice).sides == DiceExpression.parse(higher).sides
	)


static func _load() -> void:
	if not _spells.is_empty():
		return
	var catalog := JsonCatalog.new()
	var elements := catalog.load_from(DIRECTORY, SpellSchema.SPELL)
	for problem in catalog.problems + find_problems(elements):
		push_error("Catálogo de magias: %s" % problem)
	var ids := elements.keys()
	ids.sort_custom(func(a: String, b: String) -> bool:
		var first: Dictionary = elements[a]
		var second: Dictionary = elements[b]
		if first.level != second.level:
			return first.level < second.level
		return first.name.naturalnocasecmp_to(second.name) < 0
	)
	for id: String in ids:
		_spells[id] = Spell.new(elements[id])
