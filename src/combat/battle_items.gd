class_name BattleItems
## Itens usados durante a luta: poções, curativos e frascos que se jogam.

const EXTINGUISH_NAME := "Apagar o fogo"


## Itens da mochila que servem em uma luta, sem repetir.
static func list_usable(actor: Combatant) -> Array[Item]:
	var items: Array[Item] = []
	if actor.pack == null:
		return items
	for stack in actor.pack.get_stacks():
		var item := ItemCatalog.find(stack.item)
		if item not in items and not (item.use.is_empty() and item.splash.is_empty()):
			items.append(item)
	return items


## Quem pode receber o item: um inimigo à vista ou um companheiro ao lado.
static func list_targets(battle: Battle, actor: Combatant, item: Item) -> Array[Combatant]:
	if not item.splash.is_empty():
		return battle.get_opponents(actor).filter(
			func(enemy: Combatant) -> bool: return not enemy.is_hidden
		)
	return battle.get_present().filter(func(other: Combatant) -> bool:
		if actor.is_against(other) or (item.use.target == "self" and other != actor):
			return false
		return battle.get_distance(actor, other) <= BattleAttacks.NEAR
	)


static func find_problem(battle: Battle, actor: Combatant, command: Dictionary) -> String:
	var item := ItemCatalog.find(command.get("item", ""))
	if actor.pack == null or item == null or not actor.pack.has(item.id):
		return "Não há isso na mochila."
	if not item.classes.is_empty() and actor.sheet.character_class.id not in item.classes:
		return "A sua classe não sabe usar isso."
	if item.use.is_empty() and item.splash.is_empty():
		return "Não serve na luta."
	if command.get("bonus", false) and not allows_bonus(actor, item):
		return "Nada permite fazer isso com a ação bônus."
	if _takes_bonus(item, command):
		if not actor.has_bonus_action:
			return "Já usou a ação bônus deste turno."
	elif not actor.has_action:
		return "Já usou a ação deste turno."
	var target := battle.find(command.get("target", ""))
	if target == null or not target.is_present():
		return "Escolha quem recebe."
	if not item.splash.is_empty():
		if not actor.is_against(target):
			return "Isso se joga em um inimigo."
		return BattleAttacks.find_problem(
			battle, actor, Strike.from_splash(actor.sheet, item), target
		)
	if target not in list_targets(battle, actor, item):
		return "É preciso estar ao lado."
	return ItemUse.find_problem(item, target.vitality)


## Mãos Rápidas usa um item comum com a ação bônus. Beber uma poção não é usar um objeto.
static func allows_bonus(actor: Combatant, item: Item) -> bool:
	return actor.has_talent("fast_hands") and item.category != ItemSchema.POTION


static func run(battle: Battle, actor: Combatant, command: Dictionary) -> void:
	var item := ItemCatalog.find(command.item)
	var target := battle.find(command.target)
	if _takes_bonus(item, command):
		actor.has_bonus_action = false
	else:
		actor.has_action = false
	actor.pack.spend(actor.pack.find(item.id))
	battle.tell("item_used", {
		"combatant": actor.id, "target": target.id, "item": item.id, "name": item.name
	})
	if not item.splash.is_empty():
		await BattleAttacks.resolve(battle, actor, Strike.from_splash(actor.sheet, item), target)
		return
	var results := ItemUse.apply(
		item, target.vitality, battle.roller, battle.create_roll_id(), actor.name, actor.player
	)
	for result in results:
		_tell(battle, actor, target, result)


static func _takes_bonus(item: Item, command: Dictionary) -> bool:
	return command.get("bonus", false) or item.use.get("time", "") == "bonus"


static func _tell(
	battle: Battle, actor: Combatant, target: Combatant, result: Dictionary
) -> void:
	match result.effect:
		"heal":
			battle.tell("healed", {
				"combatant": target.id, "source": actor.id, "amount": result.amount,
				"hit_points": target.vitality.hit_points, "woke_up": result.woke_up,
			})
		"temporary":
			battle.tell("protected", {
				"combatant": target.id, "amount": result.amount,
				"hit_points": target.vitality.hit_points,
			})
		"cure":
			BattleEffects.forget(battle, target, result.condition)
			battle.tell("condition_removed", {
				"combatant": target.id, "condition": result.condition
			})
		"stabilize":
			battle.tell("stabilized", {"combatant": target.id})
		"ward":
			battle.tell("warded", {"combatant": target.id, "threat": result.threat})
