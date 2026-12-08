class_name BattleTalents
## Talentos de classe durante a luta, menos os que só mudam uma conta.
##
## O comando `talent` tem `talent`, o identificador dele. Os que reagem a um ataque são perguntados
## por `BattleAttacks`.

const SECOND_WIND := "second_wind"
const ACTION_SURGE := "action_surge"
const TURN_UNDEAD := "turn_undead"
const PRESERVE_LIFE := "preserve_life"
const SNEAK_ATTACK := "sneak_attack"
const PROTECTION := "protection"
const UNCANNY_DODGE := "uncanny_dodge"

## Alcance de Canalizar Divindade, em pés.
const DIVINITY_RANGE := 30

const _ACTIVE: Array[String] = [SECOND_WIND, ACTION_SURGE, TURN_UNDEAD, PRESERVE_LIFE]
## O que resta a quem foi expulso (SRD, p. 17).
const _TURNED_COMMANDS: Array[String] = [
	"end_turn", "move", "stand_up", "flee", "dash", "dodge", "disengage"
]
const _TURNED_ROUNDS := 10
## Maior desafio que Destruir Mortos-Vivos alcança no nível 5.
const _DESTROYED_CHALLENGE := 0.5


## Talentos que se usam por vontade própria na luta, com ou sem usos restantes.
static func list_active(actor: Combatant) -> Array[Talent]:
	if actor.talents == null:
		return []
	return actor.talents.list_known().filter(
		func(talent: Talent) -> bool: return talent.id in _ACTIVE
	)


static func find_problem(battle: Battle, actor: Combatant, talent_id: String) -> String:
	if actor.talents == null or talent_id not in _ACTIVE:
		return "Esse talento não existe."
	var problem := actor.talents.find_problem(talent_id)
	if not problem.is_empty():
		return problem
	match actor.talents.find(talent_id).time:
		"action":
			if not actor.has_action:
				return "Já usou a ação deste turno."
		"bonus":
			if not actor.has_bonus_action:
				return "Já usou a ação bônus deste turno."
	match talent_id:
		SECOND_WIND:
			if actor.vitality.hit_points >= actor.vitality.max_hit_points:
				return "Já está com a vida cheia."
		ACTION_SURGE:
			if actor.has_action:
				return "Antes, use a ação deste turno."
		TURN_UNDEAD:
			if list_turnable(battle, actor).is_empty():
				return "Não há mortos-vivos por perto."
		PRESERVE_LIFE:
			if _list_needy(battle, actor).is_empty():
				return "Ninguém por perto está com menos da metade da vida."
	return ""


static func run(battle: Battle, actor: Combatant, talent_id: String) -> void:
	var talent := actor.talents.find(talent_id)
	actor.talents.spend(talent_id)
	match talent.time:
		"action":
			actor.has_action = false
		"bonus":
			actor.has_bonus_action = false
	BattleActions.reveal(battle, actor)
	tell_use(battle, actor, talent_id)
	match talent_id:
		SECOND_WIND:
			var amount := TalentHealing.roll_second_wind(
				battle.roller, battle.create_roll_id(), actor.sheet, actor.player, actor.vitality
			)
			BattleEffects.heal(battle, actor, amount, actor)
		ACTION_SURGE:
			actor.has_action = true
		TURN_UNDEAD:
			_turn_undead(battle, actor)
		PRESERVE_LIFE:
			_preserve_life(battle, actor)


static func tell_use(battle: Battle, actor: Combatant, talent_id: String) -> void:
	var talent := actor.talents.find(talent_id)
	battle.tell("talent_used", {
		"combatant": actor.id, "talent": talent_id, "name": talent.name, "cell": actor.cell
	})


## Mortos-vivos ao alcance, que veem ou ouvem quem os expulsa.
static func list_turnable(battle: Battle, actor: Combatant) -> Array[Combatant]:
	return battle.get_opponents(actor).filter(func(enemy: Combatant) -> bool:
		return (
			enemy.get_kind() == "undead" and battle.get_distance(actor, enemy) <= DIVINITY_RANGE
			and not enemy.vitality.boons.has(TURN_UNDEAD)
			and (enemy.conditions.can_hear() or battle.can_see(enemy, actor))
		)
	)


static func find_turned_problem(actor: Combatant, command: Dictionary) -> String:
	if command.do in _TURNED_COMMANDS or not actor.vitality.boons.is_any("turned"):
		return ""
	return "Só consegue pensar em fugir."


