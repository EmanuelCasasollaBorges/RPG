class_name BattleSpells
## O que uma magia faz na luta, efeito por efeito. Nenhuma magia tem código próprio.
##
## O que dura entra em `Battle.effects`, com os dados da magia: `spell`, `slot` e `is_concentration`.


## Conjura, já conferida por `BattleMagic`.
static func run(battle: Battle, actor: Combatant, command: Dictionary) -> void:
	var spell := SpellCatalog.find(command.spell)
	var slot: int = command.get("slot", 0)
	_spend_turn(actor, spell)
	BattleActions.reveal(battle, actor)
	BattleEffects.break_fragile(battle, actor)
	pay(battle, actor, spell, slot)
	var aim: Vector2i = command.get("cell", actor.cell)
	if not spell.area.is_empty():
		var cells := BattleArea.list_cells(battle, actor, spell, aim)
		_tell_cast(battle, actor, spell, slot, [], aim, cells.keys())
		# A cobertura se mede do ponto em que a área nasce.
		var origin := aim if spell.distance > 0 else actor.cell
		await _cast_on_area(battle, actor, spell, slot, cells, origin)
	elif spell.has_effect("teleport"):
		_tell_cast(battle, actor, spell, slot, [actor.id], aim)
		_teleport(battle, actor, aim)
	else:
		var targets: Array[Combatant] = []
		targets.assign(command.targets.map(battle.find))
		_tell_cast(battle, actor, spell, slot, command.targets, targets[0].cell)
		await _cast_on_targets(battle, actor, spell, slot, targets)
	sweep(battle)


## Conjura em si, no meio do turno de alguém, com o menor espaço que servir.
static func cast_reaction(battle: Battle, actor: Combatant, spell: Spell) -> void:
	var slot := actor.magic.list_slots_for(spell)[0]
	actor.has_reaction = false
	if battle.get_current() == actor:
		actor.has_cast_spell = true
	pay(battle, actor, spell, slot)
	_tell_cast(battle, actor, spell, slot, [actor.id], actor.cell)
	grant(battle, actor, spell, slot, actor, spell.get_effect("grant"))


## Gasta o espaço e o material, e passa a concentração para a magia nova.
static func pay(battle: Battle, actor: Combatant, spell: Spell, slot: int) -> void:
	if not spell.is_cantrip():
		actor.magic.spend_slot(slot)
	if not spell.cost.is_empty():
		actor.pack.remove(spell.cost.item, spell.cost.count)
	if spell.needs_concentration:
		drop_concentration(battle, actor)
		actor.magic.concentration = {"spell": spell.id, "level": maxi(slot, spell.level)}


## Dá a alguém o bônus de uma magia.
static func grant(
	battle: Battle, actor: Combatant, spell: Spell, slot: int, target: Combatant,
	effect: Dictionary
) -> void:
	end_on(battle, target, spell.id)
	var fields: Dictionary = effect.grant.duplicate()
	fields.hit_points += effect.higher_amount * (slot - spell.level)
	target.vitality.boons.add(spell.id, spell.name, fields, {
		"caster": actor.id, "spell": spell.id, "level": slot, "duration": spell.duration,
		"concentration": spell.needs_concentration,
	})
	var entry := _create_entry(actor, spell, slot, target)
	entry.boon = spell.id
	match effect.until:
		"caster_start":
			entry.merge({"rounds": 1, "owner": actor.id, "when": "start"}, true)
		"caster_end":
			# O fim deste turno conta como o primeiro.
			var is_own_turn := battle.get_current() == actor
			entry.merge({"rounds": 2 if is_own_turn else 1, "owner": actor.id, "when": "end"}, true)
		"target_start":
			entry.merge({"rounds": 1, "owner": target.id, "when": "start"}, true)
	battle.effects.append(entry)
	battle.tell("effect_added", {
		"combatant": target.id, "spell": spell.id, "name": spell.name,
		"hit_points": target.vitality.hit_points,
	})


