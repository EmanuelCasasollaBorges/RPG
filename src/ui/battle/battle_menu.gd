class_name BattleMenu
## Monta as opções de quem está na vez. Não desenha nada e não executa nada.
##
## Cada opção é um dicionário com `name`, `icon`, `text` e `problem`, vazio se ela for possível. O
## que acontece ao escolhê-la depende do campo que tiver:
##
## - `command`: um comando pronto para a `Battle`;
## - `options`: outra lista, aberta no lugar desta;
## - `targets`: quem pode ser escolhido. `command` então só espera o campo `target`;
## - `moves`: escolher uma casa.
##
## As de magia e de talentos vêm de `MagicMenu`.

## Opções principais de um turno.
static func create(battle: Battle) -> Array[Dictionary]:
	var actor := battle.get_current()
	if actor.vitality.is_dying:
		return [_create_option(
			battle, "Resistir à morte", "death_save",
			"Role 10 ou mais. Três sucessos salvam; três falhas matam.", {"do": "death_save"}
		)]
	var options: Array[Dictionary] = []
	if actor.conditions.has(Conditions.PRONE):
		options.append(_create_option(
			battle, "Levantar-se", "stand_up", "Gasta metade do seu deslocamento.", {"do": "stand_up"}
		))
	options.append(_create_move(battle, actor))
	options.append(_create_attacks(battle, actor))
	for group: Dictionary in [
		MagicMenu.create_spells(battle, actor), MagicMenu.create_talents(battle, actor)
	]:
		if not group.is_empty():
			options.append(group)
	var items := _create_items(battle, actor)
	if not items.options.is_empty():
		options.append(items)
	options.append(_create_actions(battle, actor))
	options.append(_create_option(
		battle, "Encerrar turno", "end_turn", "Passa a vez.", {"do": "end_turn"}
	))
	return options


## Opção em que o cursor começa: a magia, para quem vive dela; atacar, se houver alguém ao alcance;
## senão, andar; por fim, passar a vez.
static func find_default(options: Array[Dictionary]) -> int:
	for index in options.size():
		if options[index].get("is_main", false) and options[index].problem.is_empty():
			return index
	for icon: String in ["stand_up", "attack", "move", "end_turn"]:
		for index in options.size():
			var is_spent: bool = icon == "move" and not options[index].get("is_useful", true)
			if options[index].icon == icon and options[index].problem.is_empty() and not is_spent:
				return index
	return 0


## Opções de quem pode reagir agora.
static func create_reaction(battle: Battle) -> Array[Dictionary]:
	var reaction := battle.reaction
	var target := battle.find(reaction.target).name
	var strike := BattleTexts.lower_first(reaction.strike)
	var accept := {"name": "Reagir", "icon": "react", "problem": "", "accepts": true}
	match reaction.kind:
		"opportunity":
			accept.text = "%s se afasta. Ataque com %s." % [target, strike]
		"ready":
			accept.text = "%s chegou ao alcance de %s." % [target, strike]
		BattleTalents.PROTECTION:
			accept.merge({
				"name": "Proteger", "icon": "shield",
				"text": "%s ataca %s. O seu escudo dá desvantagem." % [
					target, battle.find(reaction.ally).name
				],
			}, true)
		BattleTalents.UNCANNY_DODGE:
			accept.merge({
				"name": "Esquiva Sobrenatural", "icon": "talents/uncanny_dodge",
				"text": "%s acertou com %s. Sofra só metade do dano." % [target, strike],
			}, true)
		_:
			accept.merge(_create_shield(battle, reaction, target, strike), true)
	return [
		accept,
		{
			"name": "Deixar passar", "icon": "flee", "problem": "", "accepts": false,
			"text": "Guarda a reação para outra hora nesta rodada.",
		},
	]


## A magia que barra o golpe, com o espaço que ela gasta.
static func _create_shield(
	battle: Battle, reaction: Dictionary, target: String, strike: String
) -> Dictionary:
	var spell := SpellCatalog.find(reaction.kind)
	var magic := battle.find(reaction.combatant).magic
	var slot: int = magic.list_slots_for(spell)[0]
	return {
		"name": spell.name, "icon": "spells/%s" % spell.id,
		"text": "%s acertaria com %s. A magia barra o golpe.\nGasta um espaço de nível %d. %s" % [
			target, strike, slot, "É o último." if magic.get_slots_left(slot) == 1
			else "Restam %d." % magic.get_slots_left(slot),
		],
	}


