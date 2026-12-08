class_name LevelPlan
extends RefCounted
## O que um herói ganha ao chegar a um nível, e as escolhas que ele precisa fazer.
##
## Começa com as sugestões já escolhidas. Nada muda no herói até `Hero.grow`.

## Nomes das escolhas que não vêm de um talento.
const _TITLES: Dictionary[String, String] = {
	TalentSchema.CANTRIPS: "Truques", TalentSchema.BOOK: "Magias para o livro",
	TalentSchema.RACE_CANTRIP: "Truque élfico",
}

var level: int
var talents: Array[Talent] = []
## Cada escolha, com `id`, `kind`, `title`, `count`, `options` e `picks`. Uma opção tem `id`, `name` e
## `description`; a de uma magia, só o `id` dela.
var choices: Array[Dictionary] = []

var _hero: Hero


func _init(hero: Hero, new_level: int) -> void:
	_hero = hero
	level = new_level
	var class_id := hero.sheet.character_class.id
	talents = TalentCatalog.list_at(class_id, level)
	for talent in talents:
		if not talent.choice.is_empty():
			_add_talent_choice(talent)
	_add_spell_choices(class_id)


## Pontos de vida que o nível traz, sem contar um aumento de Constituição.
func get_hit_points() -> int:
	var sheet := _hero.sheet.create_copy()
	var before := 0 if level == 1 else sheet.get_max_hit_points()
	sheet.level = level
	return sheet.get_max_hit_points() - before


func find_choice(choice_id: String) -> Dictionary:
	for choice in choices:
		if choice.id == choice_id:
			return choice
	return {}


func count_picks(choice: Dictionary, option_id: String) -> int:
	return choice.picks.count(option_id)


## Explica por que a opção não pode ser escolhida agora, ou retorna vazio.
func find_pick_problem(choice: Dictionary, option_id: String) -> String:
	if not choice.options.any(func(option: Dictionary) -> bool: return option.id == option_id):
		return "Não é uma das opções."
	if choice.picks.size() >= choice.count:
		return "Já escolheu tudo. Tire uma antes."
	if choice.kind == TalentSchema.ATTRIBUTE:
		var value := _hero.sheet.get_natural_attribute(option_id)
		if value + count_picks(choice, option_id) >= Growth.MAX_ATTRIBUTE:
			return "Já está no máximo."
	elif option_id in choice.picks:
		return "Já escolheu."
	return ""


func pick(choice: Dictionary, option_id: String) -> String:
	var problem := find_pick_problem(choice, option_id)
	if problem.is_empty():
		choice.picks.append(option_id)
	return problem


func unpick(choice: Dictionary, option_id: String) -> bool:
	if option_id not in choice.picks:
		return false
	choice.picks.erase(option_id)
	return true


## Explica o que falta escolher, ou retorna vazio se estiver tudo pronto.
func find_problem() -> String:
	for choice in choices:
		var left: int = choice.count - choice.picks.size()
		if left > 0:
			return "%s: falta%s %d." % [choice.title, "m" if left > 1 else "", left]
	return ""


func _add_talent_choice(talent: Talent) -> void:
	var options: Array[Dictionary] = []
	match talent.choice.kind:
		TalentSchema.EXPERTISE:
			options = _list_expertise()
		TalentSchema.ATTRIBUTE:
			options = _list_attributes()
		_:
			options.assign(talent.choice.options)
	var suggested: Array = talent.choice.suggested
	if talent.choice.kind == TalentSchema.ATTRIBUTE:
		suggested = _suggest_attributes()
	_add_choice(
		talent.id, talent.choice.kind, talent.name, talent.choice.count, options, suggested
	)


