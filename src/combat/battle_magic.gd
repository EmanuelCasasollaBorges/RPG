class_name BattleMagic
## Conjuração em uma luta: quem pode conjurar o quê, em quem, e o que cada um pode esperar.
##
## O comando `cast` tem `spell`, `slot` (0 para um truque) e, conforme a magia, `targets`, uma lista de
## identificadores, ou `cell`, a casa para onde ela é apontada. Quem aplica os efeitos é
## `BattleSpells`.

## Rodadas depois da morte em que ainda dá para trazer alguém de volta.
const _REVIVE_ROUNDS := 10


## Magias que servem na luta e cabem nas mãos de quem conjura, com ou sem espaço.
static func list_spells(actor: Combatant) -> Array[Spell]:
	if actor.magic == null:
		return []
	return actor.magic.list_ready().filter(func(spell: Spell) -> bool:
		return spell.is_for_battle() and spell.time != SpellSchema.REACTION
	)


static func find_problem(battle: Battle, actor: Combatant, command: Dictionary) -> String:
	var spell := SpellCatalog.find(command.get("spell", ""))
	var problem := find_cast_problem(actor, spell, command.get("slot", 0))
	if not problem.is_empty():
		return problem
	if needs_cell(spell):
		return find_cell_problem(battle, actor, spell, command.get("cell", actor.cell))
	return _find_targets_problem(battle, actor, spell, command.slot, command.get("targets", []))


## O que impede a magia antes mesmo de escolher o alvo: preparo, espaço, turno e material.
static func find_cast_problem(actor: Combatant, spell: Spell, slot: int) -> String:
	if actor.magic == null:
		return "Não sabe conjurar."
	if spell == null or not spell.is_for_battle():
		return "Essa magia não serve na luta."
	var problem := actor.magic.find_problem(spell, slot)
	if not problem.is_empty():
		return problem
	if not spell.cost.is_empty():
		if actor.pack == null or actor.pack.count(spell.cost.item) < spell.cost.count:
			return "Falta %s." % ItemCatalog.find(spell.cost.item).name.to_lower()
	return find_turn_problem(actor, spell)


## Quem conjura com a ação bônus só pode conjurar mais um truque de uma ação no mesmo turno (SRD,
## p. 101).
static func find_turn_problem(actor: Combatant, spell: Spell) -> String:
	var is_free_cantrip := spell.is_cantrip() and spell.time == SpellSchema.ACTION
	if actor.has_cast_bonus and not is_free_cantrip:
		return "Depois de uma magia com a ação bônus, só um truque."
	match spell.time:
		SpellSchema.REACTION:
			return "Só como reação."
		SpellSchema.BONUS:
			if not actor.has_bonus_action:
				return "Já usou a ação bônus deste turno."
			if actor.has_cast_spell:
				return "Já conjurou outra magia neste turno."
	if spell.time == SpellSchema.ACTION and not actor.has_action:
		return "Já usou a ação deste turno."
	return ""


## Magia que alguém pode conjurar em si para barrar um ataque, ou `null`.
static func find_shield(battle: Battle, target: Combatant) -> Spell:
	if target.magic == null or not target.can_react():
		return null
	# A regra da ação bônus vale também para as reações do próprio turno.
	if target.has_cast_bonus and battle.get_current() == target:
		return null
	for spell in target.magic.list_ready():
		if spell.time == SpellSchema.REACTION and spell.has_effect("grant"):
			var slots := target.magic.list_slots_for(spell)
			if not slots.is_empty() and target.magic.find_problem(spell, slots[0]).is_empty():
				return spell
	return null


## A magia é apontada para uma casa, e não para alguém.
static func needs_cell(spell: Spell) -> bool:
	return not spell.area.is_empty() or spell.has_effect("teleport")


## Verdadeiro se a casa não muda nada, como em uma área em volta de quem conjura.
static func is_centered(spell: Spell) -> bool:
	return spell.area.get("shape", "") == SpellSchema.SPHERE and spell.distance == 0