## Quem foi expulso não chega mais perto, nem fica perto.
static func is_repelled(battle: Battle, mover: Combatant, to: Vector2i) -> bool:
	for source in list_turners(battle, mover):
		var after := BattleGrid.get_distance(to, source.cell, mover.size, source.size)
		if after <= DIVINITY_RANGE and after <= battle.get_distance(mover, source):
			return true
	return false


## De quem alguém precisa fugir.
static func list_turners(battle: Battle, actor: Combatant) -> Array[Combatant]:
	var sources: Array[Combatant] = []
	var boons := actor.vitality.boons.get_all()
	for key in boons:
		var source := battle.find(boons[key].origin.get("caster", ""))
		if boons[key].fields.turned and source != null and source.is_present():
			sources.append(source)
	return sources


## Aliado de escudo que pode atrapalhar um ataque contra outro, ou `null`.
static func find_protector(
	battle: Battle, attacker: Combatant, target: Combatant
) -> Combatant:
	for ally in battle.get_opponents(attacker):
		if (
			ally != target and ally.sheet != null and ally.sheet.growth.style == Growth.PROTECTION
			and ally.sheet.equipment.has_shield() and ally.can_react()
			and battle.get_distance(ally, target) <= BattleAttacks.NEAR
			and battle.can_see(ally, attacker)
		):
			return ally
	return null


static func can_dodge(battle: Battle, attacker: Combatant, target: Combatant) -> bool:
	return (
		target.has_talent(UNCANNY_DODGE) and target.can_react() and battle.can_see(target, attacker)
	)


## Dados do Ataque Furtivo que cabem neste golpe, ou vazio. Vale uma vez por turno, de qualquer um: com
## vantagem, ou com um inimigo do alvo ao lado dele (SRD, p. 39).
static func get_sneak_dice(
	battle: Battle, attacker: Combatant, strike: Strike, target: Combatant, stance: D20Test.Stance
) -> String:
	if not attacker.has_talent(SNEAK_ATTACK) or not strike.is_precise:
		return ""
	if attacker.last_sneak == battle.get_turn_key() or stance == D20Test.Stance.DISADVANTAGE:
		return ""
	if stance != D20Test.Stance.ADVANTAGE:
		if not BattleAttacks.has_ally_near(battle, attacker, target):
			return ""
	return attacker.talents.find(SNEAK_ATTACK).get_dice(attacker.sheet.level)


static func _turn_undead(battle: Battle, actor: Combatant) -> void:
	var difficulty := actor.magic.get_class_difficulty()
	for enemy in list_turnable(battle, actor):
		if BattleEffects.resist(
			battle, enemy, Attributes.WISDOM, difficulty, "Expulsar Mortos-Vivos"
		):
			continue
		var is_weak := enemy.creature.get_challenge_value() <= _DESTROYED_CHALLENGE
		if actor.has_talent("destroy_undead") and is_weak:
			BattleEffects.destroy(battle, enemy, actor)
			continue
		enemy.vitality.boons.add(
			TURN_UNDEAD, "Expulso", {"turned": true, "no_reactions": true}, {"caster": actor.id}
		)
		battle.effects.append({
			"target": enemy.id, "source": actor.id, "name": "Expulsar Mortos-Vivos",
			"condition": "", "rounds": _TURNED_ROUNDS, "owner": actor.id, "when": "start",
			"save": {}, "boon": TURN_UNDEAD, "until_hurt": true,
		})
		battle.tell("effect_added", {
			"combatant": enemy.id, "spell": "", "name": "Expulso",
			"hit_points": enemy.vitality.hit_points,
		})


static func _preserve_life(battle: Battle, actor: Combatant) -> void:
	var needy := _list_needy(battle, actor)
	var shares := TalentHealing.share_life(
		actor.sheet.level, needy.map(func(one: Combatant) -> Vitality: return one.vitality)
	)
	for index in needy.size():
		if shares[index] > 0:
			BattleEffects.heal(battle, needy[index], shares[index], actor)


static func _list_needy(battle: Battle, actor: Combatant) -> Array[Combatant]:
	return battle.get_present().filter(func(one: Combatant) -> bool:
		return (
			not actor.is_against(one) and one.get_kind() != "undead"
			and battle.get_distance(actor, one) <= DIVINITY_RANGE
			and TalentHealing.get_room(one.vitality) > 0
		)
	)
