class_name BattleAttacks
## Ataques em uma luta: quem pode atacar quem, com que vantagens, e o que acontece.

const NEAR := 5
const MARTIAL_ADVANTAGE_DICE := "2d6"


## Explica por que o ataque não é possível, ou retorna vazio se for.
static func find_problem(
	battle: Battle, attacker: Combatant, strike: Strike, target: Combatant
) -> String:
	if strike == null:
		return "Esse ataque não existe."
	if target == null or not target.is_present():
		return "O alvo não está mais na luta."
	if target == attacker:
		return "Ninguém ataca a si mesmo."
	var problem := Arsenal.find_problem(attacker, strike)
	if not problem.is_empty():
		return problem
	return find_problem_at(battle, attacker, attacker.cell, strike, target)


## O mesmo, só para o que depende do lugar, se quem ataca estivesse em `cell`.
static func find_problem_at(
	battle: Battle, attacker: Combatant, cell: Vector2i, strike: Strike, target: Combatant
) -> String:
	if target.is_hidden and attacker.is_against(target):
		return "Ninguém sabe onde o alvo está."
	var distance := BattleGrid.get_distance(cell, target.cell, attacker.size, target.size)
	if distance > strike.get_limit():
		return "Fora do alcance."
	var cover := battle.grid.get_cover(cell, target.cell, attacker.size, target.size)
	if cover == BattleGrid.Cover.TOTAL:
		return "Há um obstáculo no caminho."
	if target.id in attacker.conditions.get_sources(Conditions.CHARMED):
		return "Está sob o encanto do alvo."
	return ""


## Ataque pronto para rolar, com as vantagens e desvantagens da situação. `cell` é de onde ele é
## feito.
static func prepare(
	battle: Battle, attacker: Combatant, cell: Vector2i, strike: Strike, target: Combatant
) -> Attack:
	var attack := strike.create_attack()
	var test := attack.test
	var distance := BattleGrid.get_distance(cell, target.cell, attacker.size, target.size)
	attacker.conditions.affect_attack(test, _sees_fear(battle, attacker))
	target.conditions.affect_attack_against(test, distance <= NEAR)
	attacker.vitality.boons.affect_attack(test)
	target.vitality.boons.affect_attack_against(test, attacker.conditions.can_see())
	if strike.favors_metal and target.has_trait("metal_armor"):
		test.add_advantage("Alvo: Metal")
	if strike.is_ranged:
		if distance > strike.normal_range:
			test.add_disadvantage("Alvo distante")
		if _is_threatened(battle, attacker, cell):
			test.add_disadvantage("Inimigo ao lado")
	if attacker.is_hidden:
		test.add_advantage("Escondido")
	if target.is_dodging and target.get_speed() > 0 and target.is_able():
		if battle.can_see(target, attacker) or not attacker.is_hidden:
			test.add_disadvantage("Alvo: Esquiva")
	if battle.help.get(target.id, attacker.id) != attacker.id:
		if not battle.find(battle.help[target.id]).is_against(attacker):
			test.add_advantage("Ajuda")
	if attacker.has_trait("pack_tactics") and has_ally_near(battle, attacker, target):
		test.add_advantage("Matilha")
	return attack


## Classe de armadura do alvo, já com a cobertura.
static func get_armor_class(
	battle: Battle, attacker: Combatant, cell: Vector2i, target: Combatant
) -> int:
	var cover := battle.get_cover_at(attacker, cell, target)
	return target.get_armor_class() + BattleGrid.COVER_BONUS[cover]


## O que esperar de um ataque, sem rolar nada.
static func preview(
	battle: Battle, attacker: Combatant, strike: Strike, target: Combatant
) -> Dictionary:
	var attack := prepare(battle, attacker, attacker.cell, strike, target)
	var armor_class := get_armor_class(battle, attacker, attacker.cell, target)
	return {
		"problem": find_problem(battle, attacker, strike, target),
		"armor_class": armor_class,
		"cover": battle.get_cover(attacker, target),
		"chance": attack.test.get_chance(armor_class),
		"bonus": attack.test.get_total_modifier(),
		"advantages": attack.test.get_advantages(),
		"disadvantages": attack.test.get_disadvantages(),
		"damage": strike.get_damage_text() if strike.can_hurt(target) else "nenhum",
		"average": attack.get_average_damage(),
	}