## Bônus que alguém já trazia de fora da luta passam a fazer parte dela.
static func import_boons(battle: Battle, target: Combatant) -> void:
	var boons := target.vitality.boons.get_all()
	for key in boons:
		var origin: Dictionary = boons[key].origin
		var spell := SpellCatalog.find(origin.get("spell", ""))
		if spell == null:
			continue
		battle.effects.append({
			"target": target.id, "source": origin.caster, "name": spell.name, "condition": "",
			"rounds": 0, "owner": "", "when": "", "save": {}, "spell": spell.id,
			"slot": origin.level, "is_concentration": origin.concentration, "boon": key,
		})


## Magias em alguém, sem repetir.
static func list_on(battle: Battle, target: Combatant) -> Array[String]:
	var spells: Array[String] = []
	for effect in battle.effects:
		if effect.target == target.id and effect.has("spell") and effect.spell not in spells:
			spells.append(effect.spell)
	return spells


## Encerra uma magia em alguém.
static func end_on(battle: Battle, target: Combatant, spell_id: String) -> void:
	for effect: Dictionary in battle.effects.duplicate():
		if effect.target == target.id and effect.get("spell", "") == spell_id:
			BattleEffects.end(battle, effect)


## Faz resistir quem se feriu enquanto mantinha uma magia.
static func test_concentration(battle: Battle, target: Combatant, damage: int) -> void:
	if target.magic == null or target.magic.concentration.is_empty() or damage <= 0:
		return
	@warning_ignore("integer_division")
	var difficulty := maxi(damage / 2, 10)
	if not BattleEffects.resist(
		battle, target, Attributes.CONSTITUTION, difficulty, "Concentração"
	):
		drop_concentration(battle, target)


## Encerra tudo o que dependia da concentração de alguém.
static func drop_concentration(battle: Battle, caster: Combatant) -> void:
	if caster.magic == null or caster.magic.concentration.is_empty():
		return
	var spell := SpellCatalog.find(caster.magic.concentration.spell)
	caster.magic.concentration = {}
	for effect: Dictionary in battle.effects.duplicate():
		if effect.get("is_concentration", false) and effect.source == caster.id:
			BattleEffects.end(battle, effect)
	for zone: Dictionary in battle.zones.duplicate():
		if zone.is_concentration and zone.source == caster.id:
			BattleZones.end(battle, zone)
	battle.tell("concentration_ended", {"combatant": caster.id, "name": spell.name})


## Esquece os efeitos cujo bônus já se gastou, e a concentração que não mantém mais nada.
static func sweep(battle: Battle) -> void:
	for effect: Dictionary in battle.effects.duplicate():
		if effect.has("boon") and not battle.find(effect.target).vitality.boons.has(effect.boon):
			BattleEffects.end(battle, effect)
	for caster in battle.get_all():
		if caster.magic != null and not caster.magic.concentration.is_empty():
			if not _is_holding(battle, caster):
				drop_concentration(battle, caster)


## Verdadeiro se quem está na área sofreria algo da magia.
static func can_touch(
	battle: Battle, actor: Combatant, spell: Spell, target: Combatant
) -> bool:
	if spell.has_effect("sleep"):
		return _can_sleep(target)
	var zone: Dictionary = spell.get_effect("zone").get("zone", {})
	return zone.get("who", SpellSchema.ANYONE) == SpellSchema.ANYONE or actor.is_against(target)


static func _is_holding(battle: Battle, caster: Combatant) -> bool:
	var spell := SpellCatalog.find(caster.magic.concentration.spell)
	# Uma magia de exploração não tem o que mostrar na luta.
	if not spell.is_for_battle():
		return true
	return battle.effects.any(func(effect: Dictionary) -> bool:
		return effect.get("is_concentration", false) and effect.source == caster.id
	) or battle.zones.any(func(zone: Dictionary) -> bool:
		return zone.is_concentration and zone.source == caster.id
	)


static func _spend_turn(actor: Combatant, spell: Spell) -> void:
	match spell.time:
		SpellSchema.BONUS:
			actor.has_bonus_action = false
			actor.has_cast_bonus = true
		SpellSchema.ACTION:
			actor.has_action = false
			actor.has_cast_spell = actor.has_cast_spell or not spell.is_cantrip()


static func _tell_cast(
	battle: Battle, actor: Combatant, spell: Spell, slot: int, target_ids: Array,
	aim: Vector2i, cells: Array = []
) -> void:
	battle.tell("cast", {
		"combatant": actor.id, "spell": spell.id, "name": spell.name, "slot": slot,
		"targets": target_ids.duplicate(), "cell": aim, "cells": cells,
	})


