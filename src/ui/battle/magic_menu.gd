class_name MagicMenu
## Opções de magia e de talentos de quem está na vez, como as de `BattleMenu`.
##
## As magias são escolhidas pelo espaço que gastam: abrir "Nível 2" mostra as desse nível e as menores
## que ficam mais fortes com ele. Uma opção de magia tem também `spell` e, conforme ela:
##
## - `count`: quantos alvos se escolhem, e `can_repeat`, se o mesmo serve mais de uma vez;
## - `aims`: escolher para onde ela vai.

const _NOBODY := "Ninguém ao alcance."


## Opção "Magia", ou vazio para quem não conjura.
static func create_spells(battle: Battle, actor: Combatant) -> Dictionary:
	var options: Array[Dictionary] = []
	if not BattleWeapons.find_for(battle, actor).is_empty():
		options.append(_create_weapon(battle, actor))
	var spells := BattleMagic.list_spells(actor)
	var cantrips := spells.filter(func(spell: Spell) -> bool: return spell.is_cantrip())
	var groups: Array[Dictionary] = []
	if not cantrips.is_empty():
		groups.append(_create_group(battle, actor, cantrips, 0))
	for level in range(1, actor.magic.get_max_level() + 1 if actor.magic != null else 0):
		var castable := list_for_slot(spells, level)
		if not castable.is_empty():
			groups.append(_create_group(battle, actor, castable, level))
	# Quem só tem os truques, como um elfo guerreiro, não precisa de outra lista.
	options.append_array(groups[0].options if groups.size() == 1 else groups)
	if options.is_empty():
		return {}
	return {
		"name": "Magia", "icon": "talents/spellbook", "options": options,
		"problem": _find_common_problem(options), "text": _describe_magic(actor),
		"is_main": actor.magic.has_book(),
	}


## Magias que um espaço desse nível conjura com proveito: as do nível e as menores que crescem.
static func list_for_slot(spells: Array[Spell], level: int) -> Array[Spell]:
	var own := spells.filter(func(spell: Spell) -> bool: return spell.level == level)
	var smaller := spells.filter(func(spell: Spell) -> bool:
		return spell.level > 0 and spell.level < level and spell.grows_with_slot()
	)
	return own + smaller


## Opção "Talentos", ou vazio para quem não tem nenhum que se use na luta.
static func create_talents(battle: Battle, actor: Combatant) -> Dictionary:
	var options: Array[Dictionary] = []
	for talent in BattleTalents.list_active(actor):
		var command := {"do": "talent", "talent": talent.id}
		options.append({
			"name": talent.name, "icon": "talents/%s" % talent.id, "talent": talent,
			"text": describe_talent(actor, talent), "problem": battle.find_problem(command),
			"command": command,
		})
	if actor.has_talent("cunning_action"):
		for action: String in ["dash", "disengage", "hide"]:
			var command := {"do": action, "bonus": true}
			options.append({
				"name": "%s (bônus)" % BattleActions.ACTIONS[action], "icon": action,
				"text": "Ação Ardilosa: gasta só a ação bônus.\n%s" % BattleTexts.ACTION_TEXTS[action],
				"problem": battle.find_problem(command), "command": command,
			})
	if options.is_empty():
		return {}
	return {
		"name": "Talentos", "icon": "bonus", "options": options, "text": "O que só a sua classe faz.",
		"problem": _find_common_problem(options),
	}


## Usos que restam, custo e descrição, em poucas linhas.
static func describe_talent(actor: Combatant, talent: Talent) -> String:
	var notes := PackedStringArray([Talent.TIME_NAMES[talent.time]])
	if actor.talents.get_max(talent) > 0:
		var left := actor.talents.get_left(talent)
		notes.append("Resta 1 uso" if left == 1 else "Restam %d usos" % left)
	return "%s\n%s" % [talent.description, " · ".join(notes)]


## Números, alcance e custo de uma magia, em duas linhas.
static func describe_spell(actor: Combatant, spell: Spell, slot: int) -> String:
	var numbers := PackedStringArray()
	for part: String in [
		BattleMagic.describe(actor, spell, slot), SpellTexts.describe_short_test(spell, actor.magic)
	]:
		if not part.is_empty():
			numbers.append(part)
	var notes := PackedStringArray([SpellTexts.describe_range(spell)])
	if spell.time == SpellSchema.BONUS:
		notes.append("Ação bônus")
	if spell.needs_concentration:
		var current: String = actor.magic.concentration.get("spell", "")
		notes.append(
			"Concentração" if current.is_empty()
			else "Encerra %s" % SpellCatalog.find(current).name
		)
	if numbers.is_empty():
		numbers.append(spell.description.get_slice(". ", 0).trim_suffix(".") + ".")
	return "%s\n%s" % [" · ".join(numbers), " · ".join(notes)]


