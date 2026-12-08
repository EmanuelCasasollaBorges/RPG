class_name MagicBrain
extends RefCounted
## Escolhe uma magia ou um talento para quem está na vez e não tem jogador.
##
## Dá a cada opção uma nota parecida com o dano que ela causa ou evita, para o `BattleBrain` comparar
## com a de um ataque. Como ele, só conhece o que todos veem e não rola dados.

## Quanto vale, em dano, deixar um inimigo sem agir por uma rodada.
const _STOPPED := 7.0
## Nota de levantar quem está morrendo.
const _RESCUE := 16.0
## O que um espaço gasto tira da nota, por nível.
const _SLOT_COST := 1.6
## Dano em um amigo pesa mais que em um inimigo.
const _FRIEND_WEIGHT := 2.5
## Rodadas em que um bônus no ataque costuma valer.
const _BLESSED_ROUNDS := 3.0

var _battle: Battle
var _actor: Combatant


## Melhor opção que gasta a ação ou, com `is_bonus`, a ação bônus: `command` e `score`. Vazio, se
## nada valer a pena.
func find_best(battle: Battle, is_bonus: bool) -> Dictionary:
	_battle = battle
	_actor = battle.get_current()
	var best := {}
	for option in _list_talents(is_bonus) + _list_spells(is_bonus):
		if option.score > 0.0 and (best.is_empty() or option.score > best.score):
			if battle.find_problem(option.command).is_empty():
				best = option
	return best


func _list_talents(is_bonus: bool) -> Array[Dictionary]:
	var options: Array[Dictionary] = []
	for talent in BattleTalents.list_active(_actor):
		if (talent.time == "bonus") != is_bonus or talent.time == "free":
			continue
		var score := 0.0
		var vitality := _actor.vitality
		match talent.id:
			BattleTalents.SECOND_WIND:
				score = 5.0 if vitality.hit_points * 2 <= vitality.max_hit_points else 0.0
			BattleTalents.TURN_UNDEAD:
				score = BattleTalents.list_turnable(_battle, _actor).size() * _STOPPED * 0.7
			BattleTalents.PRESERVE_LIFE:
				score = _rate_preserve_life()
		options.append({"command": {"do": "talent", "talent": talent.id}, "score": score})
	if is_bonus:
		for target in BattleWeapons.list_targets(_battle, _actor):
			options.append({
				"command": {"do": "weapon", "target": target.id},
				"score": 6.0 - target.vitality.hit_points * 0.01,
			})
	return options


func _rate_preserve_life() -> float:
	var score := 0.0
	for one in _battle.get_present():
		if not _actor.is_against(one) and _actor.sheet != null:
			score += minf(TalentHealing.get_room(one.vitality), _actor.sheet.level * 5) * 0.6
			score += _RESCUE if one.vitality.is_dying else 0.0
	return minf(score, _RESCUE + _actor.sheet.level * 5)


func _list_spells(is_bonus: bool) -> Array[Dictionary]:
	var options: Array[Dictionary] = []
	for spell in BattleMagic.list_spells(_actor):
		if (spell.time == SpellSchema.BONUS) != is_bonus:
			continue
		var slots := _actor.magic.list_slots_for(spell)
		if slots.is_empty():
			continue
		var slot := slots[0]
		if not BattleMagic.find_cast_problem(_actor, spell, slot).is_empty():
			continue
		var option := (
			_aim_area(spell, slot) if not spell.area.is_empty() else _aim_targets(spell, slot)
		)
		if not option.is_empty():
			option.command.merge({"do": "cast", "spell": spell.id, "slot": slot})
			option.score -= slot * _SLOT_COST
			if spell.needs_concentration and not _actor.magic.concentration.is_empty():
				option.score -= _STOPPED
			options.append(option)
	return options