static func _cast_on_area(
	battle: Battle, actor: Combatant, spell: Spell, slot: int, cells: Dictionary[Vector2i, bool],
	origin: Vector2i
) -> void:
	if spell.has_effect("zone"):
		BattleZones.add(battle, actor, spell, slot, cells)
		return
	var inside := BattleArea.list_inside(battle, cells)
	if spell.has_effect("sleep"):
		_put_to_sleep(battle, actor, spell, slot, inside)
		return
	var spared := BattleMagic.list_spared(battle, actor, spell, slot, inside)
	if not spared.is_empty():
		battle.tell("spared", {
			"combatant": actor.id,
			"targets": spared.map(func(one: Combatant) -> String: return one.id),
		})
	var rolled := _roll_damage(battle, actor, spell, slot)
	for target in inside:
		if target not in spared:
			var cover := battle.grid.get_cover(origin, target.cell, 1, target.size)
			await _make_resist(battle, actor, spell, slot, target, rolled, cover)


static func _cast_on_targets(
	battle: Battle, actor: Combatant, spell: Spell, slot: int, targets: Array[Combatant]
) -> void:
	if not spell.attack.is_empty():
		for target in targets:
			if target.is_present() and not battle.is_interrupted(actor):
				await _attack(battle, actor, spell, slot, target)
		return
	var rolled := _roll_damage(battle, actor, spell, slot)
	for target in targets:
		if not spell.save.is_empty():
			var cover := battle.get_cover(actor, target)
			await _make_resist(battle, actor, spell, slot, target, rolled, cover)
		elif not target.vitality.boons.blocks(spell.id):
			if target.is_present() or spell.targets.state == "dead":
				await _apply(battle, actor, spell, slot, target, rolled, false)
		else:
			battle.tell("unaffected", {"combatant": target.id, "cause": spell.name})


static func _attack(
	battle: Battle, actor: Combatant, spell: Spell, slot: int, target: Combatant
) -> void:
	var strike := Strike.from_spell(actor, spell, slot)
	if not await BattleAttacks.resolve(battle, actor, strike, target) or not target.is_standing():
		return
	for effect: Dictionary in spell.effects:
		if not effect.has("damage"):
			await _apply_effect(battle, actor, spell, slot, target, effect)


static func _make_resist(
	battle: Battle, actor: Combatant, spell: Spell, slot: int, target: Combatant, rolled: Dictionary,
	cover: BattleGrid.Cover
) -> void:
	if not target.is_present():
		return
	var bonus := 0
	if spell.save.attribute == Attributes.DEXTERITY and not spell.save.ignores_cover:
		# O que contorna os obstáculos também alcança quem está atrás deles.
		bonus = 0 if spell.area.get("spreads", false) else BattleGrid.COVER_BONUS[cover]
	var passed := BattleEffects.resist(
		battle, target, spell.save.attribute, actor.magic.get_difficulty(spell), spell.name, "", bonus
	)
	if not passed or spell.save.half:
		await _apply(battle, actor, spell, slot, target, rolled, passed)


## Aplica os efeitos em alguém. Quem passou no teste só sofre metade do dano.
static func _apply(
	battle: Battle, actor: Combatant, spell: Spell, slot: int, target: Combatant,
	rolled: Dictionary, passed: bool
) -> void:
	if not rolled.is_empty():
		@warning_ignore("integer_division")
		var amount: int = rolled.amount / 2 if passed else rolled.amount
		BattleEffects.deal(battle, target, [Damage.new(amount, rolled.type)], actor)
	if passed:
		return
	for effect: Dictionary in spell.effects:
		if not effect.has("damage") and (target.is_present() or effect.has("revive")):
			await _apply_effect(battle, actor, spell, slot, target, effect)