## Faz o ataque, do dado ao dano. Quem confere se ele é possível é quem chama. Retorna `true` se
## acertou.
static func resolve(
	battle: Battle, attacker: Combatant, strike: Strike, target: Combatant, is_reaction := false
) -> bool:
	return await resolve_from(battle, attacker, attacker.cell, strike, target, is_reaction)


## O mesmo, se o golpe partir de outra casa, como o de uma arma mágica. Quem pode atrapalhar o ataque
## ou se proteger dele é perguntado no meio.
static func resolve_from(
	battle: Battle, attacker: Combatant, cell: Vector2i, strike: Strike, target: Combatant,
	is_reaction := false
) -> bool:
	var attack := prepare(battle, attacker, cell, strike, target)
	var armor_class := get_armor_class(battle, attacker, cell, target)
	var cover := battle.get_cover_at(attacker, cell, target)
	await _ask_protector(battle, attacker, strike, target, attack)
	if battle.help.get(target.id, attacker.id) != attacker.id:
		battle.help.erase(target.id)
	BattleActions.reveal(battle, attacker)
	Arsenal.consume(battle, attacker, strike)

	var result := attack.roll(battle.roller, battle.create_roll_id(), armor_class, attacker.player)
	target.vitality.boons.spend_exposure()
	BattleEffects.break_fragile(battle, attacker)
	if result.is_success and await _ask_shield(battle, attacker, strike, target, result, armor_class):
		armor_class = get_armor_class(battle, attacker, cell, target)
		result = result.against(armor_class)
	var is_near := BattleGrid.get_distance(cell, target.cell, 1, target.size) <= NEAR
	var lowest := 19 if strike.spell.is_empty() and attacker.has_talent("improved_critical") else 20
	var is_critical := Attack.is_critical(result, target.conditions.is_helpless(is_near), lowest)
	battle.tell("attacked", {
		"combatant": attacker.id, "target": target.id, "strike": strike.name, "art": strike.art,
		"spell": strike.spell, "from": cell,
		"is_ranged": strike.is_ranged, "projectile": strike.projectile, "roll": result.to_dict(),
		"armor_class": armor_class, "cover": cover, "hits": result.is_success,
		"is_critical": is_critical, "is_reaction": is_reaction,
	})
	if not result.is_success:
		return false
	if not strike.can_hurt(target):
		battle.tell("unaffected", {"combatant": target.id, "cause": strike.name})
		return true
	if not strike.burn.is_empty():
		BattleEffects.ignite(battle, target, strike.burn, attacker, strike.name)
		return true
	var is_halved := await _ask_dodge(battle, attacker, strike, target)
	var damage := attack.roll_damage(
		battle.roller, battle.create_roll_id(), is_critical, attacker.player
	)
	var amount := damage.amount + _roll_sneak_attack(
		battle, attacker, strike, target, attack.test.get_stance(), is_critical
	) + _roll_martial_advantage(battle, attacker, strike, target, is_critical)
	if is_halved:
		@warning_ignore("integer_division")
		amount = amount / 2
	BattleEffects.deal(battle, target, [Damage.new(amount, damage.type, is_critical)], attacker)
	if not strike.on_hit.is_empty() and target.is_standing():
		BattleEffects.impose(battle, target, strike.on_hit, attacker, strike.name)
	return true


## O estilo Proteção impõe desvantagem, se isso ainda mudar algo.
static func _ask_protector(
	battle: Battle, attacker: Combatant, strike: Strike, target: Combatant, attack: Attack
) -> void:
	var protector := BattleTalents.find_protector(battle, attacker, target)
	if protector == null or attack.test.get_stance() == D20Test.Stance.DISADVANTAGE:
		return
	if await battle.ask_reaction(protector, BattleTalents.PROTECTION, attacker, strike, target):
		protector.has_reaction = false
		attack.test.add_disadvantage("Proteção")
		battle.tell("protected_ally", {"combatant": protector.id, "target": target.id})