func _add_spell_choices(class_id: String) -> void:
	var casting := TalentCatalog.get_casting(class_id)
	var magic := _hero.magic
	var cantrips: Array = []
	if not casting.is_empty():
		var count := TalentCatalog.get_cantrip_count(class_id, level) - magic.cantrips.size()
		cantrips = casting.suggested_cantrips
		_add_spells(
			TalentSchema.CANTRIPS, count, SpellCatalog.list_for(class_id, 0), magic.cantrips, cantrips
		)
		_add_spells(
			TalentSchema.BOOK, TalentCatalog.get_book_gain(class_id, level),
			_list_book_spells(class_id), magic.book, casting.suggested_spells
		)
	var race := _hero.sheet.race
	if level == 1 and not race.cantrip_class.is_empty() and magic.race_cantrip.is_empty():
		var known: Array = find_choice(TalentSchema.CANTRIPS).get("picks", [])
		if cantrips.is_empty() or race.cantrip_class != class_id:
			cantrips = TalentCatalog.get_casting(race.cantrip_class).suggested_cantrips
		_add_spells(
			TalentSchema.RACE_CANTRIP, 1, SpellCatalog.list_for(race.cantrip_class, 0), known, cantrips
		)


func _list_book_spells(class_id: String) -> Array[Spell]:
	var spells: Array[Spell] = []
	for spell_level in TalentCatalog.get_slots(class_id, level).size():
		spells.append_array(SpellCatalog.list_for(class_id, spell_level + 1))
	return spells


func _add_spells(
	kind: String, count: int, spells: Array[Spell], known: Array, suggested: Array
) -> void:
	var options: Array[Dictionary] = []
	for spell in spells:
		if spell.id not in known:
			options.append({"id": spell.id, "name": spell.name, "description": spell.description})
	_add_choice(kind, kind, _TITLES[kind], count, options, suggested)


func _add_choice(
	id: String, kind: String, title: String, count: int, options: Array[Dictionary],
	suggested: Array
) -> void:
	count = mini(count, 2 if kind == TalentSchema.ATTRIBUTE else options.size())
	if count <= 0:
		return
	var choice := {
		"id": id, "kind": kind, "title": title, "count": count, "options": options, "picks": []
	}
	choices.append(choice)
	for option_id: String in suggested + options.map(
		func(option: Dictionary) -> String: return option.id
	):
		if choice.picks.size() < count:
			pick(choice, option_id)


func _list_expertise() -> Array[Dictionary]:
	var sheet := _hero.sheet
	var options: Array[Dictionary] = []
	for skill in sheet.get_skills():
		options.append({
			"id": skill, "name": Skills.NAMES[skill],
			"description": "%s, com a proficiência em dobro." % (
				Attributes.NAMES[Skills.get_attribute(skill)]
			),
		})
	for tool in sheet.character_class.tool_proficiencies:
		options.append({
			"id": tool, "name": D20Test.TOOL_NAMES[tool],
			"description": "Para abrir fechaduras, com a proficiência em dobro.",
		})
	return options.filter(
		func(option: Dictionary) -> bool: return option.id not in sheet.growth.expertise
	)


func _list_attributes() -> Array[Dictionary]:
	var options: Array[Dictionary] = []
	for attribute in Attributes.ALL:
		options.append({
			"id": attribute, "name": Attributes.NAMES[attribute],
			"description": "Vale %d agora." % _hero.sheet.get_natural_attribute(attribute),
		})
	return options


## Primeiro, o atributo principal da classe. Um ponto em um valor ímpar já rende; o outro vai para
## outro ímpar, se houver.
func _suggest_attributes() -> Array[String]:
	var order := _hero.sheet.character_class.key_attributes + [Attributes.CONSTITUTION]
	var open := order.filter(func(attribute: String) -> bool:
		return _hero.sheet.get_natural_attribute(attribute) < Growth.MAX_ATTRIBUTE
	)
	var odd := open.filter(func(attribute: String) -> bool:
		return _hero.sheet.get_natural_attribute(attribute) % 2 == 1
	)
	var picks: Array[String] = []
	if odd.size() >= 2 and not open.is_empty() and odd[0] == open[0]:
		picks.assign([odd[0], odd[1]])
	else:
		for attribute: String in open:
			picks.append_array([attribute, attribute])
	return picks