## O dano é rolado uma só vez para todos os atingidos (SRD, p. 96). Vazio, se não houver dano.
static func _roll_damage(
	battle: Battle, actor: Combatant, spell: Spell, slot: int
) -> Dictionary:
	var effect := spell.get_effect("damage")
	if effect.is_empty():
		return {}
	var dice := spell.get_dice(effect.damage, effect.higher, slot, actor.magic.get_level())
	return {
		"amount": BattleEffects.roll_dice(battle, actor, dice, "Dano: %s" % spell.name),
		"type": effect.type,
	}


static func _apply_effect(
	battle: Battle, actor: Combatant, spell: Spell, slot: int, target: Combatant,
	effect: Dictionary
) -> void:
	if effect.has("heal"):
		_heal(battle, actor, spell, slot, target, effect)
	elif effect.has("temporary"):
		var dice := SpellTexts.add_modifier(
			effect.temporary, effect.higher_amount * (slot - spell.level)
		)
		var amount := BattleEffects.roll_dice(battle, actor, dice, spell.name)
		target.vitality.gain_temporary(amount)
		battle.tell("protected", {
			"combatant": target.id, "amount": amount, "hit_points": target.vitality.hit_points
		})
	elif effect.has("condition"):
		_impose(battle, actor, spell, slot, target, effect)
	elif effect.has("cure"):
		_cure(battle, target, effect.cure)
	elif effect.has("grant"):
		grant(battle, actor, spell, slot, target, effect)
	elif effect.has("push"):
		_push(battle, actor, target, effect.push)
	elif effect.has("stabilize"):
		if target.vitality.stabilize():
			battle.tell("stabilized", {"combatant": target.id})
	elif effect.has("revive"):
		_revive(battle, actor, target, effect.revive)
	elif effect.has("dispel"):
		_dispel(battle, actor, spell, slot, target, effect.dispel)
	elif effect.has("weapon"):
		await BattleWeapons.summon(battle, actor, spell, slot, target)


static func _heal(
	battle: Battle, actor: Combatant, spell: Spell, slot: int, target: Combatant,
	effect: Dictionary
) -> void:
	var dice := spell.get_dice(effect.heal, effect.higher, slot, actor.magic.get_level())
	var bonus := actor.magic.get_modifier(spell) if effect.modifier else 0
	if actor.has_talent("disciple_of_life") and not spell.is_cantrip():
		bonus += 2 + slot
	var amount := Healing.roll(
		battle.roller, battle.create_roll_id(), SpellTexts.add_modifier(dice, bonus), actor.name,
		actor.player, "Cura: %s" % spell.name, target.vitality
	)
	BattleEffects.heal(battle, target, amount, actor)


static func _impose(
	battle: Battle, actor: Combatant, spell: Spell, slot: int, target: Combatant,
	effect: Dictionary
) -> void:
	# A chave da magia separa esta condição da mesma vinda de outro lugar.
	if not BattleEffects.add_condition(battle, target, effect.condition, _get_key(actor, spell)):
		return
	var entry := _create_entry(actor, spell, slot, target)
	entry.condition = effect.condition
	entry.key = _get_key(actor, spell)
	entry.is_fragile = effect.is_fragile
	if spell.save.get("repeat", false):
		entry.save = {
			"attribute": spell.save.attribute, "difficulty": actor.magic.get_difficulty(spell)
		}
	battle.effects.append(entry)


## Uma só condição, na ordem da magia.
static func _cure(battle: Battle, target: Combatant, conditions: Array) -> void:
	for condition: String in conditions:
		if target.conditions.has(condition):
			target.conditions.remove_all(condition)
			BattleEffects.forget(battle, target, condition)
			battle.tell("condition_removed", {"combatant": target.id, "condition": condition})
			return


## Empurra para longe, em linha reta, até a distância ou até esbarrar em algo.
static func _push(battle: Battle, actor: Combatant, target: Combatant, distance: int) -> void:
	var away := Vector2(target.cell - actor.cell)
	var angle := snappedf(away.angle(), PI / 4.0)
	var step := Vector2i(roundi(cos(angle)), roundi(sin(angle)))
	var occupied := battle.list_occupied(target)
	var from := target.cell
	@warning_ignore("integer_division")
	for _cell in distance / BattleGrid.FEET_PER_CELL:
		var next := target.cell + step
		if not battle.grid.can_step(target.cell, step, target.size):
			break
		if BattleGrid.list_cells(next, target.size).any(func(part: Vector2i) -> bool:
			return battle.grid.is_blocked(part) or occupied.has(part)
		):
			break
		target.cell = next
	if target.cell != from:
		battle.tell("pushed", {"combatant": target.id, "from": from, "to": target.cell})
		BattleMoves.update_sight(battle)
		BattleZones.follow(battle, target)
		BattleZones.enter(battle, target, from)


