class_name BattleActions
## O que se pode fazer em um turno: confere e executa cada comando.
##
## Um comando é um dicionário com `do` e o que ele precisar: `to`, a casa; `strike`, o ataque;
## `target`, o identificador de alguém; `object`, o de algo do cenário; `item`, o de algo da mochila.
## Com `bonus`, gasta a ação bônus, se algum traço permitir. As magias estão em `BattleMagic`, e os
## talentos, em `BattleTalents`.
##
## Uma coisa do cenário, em `Battle.features`, tem `id`, `name`, `cell`, `uses` e `effect`: dano em
## quem estiver a até `radius` pés, com resistência.

const STABILIZE_DIFFICULTY := 10

## Comandos que gastam uma ação inteira, e o nome de cada um.
const ACTIONS: Dictionary[String, String] = {
	"dodge": "Esquivar",
	"dash": "Disparada",
	"disengage": "Desengajar",
	"help": "Ajudar",
	"hide": "Esconder-se",
	"search": "Procurar",
	"ready": "Preparar ataque",
	"stabilize": "Estabilizar",
	"use_object": "Usar objeto",
	"swap_shield": "Trocar o escudo",
	"extinguish": "Apagar o fogo",
	"wake": "Acordar",
}

## Quem pode largar as armas, e com que inteligência.
const SURRENDERING_KINDS: Array[String] = ["humanoid", "giant"]
const SURRENDER_INTELLIGENCE := 6

const _NO_ACTION := "Já usou a ação deste turno."


static func find_problem(battle: Battle, actor: Combatant, command: Dictionary) -> String:
	if actor.vitality.is_dying:
		return "" if command.do == "death_save" else "Está lutando contra a morte."
	var turned := BattleTalents.find_turned_problem(actor, command)
	if not turned.is_empty():
		return turned
	match command.do:
		"end_turn":
			return ""
		"death_save":
			return "Não está em perigo."
		"move":
			return BattleMoves.find_problem(battle, actor, command.to)
		"stand_up":
			return _find_stand_up_problem(actor)
		"flee":
			return _find_flee_problem(battle, actor)
		"surrender":
			return find_surrender_problem(battle, actor)
		"attack":
			return _find_attack_problem(battle, actor, command)
		"use_item":
			return BattleItems.find_problem(battle, actor, command)
		"cast":
			return BattleMagic.find_problem(battle, actor, command)
		"weapon":
			return BattleWeapons.find_problem(battle, actor, battle.find(command.get("target", "")))
		"talent":
			return BattleTalents.find_problem(battle, actor, command.get("talent", ""))
	if not ACTIONS.has(command.do):
		return "Esse comando não existe."
	var problem := _find_cost_problem(actor, command)
	return problem if not problem.is_empty() else _find_action_problem(battle, actor, command)


static func run(battle: Battle, actor: Combatant, command: Dictionary) -> void:
	match command.do:
		"death_save":
			BattleEffects.roll_death_save(battle, actor)
		"move":
			await BattleMoves.walk(battle, actor, command.to)
		"stand_up":
			actor.movement_used += _get_stand_up_cost(actor)
			BattleEffects.remove_condition(battle, actor, Conditions.PRONE)
		"flee":
			actor.has_left = true
			battle.tell("left", {"combatant": actor.id})
		"surrender":
			actor.has_left = true
			actor.has_surrendered = true
			battle.tell("surrendered", {"combatant": actor.id})
		"attack":
			var strike := actor.find_strike(command.strike)
			Arsenal.spend_turn(actor, strike)
			Arsenal.prepare(battle, actor, strike)
			await BattleAttacks.resolve(battle, actor, strike, battle.find(command.target))
		"use_item":
			await BattleItems.run(battle, actor, command)
		"cast":
			await BattleSpells.run(battle, actor, command)
		"weapon":
			await BattleWeapons.run(battle, actor, battle.find(command.target))
		"talent":
			BattleTalents.run(battle, actor, command.talent)
	if ACTIONS.has(command.do):
		_spend(actor, command)
		_act(battle, actor, command)


## Um inimigo que pensa e perdeu a coragem pode largar as armas no próprio turno. Adaptação digital:
## o SRD deixa a rendição ao mestre, e aqui ela vale como vitória dos heróis.
static func find_surrender_problem(battle: Battle, actor: Combatant) -> String:
	if actor.is_hero() or actor.creature == null:
		return "Só os inimigos se rendem."
	if actor.creature.kind not in SURRENDERING_KINDS or actor.creature.get_attribute(
		Attributes.INTELLIGENCE
	) < SURRENDER_INTELLIGENCE:
		return "Não sabe se render."
	if not actor.is_able():
		return "Não consegue agir."
	if not battle.is_routed():
		return "Ainda tem coragem."
	return ""


## Quem estava escondido passa a ser visto.
static func reveal(battle: Battle, combatant: Combatant) -> void:
	if combatant.is_hidden:
		combatant.is_hidden = false
		combatant.last_seen = combatant.cell
		battle.tell("revealed", {"combatant": combatant.id})