## Inimigos que se podem ver, do mais perto ao mais longe.
static func list_enemies(battle: Battle, actor: Combatant) -> Array[String]:
	var enemies := battle.get_opponents(actor).filter(
		func(enemy: Combatant) -> bool: return not enemy.is_hidden
	)
	enemies.sort_custom(func(a: Combatant, b: Combatant) -> bool:
		return battle.get_distance(actor, a) < battle.get_distance(actor, b)
	)
	return _get_ids(enemies)


static func _create_move(battle: Battle, actor: Combatant) -> Dictionary:
	var left := actor.get_movement_left()
	var problem := ""
	if left < BattleGrid.FEET_PER_CELL:
		problem = "Não resta movimento neste turno."
	elif BattleMoves.find_reach(battle, actor).size() <= 1:
		problem = "Não há para onde ir."
	return {
		"name": "Mover", "icon": "move", "problem": problem, "moves": true,
		"is_useful": actor.has_action,
		"text": "Restam %s m. Dá para andar antes e depois da ação." % Strike.to_meters(left),
	}


static func _create_attacks(battle: Battle, actor: Combatant) -> Dictionary:
	var options: Array[Dictionary] = []
	for strike in actor.get_strikes():
		options.append(_create_strike(battle, actor, strike))
	var is_possible := options.any(
		func(option: Dictionary) -> bool: return option.problem.is_empty()
	)
	var problem := ""
	if not is_possible:
		var is_spent := not actor.has_action and actor.attacks_left == 0
		problem = "Já usou a ação deste turno." if is_spent else "Nenhum inimigo ao alcance."
	return {
		"name": "Atacar", "icon": "attack", "text": "Escolha a arma e o alvo.", "problem": problem,
		"options": options,
	}


static func _create_strike(battle: Battle, actor: Combatant, strike: Strike) -> Dictionary:
	var targets := list_enemies(battle, actor)
	var problem := "Nenhum inimigo à vista."
	for target in targets:
		problem = battle.find_problem({"do": "attack", "strike": strike.id, "target": target})
		if problem.is_empty():
			break
	return {
		"name": strike.name, "icon": get_strike_icon(strike), "problem": problem,
		"text": BattleTexts.describe_strike(strike, actor), "targets": targets, "strike": strike,
		"command": {"do": "attack", "strike": strike.id},
	}


static func get_strike_icon(strike: Strike) -> String:
	if strike.weapon.is_empty():
		return "claw"
	return "attack" if strike.weapon == Weapons.UNARMED else get_item_icon(strike.weapon)


static func get_item_icon(item_id: String) -> String:
	return "items/%s" % ItemCatalog.find(item_id).get_icon_path().get_file().get_basename()


## O que dá para usar da mochila, com a quantidade de cada um.
static func _create_items(battle: Battle, actor: Combatant) -> Dictionary:
	var options: Array[Dictionary] = []
	for item in BattleItems.list_usable(actor):
		var targets := _get_ids(BattleItems.list_targets(battle, actor, item))
		var command := {"do": "use_item", "item": item.id}
		if actor.has_bonus_action and BattleItems.allows_bonus(actor, item):
			command.bonus = true
		var problem := "Nenhum inimigo à vista."
		for target in targets:
			problem = battle.find_problem(command.merged({"target": target}))
			if problem.is_empty():
				break
		var option := {
			"name": BattleTexts.count_item(item, actor.pack), "icon": get_item_icon(item.id),
			"problem": problem, "text": item.description, "targets": targets, "command": command,
		}
		if not item.splash.is_empty():
			option.strike = Strike.from_splash(actor.sheet, item)
		options.append(option)
	return {
		"name": "Itens", "icon": "items", "problem": "", "options": options,
		"text": "Beber, socorrer ou jogar algo da mochila. %s" % (
			"Itens comuns gastam só a ação bônus." if actor.has_talent("fast_hands") else "Gasta a ação."
		),
	}