static func _teleport(battle: Battle, actor: Combatant, to: Vector2i) -> void:
	var from := actor.cell
	actor.cell = to
	battle.tell("teleported", {"combatant": actor.id, "from": from, "to": to})
	BattleMoves.update_sight(battle)
	BattleZones.follow(battle, actor)
	BattleZones.enter(battle, actor, from)


static func _revive(battle: Battle, actor: Combatant, target: Combatant, amount: int) -> void:
	target.vitality.revive()
	target.conditions.add(Conditions.PRONE)
	target.vitality.heal(amount - target.vitality.hit_points)
	target.cell = battle.find_free_cell(target.cell, target)
	battle.tell("revived", {
		"combatant": target.id, "source": actor.id, "cell": target.cell,
		"hit_points": target.vitality.hit_points,
	})


static func _dispel(
	battle: Battle, actor: Combatant, spell: Spell, slot: int, target: Combatant, limit: int
) -> void:
	for spell_id in list_on(battle, target):
		var level := 0
		for effect in battle.effects:
			if effect.target == target.id and effect.get("spell", "") == spell_id:
				level = maxi(level, effect.slot)
		if level > maxi(limit, slot):
			var test := actor.create_ability_check(actor.magic.get_attribute(spell))
			var result := test.roll(
				battle.roller, battle.create_roll_id(), actor.player, 10 + level
			)
			battle.tell("checked", {
				"combatant": actor.id, "skill": "", "attribute": actor.magic.get_attribute(spell),
				"roll": result.to_dict(), "passed": result.is_success,
			})
			if not result.is_success:
				continue
		end_on(battle, target, spell_id)


## Das mais feridas às mais fortes, enquanto a soma der.
static func _put_to_sleep(
	battle: Battle, actor: Combatant, spell: Spell, slot: int, inside: Array[Combatant]
) -> void:
	var effect := spell.get_effect("sleep")
	var dice := spell.get_dice(effect.sleep, effect.higher, slot, actor.magic.get_level())
	var left := BattleEffects.roll_dice(battle, actor, dice, spell.name)
	battle.tell("sleep_rolled", {"combatant": actor.id, "amount": left})
	var candidates := inside.filter(_can_sleep)
	candidates.sort_custom(func(a: Combatant, b: Combatant) -> bool:
		return a.vitality.hit_points < b.vitality.hit_points
	)
	for target: Combatant in candidates:
		if target.vitality.hit_points > left:
			break
		left -= target.vitality.hit_points
		var key := _get_key(actor, spell)
		if BattleEffects.add_condition(battle, target, Conditions.UNCONSCIOUS, key):
			var entry := _create_entry(actor, spell, slot, target)
			entry.merge({
				"condition": Conditions.UNCONSCIOUS, "key": key, "until_hurt": true, "can_shake": true
			}, true)
			battle.effects.append(entry)


static func _can_sleep(target: Combatant) -> bool:
	return (
		target.is_standing() and not target.conditions.has(Conditions.UNCONSCIOUS)
		and target.get_kind() != "undead"
		and Conditions.CHARMED not in target.conditions.immunities
		and Conditions.UNCONSCIOUS not in target.conditions.immunities
		and (target.sheet == null or not target.sheet.race.is_sleepless)
	)


static func _create_entry(
	actor: Combatant, spell: Spell, slot: int, target: Combatant
) -> Dictionary:
	var rounds := SpellLife.get_rounds(spell.duration)
	return {
		"target": target.id, "source": actor.id, "name": spell.name, "condition": "",
		"rounds": rounds, "owner": actor.id if rounds > 0 else "", "when": "start", "save": {},
		"spell": spell.id, "slot": slot, "is_concentration": spell.needs_concentration,
	}


static func _get_key(actor: Combatant, spell: Spell) -> String:
	return "%s/%s" % [actor.id, spell.id]
