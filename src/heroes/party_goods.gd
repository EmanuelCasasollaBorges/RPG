class_name PartyGoods
extends RefCounted
## Tudo o que o grupo carrega, e a única porta para mexer nisso fora de uma luta.
##
## Cada operação confere tudo antes e só então muda, de uma vez. Retorna o motivo da recusa, ou
## vazio se aconteceu. Quem pede diz também que item espera encontrar: se outra pessoa já o levou,
## nada muda.

## Algo mudou. `fact` tem `what` e os dados do que aconteceu.
signal changed(fact: Dictionary)

## Dono da bolsa comum: os itens de missão, as chaves e o tesouro ainda não dividido.
const GROUP := -1

const _GONE := "Isso não está mais aí."

var purse := Purse.new()
## Conta o peso, como nas regras. A campanha pode desligar.
var counts_weight := true

var _stash := Inventory.new()
var _get_party: Callable
## Distingue os dados de cada item usado.
var _use_count := 0


## `get_party` retorna os heróis do grupo, pela vaga.
func _init(get_party: Callable) -> void:
	_get_party = get_party


## Mochila de um herói ou a bolsa do grupo. Só para consultar.
func get_bag(owner: int) -> Inventory:
	return _stash if owner == GROUP else _get_hero(owner).pack


## Quantos há do item com o grupo inteiro, contando o que está em uso.
func count(item_id: String) -> int:
	var total := _stash.count(item_id)
	for hero: Hero in _get_party.call().values():
		total += hero.count_item(item_id)
	return total


## Quantos há de cada item com o grupo inteiro.
func count_all() -> Dictionary[String, int]:
	var counts: Dictionary[String, int] = {}
	var bags: Array[Inventory] = [_stash]
	for hero: Hero in _get_party.call().values():
		bags.append(hero.pack)
		for item in hero.sheet.equipment.get_items():
			counts[item.id] = counts.get(item.id, 0) + 1
	for bag in bags:
		for stack in bag.get_stacks():
			counts[stack.item] = counts.get(stack.item, 0) + stack.count
	return counts


## Gramas que ainda cabem. A bolsa do grupo é levada com a folga de todos.
func get_room(owner: int) -> int:
	if owner != GROUP:
		var hero := _get_hero(owner)
		return hero.get_capacity() - hero.get_load()
	var room := -_stash.get_weight()
	for hero: Hero in _get_party.call().values():
		room += hero.get_capacity() - hero.get_load()
	return room


## O que não pesa nada sempre cabe.
func can_carry(owner: int, item: Item, amount: int) -> bool:
	var weight := item.weight * amount
	return not counts_weight or weight == 0 or weight <= get_room(owner)


## Recebe uma recompensa, com `gold` e `items`. Sozinho, o herói já guarda o que couber; em grupo, os
## itens esperam a divisão na bolsa comum.
func receive(reward: Dictionary) -> void:
	purse.add(reward.gold * Purse.COPPER_PER_GOLD)
	for entry: Dictionary in reward.items:
		_stash.add(entry.id, entry.count)
		var party: Dictionary = _get_party.call()
		if party.size() == 1:
			give(GROUP, _stash.find(entry.id), entry.id, entry.count, party.keys()[0])


func find_give_problem(
	from: int, index: int, item_id: String, amount: int, to: int
) -> String:
	if not _is_there(from, index, item_id, amount):
		return _GONE
	if from == to:
		return "Já está aí."
	if to != GROUP and not _get_party.call().has(to):
		return "Essa pessoa não está no grupo."
	var item := ItemCatalog.find(item_id)
	if item.is_essential():
		return "É do grupo inteiro."
	# Entre um herói e a bolsa comum, o peso do grupo não muda.
	if to != GROUP and not can_carry(to, item, amount):
		return "%s não aguenta tanto peso." % _get_hero(to).sheet.character_name
	return ""


## Passa itens de um dono a outro, entre os heróis e a bolsa do grupo.
func give(from: int, index: int, item_id: String, amount: int, to: int) -> String:
	var problem := find_give_problem(from, index, item_id, amount, to)
	if problem.is_empty():
		get_bag(to).add_stack(get_bag(from).take(index, amount))
		changed.emit({
			"what": "given", "item": item_id, "count": amount, "player": from, "to": to
		})
	return problem


func find_discard_problem(owner: int, index: int, item_id: String, amount: int) -> String:
	if not _is_there(owner, index, item_id, amount):
		return _GONE
	return "Pode fazer falta na história." if ItemCatalog.find(item_id).is_essential() else ""


func discard(owner: int, index: int, item_id: String, amount: int) -> String:
	var problem := find_discard_problem(owner, index, item_id, amount)
	if problem.is_empty():
		get_bag(owner).take(index, amount)
		changed.emit({"what": "discarded", "item": item_id, "count": amount, "player": owner})
	return problem