## A magia Escudo só é oferecida quando transforma o acerto em erro. Retorna `true` se foi conjurada.
static func _ask_shield(
	battle: Battle, attacker: Combatant, strike: Strike, target: Combatant, result: D20Result,
	armor_class: int
) -> bool:
	var spell := BattleMagic.find_shield(battle, target)
	if spell == null or result.natural == 20:
		return false
	if result.total >= armor_class + spell.get_effect("grant").grant.armor_class:
		return false
	if not await battle.ask_reaction(target, spell.id, attacker, strike):
		return false
	BattleSpells.cast_reaction(battle, target, spell)
	return true


static func _ask_dodge(
	battle: Battle, attacker: Combatant, strike: Strike, target: Combatant
) -> bool:
	if not BattleTalents.can_dodge(battle, attacker, target):
		return false
	if not await battle.ask_reaction(target, BattleTalents.UNCANNY_DODGE, attacker, strike):
		return false
	target.has_reaction = false
	BattleTalents.tell_use(battle, target, BattleTalents.UNCANNY_DODGE)
	return true


static func _roll_sneak_attack(
	battle: Battle, attacker: Combatant, strike: Strike, target: Combatant,
	stance: D20Test.Stance, is_critical: bool
) -> int:
	var dice := BattleTalents.get_sneak_dice(battle, attacker, strike, target, stance)
	if dice.is_empty():
		return 0
	attacker.last_sneak = battle.get_turn_key()
	if is_critical:
		dice = str(DiceExpression.parse(dice).with_double_dice())
	BattleTalents.tell_use(battle, attacker, BattleTalents.SNEAK_ATTACK)
	return BattleEffects.roll_dice(battle, attacker, dice, "Ataque Furtivo")


## Vantagem Marcial: uma vez por turno, 2d6 a mais se um aliado capaz de agir estiver ao lado do
## alvo (SRD, Hobgoblin). Vale para armas, não para magias.
static func _roll_martial_advantage(
	battle: Battle, attacker: Combatant, strike: Strike, target: Combatant, is_critical: bool
) -> int:
	if not attacker.has_trait("martial_advantage") or not strike.spell.is_empty():
		return 0
	if attacker.last_sneak == battle.get_turn_key() or not has_ally_near(battle, attacker, target):
		return 0
	attacker.last_sneak = battle.get_turn_key()
	var dice := MARTIAL_ADVANTAGE_DICE
	if is_critical:
		dice = str(DiceExpression.parse(dice).with_double_dice())
	battle.tell("trait_used", {"combatant": attacker.id, "name": "Vantagem Marcial"})
	return BattleEffects.roll_dice(battle, attacker, dice, "Vantagem Marcial")


## Um inimigo ao lado atrapalha quem atira, se puder vê-lo e agir.
static func _is_threatened(battle: Battle, attacker: Combatant, cell: Vector2i) -> bool:
	return battle.get_opponents(attacker).any(func(enemy: Combatant) -> bool:
		return (
			BattleGrid.get_distance(cell, enemy.cell, attacker.size, enemy.size) <= NEAR
			and enemy.is_able() and enemy.conditions.can_see() and not attacker.is_hidden
		)
	)


## Um aliado capaz de agir ao lado do alvo.
static func has_ally_near(battle: Battle, attacker: Combatant, target: Combatant) -> bool:
	return battle.get_opponents(target).any(func(ally: Combatant) -> bool:
		return ally != attacker and ally.is_able() and battle.get_distance(ally, target) <= NEAR
	)


static func _sees_fear(battle: Battle, combatant: Combatant) -> bool:
	return combatant.conditions.get_sources(Conditions.FRIGHTENED).any(
		func(source: String) -> bool:
			var cause := battle.find(source)
			return cause == null or (cause.is_present() and battle.can_see(combatant, cause))
	)