func _aim_targets(spell: Spell, slot: int) -> Dictionary:
	var scores: Dictionary[String, float] = {}
	for target in BattleMagic.list_targets(_battle, _actor, spell):
		var score := _rate_target(spell, slot, target)
		if score > 0.0:
			scores[target.id] = score
	if scores.is_empty():
		return {}
	var order := scores.keys()
	order.sort_custom(func(a: String, b: String) -> bool: return scores[a] > scores[b])
	var chosen: Array[String] = []
	var total := 0.0
	var count := spell.get_target_count(slot)
	if spell.targets.repeat:
		chosen = _split(spell, slot, order, count)
		for target_id in chosen:
			total += scores[target_id]
	else:
		for target_id: String in order:
			var target := _battle.find(target_id)
			if chosen.size() < count and chosen.all(func(other: String) -> bool:
				return BattleMagic.are_together(_battle, spell, _battle.find(other), target)
			):
				chosen.append(target_id)
				total += scores[target_id]
	return {"command": {"targets": chosen}, "score": total}


## Reparte os dardos e os raios: o bastante para derrubar cada alvo, e o resto no seguinte.
func _split(spell: Spell, slot: int, order: Array, count: int) -> Array[String]:
	var chosen: Array[String] = []
	for target_id: String in order:
		var target := _battle.find(target_id)
		var expected := _get_average(spell, slot) * _get_chance(spell, slot, target)
		var needed := ceili(target.vitality.hit_points / maxf(expected, 0.5))
		for _dart in mini(needed, count - chosen.size()):
			chosen.append(target_id)
	while chosen.size() < count:
		chosen.append(order[0])
	return chosen


func _rate_target(spell: Spell, slot: int, target: Combatant) -> float:
	var is_enemy := _actor.is_against(target)
	var score := 0.0
	for effect: Dictionary in spell.effects:
		if effect.has("damage") or effect.has("weapon"):
			score += _rate_damage(spell, slot, target)
			if effect.has("weapon"):
				# Continua atacando nos próximos turnos.
				score *= 2.0
		elif effect.has("heal"):
			score += _rate_healing(target)
		elif effect.has("stabilize"):
			score += _RESCUE * 0.5
		elif effect.has("condition") and effect.condition == Conditions.PARALYZED and is_enemy:
			score += _get_chance(spell, slot, target) * _STOPPED * 2.0
		elif effect.has("grant"):
			score += _rate_grant(spell, effect.grant, target)
	return score


## Só contam os bônus que mudam a luta logo, e uma vez em cada um.
func _rate_grant(spell: Spell, grant: Dictionary, target: Combatant) -> float:
	if target.vitality.boons.has(spell.id) or not target.is_standing():
		return 0.0
	if not grant.attack_die.is_empty() and _battle.round_number <= 2:
		var enemies := _battle.get_opponents(_actor).size()
		return 1.2 * _BLESSED_ROUNDS if enemies > 1 else 0.6
	if grant.armor_class > 0 and _battle.round_number <= 2:
		return 2.0
	return 0.0


func _rate_healing(target: Combatant) -> float:
	var vitality := target.vitality
	if vitality.is_dying:
		return _RESCUE
	return 7.0 if vitality.hit_points * 3 <= vitality.max_hit_points else 0.0


func _rate_damage(spell: Spell, slot: int, target: Combatant) -> float:
	if not target.is_standing():
		return 0.0
	var average := _get_average(spell, slot)
	var type := _get_type(spell)
	average = target.vitality.defenses.get_final(Damage.new(roundi(average), type))
	var chance := _get_chance(spell, slot, target)
	var expected := chance * average
	if not spell.save.is_empty() and spell.save.half:
		expected += (1.0 - chance) * average / 2.0
	# O que passa da vida do alvo se perde, mas derrubar alguém vale mais.
	var useful := minf(expected, target.vitality.hit_points)
	return useful + (chance * 2.0 if average >= target.vitality.hit_points else 0.0)


func _get_average(spell: Spell, slot: int) -> float:
	var effect := spell.get_effect("damage")
	var key := "damage"
	if effect.is_empty():
		effect = spell.get_effect("weapon")
		key = "weapon"
	if effect.is_empty():
		return 0.0
	var dice := DiceExpression.parse(
		spell.get_dice(effect[key], effect.higher, slot, _actor.magic.get_level())
	)
	var bonus := _actor.magic.get_modifier(spell) if key == "weapon" else 0
	return dice.count * (dice.sides + 1) / 2.0 + dice.modifier + bonus