static func find_cell_problem(
	battle: Battle, actor: Combatant, spell: Spell, cell: Vector2i
) -> String:
	if not spell.area.is_empty():
		return BattleArea.find_problem(battle, actor, spell, cell)
	if cell == actor.cell:
		return "Escolha outro lugar."
	if BattleGrid.get_distance(actor.cell, cell, actor.size) > spell.get_effect("teleport").teleport:
		return "Longe demais."
	if not battle.grid.has_room(cell, actor.size):
		return "Há um obstáculo ali."
	var occupied := battle.list_occupied(actor)
	if BattleGrid.list_cells(cell, actor.size).any(
		func(part: Vector2i) -> bool: return occupied.has(part)
	):
		return "Já há alguém nessa casa."
	var cover := battle.grid.get_cover(actor.cell, cell, actor.size, actor.size)
	if not actor.conditions.can_see() or cover == BattleGrid.Cover.TOTAL:
		return "Não dá para ver esse lugar."
	return ""


## Quem a magia pode atingir agora, se ela for apontada para alguém.
static func list_targets(battle: Battle, actor: Combatant, spell: Spell) -> Array[Combatant]:
	if spell.targets.is_empty():
		return []
	return battle.get_all().filter(func(target: Combatant) -> bool:
		return find_target_problem(battle, actor, spell, target).is_empty()
	)


## Explica por que a magia não serve para alguém, ou retorna vazio. `cell` é de onde seria
## conjurada.
static func find_target_problem(
	battle: Battle, actor: Combatant, spell: Spell, target: Combatant, cell := actor.cell
) -> String:
	if target == null or target.has_left:
		return "O alvo não está mais na luta."
	var problem := _find_state_problem(battle, spell, target)
	if not problem.is_empty():
		return problem
	match spell.targets.who:
		SpellSchema.SELF:
			return "" if target == actor else "Só em si."
		SpellSchema.ENEMY:
			if not actor.is_against(target):
				return "Só em um inimigo."
		SpellSchema.ALLY:
			if actor.is_against(target):
				return "Só em um companheiro."
	if target.get_kind() in spell.targets.not_kinds:
		return "Não faz efeito nessa criatura."
	if not spell.targets.kinds.is_empty() and target.get_kind() not in spell.targets.kinds:
		return "Não faz efeito nesse tipo de criatura."
	if spell.targets.unarmored and (target.sheet == null or not target.sheet.is_unarmored()):
		return "Já veste uma armadura."
	problem = _find_place_problem(battle, actor, cell, spell, target)
	return problem if not problem.is_empty() else _find_use_problem(battle, spell, target)


static func _find_state_problem(battle: Battle, spell: Spell, target: Combatant) -> String:
	match spell.targets.state:
		"dead":
			if not target.vitality.is_dead:
				return "Só em quem morreu."
			var is_late := battle.round_number - target.death_round >= _REVIVE_ROUNDS
			return "Já passou tempo demais." if is_late else ""
		"dying":
			return "" if target.vitality.is_dying else "Só em quem está morrendo."
	return "O alvo não está mais na luta." if target.vitality.is_dead else ""


static func _find_place_problem(
	battle: Battle, actor: Combatant, cell: Vector2i, spell: Spell, target: Combatant
) -> String:
	if target == actor:
		return ""
	if not spell.attack.is_empty():
		return BattleAttacks.find_problem_at(
			battle, actor, cell, Strike.from_spell(actor, spell, spell.level), target
		)
	if actor.is_against(target):
		if target.is_hidden:
			return "Ninguém sabe onde o alvo está."
		if not actor.conditions.can_see() or target.conditions.has(Conditions.INVISIBLE):
			return "Não dá para ver o alvo."
		if target.id in actor.conditions.get_sources(Conditions.CHARMED):
			return "Está sob o encanto do alvo."
	var distance := BattleGrid.get_distance(cell, target.cell, actor.size, target.size)
	if distance > maxi(spell.distance, Spell.TOUCH):
		return "Fora do alcance."
	var cover := battle.grid.get_cover(cell, target.cell, actor.size, target.size)
	return "Há um obstáculo no caminho." if cover == BattleGrid.Cover.TOTAL else ""


## Recusa o que seria um desperdício certo.
static func _find_use_problem(battle: Battle, spell: Spell, target: Combatant) -> String:
	var vitality := target.vitality
	for effect: Dictionary in spell.effects:
		if effect.has("heal") and vitality.hit_points >= vitality.max_hit_points:
			return "Já está com a vida cheia."
		if effect.has("cure") and not effect.cure.any(vitality.conditions.has):
			return "Não há o que curar."
		if effect.has("dispel") and BattleSpells.list_on(battle, target).is_empty():
			return "Não há magia nele."
		if effect.has("condition") and effect.condition in vitality.conditions.immunities:
			return "É imune a isso."
	return ""