## Traço ou talento que permite o comando com a ação bônus.
static func allows_bonus(actor: Combatant, command: String) -> bool:
	match command:
		"disengage", "hide":
			return actor.has_trait("nimble_escape") or actor.has_talent("cunning_action")
		"dash":
			return actor.has_trait("aggressive") or actor.has_talent("cunning_action")
		"use_object":
			return actor.has_talent("fast_hands")
	return false


## Companheiros ao lado que uma sacudida acordaria.
static func list_sleepers(battle: Battle, actor: Combatant) -> Array[Combatant]:
	return battle.get_present().filter(func(other: Combatant) -> bool:
		return (
			not actor.is_against(other) and battle.get_distance(actor, other) <= BattleAttacks.NEAR
			and not BattleEffects.list_marked(battle, other, "can_shake").is_empty()
		)
	)


## Companheiros caídos ao alcance das mãos.
static func list_fallen(battle: Battle, actor: Combatant) -> Array[Combatant]:
	return battle.get_present().filter(func(other: Combatant) -> bool:
		return (
			not actor.is_against(other) and other.vitality.is_dying
			and battle.get_distance(actor, other) <= BattleAttacks.NEAR
		)
	)


static func _find_attack_problem(
	battle: Battle, actor: Combatant, command: Dictionary
) -> String:
	var strike := actor.find_strike(command.strike)
	if strike == null:
		return "Esse ataque não existe."
	var problem := Arsenal.find_turn_problem(actor, strike)
	if not problem.is_empty():
		return problem
	return BattleAttacks.find_problem(battle, actor, strike, battle.find(command.target))


static func _find_stand_up_problem(actor: Combatant) -> String:
	if not actor.conditions.has(Conditions.PRONE):
		return "Já está de pé."
	if actor.get_speed() == 0 or actor.get_movement_left() < _get_stand_up_cost(actor):
		return "Falta movimento para se levantar."
	return ""


static func _find_flee_problem(battle: Battle, actor: Combatant) -> String:
	if actor.is_hero() and not battle.can_retreat:
		return "Não há como fugir desta luta."
	if not battle.grid.is_edge(actor.cell, actor.size):
		return "Só se foge pela borda da arena."
	return ""


static func _find_cost_problem(actor: Combatant, command: Dictionary) -> String:
	if command.get("bonus", false):
		if not allows_bonus(actor, command.do):
			return "Nada permite fazer isso com a ação bônus."
		return "" if actor.has_bonus_action else "Já usou a ação bônus deste turno."
	return "" if actor.has_action else _NO_ACTION


static func _find_action_problem(
	battle: Battle, actor: Combatant, command: Dictionary
) -> String:
	var target := battle.find(command.get("target", ""))
	match command.do:
		"help":
			if target == null or not target.is_present() or not actor.is_against(target):
				return "Ajuda-se a atacar um inimigo."
			if battle.get_distance(actor, target) > BattleAttacks.NEAR:
				return "O inimigo precisa estar ao lado."
			if battle.get_present().filter(
				func(other: Combatant) -> bool: return not actor.is_against(other)
			).size() < 2:
				return "Não há ninguém para ajudar."
		"hide":
			if actor.is_hidden:
				return "Já está escondido."
			if not BattleMoves.can_stay_hidden(battle, actor):
				return "Os inimigos o veem claramente aqui."
		"search":
			if not battle.get_opponents(actor).any(
				func(enemy: Combatant) -> bool: return enemy.is_hidden
			):
				return "Não há ninguém escondido."
		"ready":
			var strike := actor.find_strike(command.get("strike", ""))
			if strike == null:
				return "Escolha um ataque."
			if strike.is_off_hand:
				return "Prepare a arma da mão principal."
			var problem := Arsenal.find_turn_problem(actor, strike)
			return problem if not problem.is_empty() else Arsenal.find_problem(actor, strike)
		"swap_shield":
			return Arsenal.find_shield_problem(actor)
		"extinguish":
			if BattleEffects.list_burns(battle, actor).is_empty():
				return "Nada está pegando fogo."
		"wake":
			if target == null or target not in list_sleepers(battle, actor):
				return "Só dá para acordar quem dorme ao lado."
		"stabilize":
			if target == null or target not in list_fallen(battle, actor):
				return "Só dá para socorrer quem está morrendo ao lado."
		"use_object":
			var feature := find_feature(battle, command.get("object", ""))
			if feature.is_empty() or feature.uses <= 0:
				return "Não há nada para usar."
			if BattleGrid.get_distance(actor.cell, feature.cell, actor.size) > BattleAttacks.NEAR:
				return "É preciso estar ao lado."
	return ""


static func find_feature(battle: Battle, feature_id: String) -> Dictionary:
	for feature in battle.features:
		if feature.id == feature_id:
			return feature
	return {}


static func _spend(actor: Combatant, command: Dictionary) -> void:
	if command.get("bonus", false):
		actor.has_bonus_action = false
	else:
		actor.has_action = false