## Separa parte de um espaço em outro.
func split(owner: int, index: int, item_id: String, amount: int) -> String:
	if not _is_there(owner, index, item_id, amount):
		return _GONE
	return "" if get_bag(owner).split(index, amount) else "Escolha menos do que há no espaço."


func sort(owner: int) -> void:
	get_bag(owner).sort()


func find_equip_problem(player: int, index: int, item_id: String, slot := "") -> String:
	if not _is_there(player, index, item_id, 1):
		return _GONE
	return _get_hero(player).find_equip_problem(ItemCatalog.find(item_id), slot)


## Equipa um item da mochila. O que ele substituir vai para o lugar dele. Sem `slot`, escolhe o
## melhor.
func equip(player: int, index: int, item_id: String, slot := "") -> String:
	var problem := find_equip_problem(player, index, item_id, slot)
	if problem.is_empty():
		_get_hero(player).equip(index, slot)
		changed.emit({"what": "equipped", "item": item_id, "player": player})
	return problem


func unequip(player: int, slot: String) -> String:
	var item := _get_hero(player).sheet.equipment.get_item(slot)
	if item == null:
		return _GONE
	_get_hero(player).unequip(slot)
	changed.emit({"what": "equipped", "item": item.id, "player": player})
	return ""


func find_use_problem(player: int, index: int, item_id: String, target: int) -> String:
	if not _is_there(player, index, item_id, 1):
		return _GONE
	if not _get_party.call().has(target):
		return "Essa pessoa não está no grupo."
	var item := ItemCatalog.find(item_id)
	var is_own: bool = item.light > 0 or item.use.get("target", "") == "self"
	if is_own and target != player:
		return "Só serve para quem usa."
	var problem := _get_hero(player).find_class_problem(item)
	if not problem.is_empty():
		return problem
	if item.light > 0:
		return "" if _get_hero(target).light.is_empty() else "Já leva uma luz."
	return ItemUse.find_problem(item, _get_hero(target).vitality)


## Usa um item da mochila em si ou em um companheiro. O que ele fez vai em `results`, como em
## `ItemUse.apply`.
func use(
	player: int, index: int, item_id: String, target: int, roller: DiceRoller
) -> String:
	var problem := find_use_problem(player, index, item_id, target)
	if not problem.is_empty():
		return problem
	var hero := _get_hero(player)
	_use_count += 1
	hero.pack.spend(index)
	var item := ItemCatalog.find(item_id)
	var results: Array[Dictionary] = []
	if item.light > 0:
		hero.carry_light(item_id, item.light, SpellSchema.HOUR)
		results.append({"effect": "light"})
	else:
		results = ItemUse.apply(
			item, _get_hero(target).vitality, roller, "item/%d" % _use_count,
			hero.sheet.character_name, player
		)
	changed.emit({
		"what": "used", "item": item_id, "player": player, "to": target, "results": results
	})
	return ""


## Tira itens do grupo, primeiro da bolsa comum, depois das mochilas. Só para a história, que os
## entrega a alguém. Retorna quantos tirou.
func remove(item_id: String, amount: int) -> int:
	var left := amount
	for owner: int in [GROUP] + _get_party.call().keys():
		var bag := get_bag(owner)
		var found := mini(bag.count(item_id), left)
		if found > 0 and bag.remove(item_id, found):
			left -= found
	return amount - left


## Quantas refeições o grupo leva, em todas as mochilas.
func count_food() -> int:
	var total := 0
	for owner: int in [GROUP] + _get_party.call().keys():
		for stack in get_bag(owner).get_stacks():
			if ItemCatalog.find(stack.item).category == ItemSchema.FOOD:
				total += stack.count
	return total


## Uma refeição: um alimento da própria mochila, da bolsa comum ou de um companheiro. Retorna o
## identificador, ou vazio se não houver comida.
func eat(player: int) -> String:
	var owners: Array = [player, GROUP] + _get_party.call().keys()
	for owner: int in owners:
		for stack in get_bag(owner).get_stacks():
			if ItemCatalog.find(stack.item).category == ItemSchema.FOOD:
				get_bag(owner).remove(stack.item)
				return stack.item
	return ""


## Só o que é do grupo. O de cada um está no `Hero`.
func to_dict() -> Dictionary:
	return {"purse": purse.to_dict(), "stash": _stash.to_dict(), "use_count": _use_count}


func load_dict(data: Dictionary) -> void:
	purse.load_dict(data.purse)
	_stash.load_dict(data.stash)
	_use_count = int(data.use_count)


func _is_there(owner: int, index: int, item_id: String, amount: int) -> bool:
	var stack := get_bag(owner).peek(index)
	return not stack.is_empty() and stack.item == item_id and amount > 0 and stack.count >= amount


func _get_hero(player: int) -> Hero:
	return _get_party.call()[player]