static func _create_group(
	battle: Battle, actor: Combatant, spells: Array, slot: int
) -> Dictionary:
	var options: Array[Dictionary] = []
	for spell: Spell in spells:
		options.append(_create_spell(battle, actor, spell, slot))
	if slot == 0:
		return {
			"name": "Truques", "icon": "spells/light", "options": options,
			"text": "Magias simples, que não gastam espaço.", "problem": _find_common_problem(options),
		}
	var left := actor.magic.get_slots_left(slot)
	var total := actor.magic.get_max_slots(slot)
	return {
		"name": "Espaço de nível %d" % slot, "icon": "", "letter": str(slot), "options": options,
		"text": "%s de %d." % ["Resta 1" if left == 1 else "Restam %d" % left, total],
		"problem": _find_common_problem(options),
	}


static func _create_spell(
	battle: Battle, actor: Combatant, spell: Spell, slot: int
) -> Dictionary:
	var command := {"do": "cast", "spell": spell.id, "slot": slot}
	var option := {
		"name": spell.name, "icon": "spells/%s" % spell.id, "spell": spell, "command": command,
		"text": describe_spell(actor, spell, slot),
		"problem": BattleMagic.find_cast_problem(actor, spell, slot),
	}
	if BattleMagic.needs_cell(spell):
		option.aims = true
		return option
	var targets := _list_targets(battle, actor, spell)
	if spell.targets.who == SpellSchema.SELF:
		command.targets = [actor.id]
		if option.problem.is_empty():
			option.problem = BattleMagic.find_target_problem(battle, actor, spell, actor)
		return option
	option.targets = targets
	option.count = spell.get_target_count(slot)
	option.can_repeat = spell.targets.repeat
	if option.problem.is_empty() and targets.is_empty():
		option.problem = _explain(battle, actor, spell)
	return option


## Os inimigos mais perto primeiro. Entre os companheiros, os mais feridos.
static func _list_targets(battle: Battle, actor: Combatant, spell: Spell) -> Array[String]:
	var targets := BattleMagic.list_targets(battle, actor, spell)
	targets.sort_custom(func(a: Combatant, b: Combatant) -> bool:
		if actor.is_against(a) != actor.is_against(b):
			return actor.is_against(a)
		if actor.is_against(a):
			return battle.get_distance(actor, a) < battle.get_distance(actor, b)
		return a.vitality.hit_points - a.vitality.max_hit_points < (
			b.vitality.hit_points - b.vitality.max_hit_points
		)
	)
	var ids: Array[String] = []
	for target in targets:
		ids.append(target.id)
	return ids


## Por que a magia não serve em ninguém. Se o motivo for um só, é ele.
static func _explain(battle: Battle, actor: Combatant, spell: Spell) -> String:
	var reasons: Dictionary[String, bool] = {}
	for target in battle.get_present():
		if actor.is_against(target) == (spell.targets.who == SpellSchema.ENEMY):
			reasons[BattleMagic.find_target_problem(battle, actor, spell, target)] = true
	return reasons.keys()[0] if reasons.size() == 1 else _NOBODY


static func _create_weapon(battle: Battle, actor: Combatant) -> Dictionary:
	var weapon := BattleWeapons.find_for(battle, actor)
	var targets: Array[String] = []
	for target in BattleWeapons.list_targets(battle, actor):
		targets.append(target.id)
	var problem := _NOBODY if targets.is_empty() else ""
	if not actor.has_bonus_action:
		problem = "Já usou a ação bônus deste turno."
	var spell := SpellCatalog.find(weapon.spell)
	return {
		"name": "Atacar com a %s" % weapon.name, "icon": "spells/%s" % weapon.spell,
		"text": "%s\nAção bônus" % BattleMagic.describe(actor, spell, weapon.slot),
		"problem": problem, "targets": targets, "command": {"do": "weapon"},
	}


static func _describe_magic(actor: Combatant) -> String:
	var parts := PackedStringArray()
	for level in range(1, actor.magic.get_max_level() + 1):
		parts.append("nível %d: %d de %d" % [
			level, actor.magic.get_slots_left(level), actor.magic.get_max_slots(level)
		])
	if parts.is_empty():
		return "Um truque, que não gasta nada."
	return "Espaços: %s." % ", ".join(parts)


## Motivo que impede todas, ou vazio se alguma for possível.
static func _find_common_problem(options: Array[Dictionary]) -> String:
	for option in options:
		if option.problem.is_empty():
			return ""
	return options[0].problem