static func _act(battle: Battle, actor: Combatant, command: Dictionary) -> void:
	battle.tell("acted", {
		"combatant": actor.id, "action": command.do, "target": command.get("target", ""),
	})
	match command.do:
		"dodge":
			actor.is_dodging = true
		"dash":
			actor.dash_count += 1
		"disengage":
			actor.is_disengaged = true
		"help":
			battle.help[command.target] = actor.id
		"hide":
			_hide(battle, actor)
		"search":
			_search(battle, actor)
		"ready":
			actor.readied = actor.find_strike(command.strike)
			Arsenal.prepare(battle, actor, actor.readied)
		"swap_shield":
			Arsenal.swap_shield(battle, actor)
		"extinguish":
			_extinguish(battle, actor)
		"wake":
			var sleeper := battle.find(command.target)
			for effect in BattleEffects.list_marked(battle, sleeper, "can_shake"):
				BattleEffects.end(battle, effect)
		"stabilize":
			_stabilize(battle, actor, battle.find(command.target))
		"use_object":
			_use_feature(battle, actor, find_feature(battle, command.object))


## Precisa superar a Percepção passiva de todos: quem nota avisa os outros.
static func _hide(battle: Battle, actor: Combatant) -> void:
	var difficulty := 0
	for enemy in battle.get_opponents(actor):
		if enemy.is_standing():
			difficulty = maxi(difficulty, enemy.get_passive_perception())
	var result := actor.create_check(Skills.STEALTH).roll(
		battle.roller, battle.create_roll_id(), actor.player, difficulty
	)
	actor.is_hidden = result.is_success
	actor.last_seen = actor.cell
	battle.tell("checked", {
		"combatant": actor.id, "skill": Skills.STEALTH, "roll": result.to_dict(),
		"passed": result.is_success,
	})


static func _search(battle: Battle, actor: Combatant) -> void:
	var hidden := battle.get_opponents(actor).filter(
		func(enemy: Combatant) -> bool: return enemy.is_hidden
	)
	# Cada um é procurado contra a própria Furtividade, sem dado: é a disputa da p. 79 com valor
	# passivo.
	var difficulty := 100
	for enemy: Combatant in hidden:
		difficulty = mini(difficulty, enemy.create_check(Skills.STEALTH).get_passive_score())
	var result := actor.create_check(Skills.PERCEPTION).roll(
		battle.roller, battle.create_roll_id(), actor.player, difficulty
	)
	battle.tell("checked", {
		"combatant": actor.id, "skill": Skills.PERCEPTION, "roll": result.to_dict(),
		"passed": result.is_success,
	})
	for enemy: Combatant in hidden:
		if result.total >= enemy.create_check(Skills.STEALTH).get_passive_score():
			reveal(battle, enemy)


static func _stabilize(battle: Battle, actor: Combatant, target: Combatant) -> void:
	var result := actor.create_check(Skills.MEDICINE).roll(
		battle.roller, battle.create_roll_id(), actor.player, STABILIZE_DIFFICULTY
	)
	battle.tell("checked", {
		"combatant": actor.id, "skill": Skills.MEDICINE, "roll": result.to_dict(),
		"passed": result.is_success,
	})
	if result.is_success and target.vitality.stabilize():
		battle.tell("stabilized", {"combatant": target.id})


static func _extinguish(battle: Battle, actor: Combatant) -> void:
	var burns := BattleEffects.list_burns(battle, actor)
	var difficulty := 0
	for effect in burns:
		difficulty = maxi(difficulty, effect.burn.difficulty)
	var result := actor.create_ability_check(Attributes.DEXTERITY).roll(
		battle.roller, battle.create_roll_id(), actor.player, difficulty
	)
	battle.tell("checked", {
		"combatant": actor.id, "skill": "", "attribute": Attributes.DEXTERITY,
		"roll": result.to_dict(), "passed": result.is_success,
	})
	if result.is_success:
		for effect in burns:
			BattleEffects.end(battle, effect)


static func _use_feature(battle: Battle, actor: Combatant, feature: Dictionary) -> void:
	feature.uses -= 1
	battle.tell("feature_used", {
		"combatant": actor.id, "object": feature.id, "name": feature.name, "cell": feature.cell,
	})
	var effect: Dictionary = feature.effect
	var damage := DiceExpression.parse(effect.damage)
	var request := DiceRequest.new(battle.create_roll_id(), damage, actor.name, actor.player)
	request.purpose = "Dano: %s" % feature.name
	var rolled := battle.roller.roll(request).total
	for target in battle.get_present():
		if target == actor or BattleGrid.get_distance(
			feature.cell, target.cell, 1, target.size
		) > effect.radius:
			continue
		var passed := BattleEffects.resist(
			battle, target, effect.save, effect.difficulty, feature.name
		)
		if passed:
			continue
		BattleEffects.deal(battle, target, [Damage.new(rolled, effect.type)], actor)
		if not effect.condition.is_empty() and target.is_standing():
			BattleEffects.add_condition(battle, target, effect.condition, feature.id)


static func _get_stand_up_cost(actor: Combatant) -> int:
	@warning_ignore("integer_division")
	return actor.get_speed() / 2