static func _create_actions(battle: Battle, actor: Combatant) -> Dictionary:
	var options: Array[Dictionary] = []
	for action: String in ["dodge", "dash", "disengage", "hide"]:
		options.append(_create_option(
			battle, BattleActions.ACTIONS[action], action, BattleTexts.ACTION_TEXTS[action], {"do": action}
		))
	options.append(_create_targeted(battle, "help", list_enemies(battle, actor)))
	var fallen := _get_ids(BattleActions.list_fallen(battle, actor))
	if not fallen.is_empty():
		options.push_front(_create_targeted(battle, "stabilize", fallen))
	var sleepers := _get_ids(BattleActions.list_sleepers(battle, actor))
	if not sleepers.is_empty():
		options.push_front(_create_targeted(battle, "wake", sleepers))
	options.append(_create_ready(battle, actor))
	if not BattleEffects.list_burns(battle, actor).is_empty():
		options.push_front(_create_option(
			battle, BattleActions.ACTIONS.extinguish, "extinguish",
			BattleTexts.ACTION_TEXTS.extinguish, {"do": "extinguish"}
		))
	if Arsenal.find_shield_problem(actor).is_empty():
		var has_shield := actor.sheet.equipment.has_shield()
		options.append(_create_option(
			battle, "Guardar o escudo" if has_shield else "Pôr o escudo", "shield",
			BattleTexts.ACTION_TEXTS.swap_shield, {"do": "swap_shield"}
		))
	if battle.get_opponents(actor).any(func(enemy: Combatant) -> bool: return enemy.is_hidden):
		options.append(_create_option(
			battle, BattleActions.ACTIONS.search, "search", BattleTexts.ACTION_TEXTS.search,
			{"do": "search"}
		))
	for feature in battle.features:
		if feature.uses > 0:
			var command := {"do": "use_object", "object": feature.id}
			if actor.has_bonus_action and actor.has_talent("fast_hands"):
				command.bonus = true
			options.append(_create_option(
				battle, feature.name, "use_object", _describe_feature(feature), command
			))
	options.append(_create_option(
		battle, "Fugir", "flee", "Deixa a luta. A recompensa só vem se o grupo voltar e vencer.",
		{"do": "flee"}
	))
	return {
		"name": "Ações", "icon": "more", "problem": "", "options": options,
		"text": "Esquivar, correr, ajudar, esconder-se e outras ações.",
	}


static func _create_ready(battle: Battle, actor: Combatant) -> Dictionary:
	var options: Array[Dictionary] = []
	for strike in actor.get_strikes():
		if not strike.is_off_hand:
			options.append(_create_option(
				battle, strike.name, get_strike_icon(strike),
				BattleTexts.describe_strike(strike, actor), {"do": "ready", "strike": strike.id}
			))
	var problem: String = options[0].problem
	if options.any(func(option: Dictionary) -> bool: return option.problem.is_empty()):
		problem = ""
	return {
		"name": BattleActions.ACTIONS.ready, "icon": "ready", "text": BattleTexts.ACTION_TEXTS.ready,
		"problem": problem, "options": options,
	}


static func _create_targeted(
	battle: Battle, action: String, targets: Array[String]
) -> Dictionary:
	var problem := "Nenhum inimigo à vista."
	for target in targets:
		problem = battle.find_problem({"do": action, "target": target})
		if problem.is_empty():
			break
	return {
		"name": BattleActions.ACTIONS[action], "problem": problem,
		"icon": "spells/sleep" if action == "wake" else action,
		"text": BattleTexts.ACTION_TEXTS[action], "targets": targets, "command": {"do": action},
	}


static func _create_option(
	battle: Battle, name: String, icon: String, text: String, command: Dictionary
) -> Dictionary:
	return {
		"name": name, "icon": icon, "text": text, "problem": battle.find_problem(command),
		"command": command,
	}


static func _describe_feature(feature: Dictionary) -> String:
	var effect: Dictionary = feature.effect
	return "%s %s em quem estiver a até %s m. %s, dificuldade %d, evita." % [
		effect.damage, Damage.NAMES[effect.type], Strike.to_meters(effect.radius),
		Attributes.NAMES[effect.save], effect.difficulty,
	]


static func _get_ids(combatants: Array[Combatant]) -> Array[String]:
	var ids: Array[String] = []
	for combatant in combatants:
		ids.append(combatant.id)
	return ids