static func _find_targets_problem(
	battle: Battle, actor: Combatant, spell: Spell, slot: int, target_ids: Array
) -> String:
	if target_ids.is_empty():
		return "Escolha um alvo."
	if target_ids.size() > spell.get_target_count(slot):
		return "Alvos demais para essa magia."
	for index in target_ids.size():
		var target := battle.find(target_ids[index])
		var problem := find_target_problem(battle, actor, spell, target)
		if not problem.is_empty():
			return problem
		if not spell.targets.repeat and target_ids.find(target_ids[index]) != index:
			return "Cada alvo só uma vez."
		for other_id: String in target_ids.slice(0, index):
			if not are_together(battle, spell, battle.find(other_id), target):
				return "Os alvos precisam estar mais perto um do outro."
	return ""


static func are_together(
	battle: Battle, spell: Spell, one: Combatant, other: Combatant
) -> bool:
	return spell.targets.spread == 0 or battle.get_distance(one, other) <= spell.targets.spread


## Aliados que Esculpir Magias tira do caminho de uma evocação, e o próprio mago, até o limite.
static func list_spared(
	battle: Battle, actor: Combatant, spell: Spell, slot: int, inside: Array[Combatant]
) -> Array[Combatant]:
	if not actor.has_talent("sculpt_spells") or spell.school != "evocation":
		return []
	var friends := inside.filter(func(one: Combatant) -> bool:
		return not actor.is_against(one) and (one == actor or battle.can_see(actor, one))
	)
	friends.sort_custom(func(a: Combatant, b: Combatant) -> bool:
		return a.vitality.hit_points < b.vitality.hit_points
	)
	return friends.slice(0, 1 + slot)


## O que esperar de uma magia, sem rolar nada: `problem`, `cells` e, para cada alvo, `id`, `is_spared`
## e `chance` de sofrer o efeito, ou -1 se não houver dado.
static func preview(battle: Battle, actor: Combatant, command: Dictionary) -> Dictionary:
	var spell := SpellCatalog.find(command.spell)
	var slot: int = command.get("slot", 0)
	var cells: Dictionary[Vector2i, bool] = {}
	var targets: Array[Combatant] = []
	var spared: Array[Combatant] = []
	if not spell.area.is_empty():
		cells = BattleArea.list_cells(battle, actor, spell, command.get("cell", actor.cell))
		targets = BattleArea.list_inside(battle, cells).filter(func(one: Combatant) -> bool:
			return not one.is_hidden and BattleSpells.can_touch(battle, actor, spell, one)
		)
		spared = list_spared(battle, actor, spell, slot, targets)
	else:
		for target_id: String in command.get("targets", []):
			var target := battle.find(target_id)
			if target not in targets:
				targets.append(target)
	return {
		"problem": find_problem(battle, actor, command),
		"cells": cells.keys(),
		"targets": targets.map(func(target: Combatant) -> Dictionary:
			return {
				"id": target.id, "is_spared": target in spared,
				"chance": 0.0 if target in spared else get_chance(battle, actor, spell, slot, target),
			}
	),
	}


## Chance de o alvo sofrer o efeito principal, de 0 a 1, ou -1 se não depender de dados.
static func get_chance(
	battle: Battle, actor: Combatant, spell: Spell, slot: int, target: Combatant,
	cell := actor.cell
) -> float:
	if not spell.attack.is_empty():
		var strike := Strike.from_spell(actor, spell, slot)
		return BattleAttacks.prepare(battle, actor, cell, strike, target).test.get_chance(
			BattleAttacks.get_armor_class(battle, actor, cell, target)
		)
	if spell.save.is_empty():
		return -1.0
	if target.conditions.fails_save(spell.save.attribute):
		return 1.0
	var test := target.create_save(spell.save.attribute)
	return 1.0 - test.get_chance(actor.magic.get_difficulty(spell))


## Força da magia em texto, como "3d6 fogo" ou "Cura 1d8+3".
static func describe(actor: Combatant, spell: Spell, slot: int) -> String:
	return SpellTexts.describe_power(spell, slot, actor.magic)