func _get_type(spell: Spell) -> String:
	var effect := spell.get_effect("damage")
	return (spell.get_effect("weapon") if effect.is_empty() else effect).type


func _get_chance(spell: Spell, slot: int, target: Combatant) -> float:
	if spell.attack.is_empty() and spell.save.is_empty() and not spell.has_effect("weapon"):
		return 1.0
	if spell.has_effect("weapon"):
		return 0.6
	return BattleMagic.get_chance(_battle, _actor, spell, slot, target)


## Melhor casa para uma área, entre as que ficam sobre os inimigos ou no meio de dois deles.
func _aim_area(spell: Spell, slot: int) -> Dictionary:
	var best := {}
	for cell in _list_aims(spell):
		if not BattleMagic.find_cell_problem(_battle, _actor, spell, cell).is_empty():
			continue
		var cells := BattleArea.list_cells(_battle, _actor, spell, cell)
		var score := _rate_area(spell, slot, BattleArea.list_inside(_battle, cells))
		if score > 0.0 and (best.is_empty() or score > best.score):
			best = {"command": {"cell": cell}, "score": score}
	return best


func _list_aims(spell: Spell) -> Array[Vector2i]:
	if BattleMagic.is_centered(spell):
		return [_actor.cell]
	var cells: Array[Vector2i] = []
	var enemies := _list_visible_enemies()
	for index in enemies.size():
		cells.append(enemies[index].cell)
		for other in enemies.slice(index + 1):
			var middle: Vector2i = (enemies[index].cell + other.cell) / 2
			if middle not in cells and middle != _actor.cell:
				cells.append(middle)
	return cells


func _rate_area(spell: Spell, slot: int, inside: Array[Combatant]) -> float:
	if spell.has_effect("zone"):
		return _rate_zone(spell)
	if spell.has_effect("sleep"):
		return _rate_sleep(spell, slot, inside)
	var spared := BattleMagic.list_spared(_battle, _actor, spell, slot, inside)
	var score := 0.0
	for target in inside:
		if target in spared:
			continue
		if _actor.is_against(target):
			score += 0.0 if target.is_hidden else _rate_damage(spell, slot, target)
		elif target.is_present():
			score -= maxf(_rate_damage(spell, slot, target), 3.0) * _FRIEND_WEIGHT
	return score


## Uma zona que acompanha quem a conjura vale pelos inimigos que estão por perto.
func _rate_zone(spell: Spell) -> float:
	var zone: Dictionary = spell.get_effect("zone").zone
	if not zone.follows or not _actor.magic.concentration.is_empty():
		return 0.0
	var near := _list_visible_enemies().filter(func(enemy: Combatant) -> bool:
		return _battle.get_distance(_actor, enemy) <= spell.area.size + 10
	)
	return near.size() * 8.0


func _rate_sleep(spell: Spell, slot: int, inside: Array[Combatant]) -> float:
	var effect := spell.get_effect("sleep")
	var dice := DiceExpression.parse(
		spell.get_dice(effect.sleep, effect.higher, slot, _actor.magic.get_level())
	)
	var left := dice.count * (dice.sides + 1) / 2.0 * 0.9
	var order := inside.filter(BattleSpells.can_sleep)
	order.sort_custom(func(a: Combatant, b: Combatant) -> bool:
		return a.vitality.hit_points < b.vitality.hit_points
	)
	var score := 0.0
	for target: Combatant in order:
		left -= target.vitality.hit_points
		if left < 0.0:
			break
		score += _STOPPED * (1.4 if _actor.is_against(target) else -2.0)
	return score


func _list_visible_enemies() -> Array[Combatant]:
	return _battle.get_opponents(_actor).filter(func(enemy: Combatant) -> bool:
		return enemy.is_standing() and not enemy.is_hidden
	)
