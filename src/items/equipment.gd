class_name Equipment
extends RefCounted
## O que alguém tem nas mãos e veste. Um item aqui já saiu da mochila.
##
## Só confere o que depende dos próprios itens, como as mãos livres. Quem pode usar cada um é
## assunto do herói.

const MAIN_HAND := "main_hand"
const OFF_HAND := "off_hand"
const ARMOR := "armor"
const CLOAK := "cloak"
const AMULET := "amulet"
const LEFT_RING := "left_ring"
const RIGHT_RING := "right_ring"
const HANDS := "hands"
const BOOTS := "boots"

const SLOTS: Array[String] = [
	MAIN_HAND, OFF_HAND, ARMOR, CLOAK, AMULET, LEFT_RING, RIGHT_RING, HANDS, BOOTS,
]
const SLOT_NAMES: Dictionary[String, String] = {
	MAIN_HAND: "Mão principal", OFF_HAND: "Outra mão", ARMOR: "Armadura", CLOAK: "Manto",
	AMULET: "Amuleto", LEFT_RING: "Anel", RIGHT_RING: "Anel", HANDS: "Luvas", BOOTS: "Botas",
}
## Itens em sintonia ao mesmo tempo (SRD, p. 206).
const MAX_ATTUNED := 3

## Cada item vestido, como um espaço de `Inventory` com um só.
var _worn: Dictionary[String, Dictionary] = {}


## Equipamento com itens novos. `items` é o identificador de cada um, pelo lugar.
static func create(items: Dictionary) -> Equipment:
	var equipment := Equipment.new()
	for slot: String in items:
		equipment.put(slot, Inventory.create_stack(items[slot]))
	return equipment


## Item no lugar, ou `null`.
func get_item(slot: String) -> Item:
	return ItemCatalog.find(_worn[slot].item) if _worn.has(slot) else null


## Cópia do espaço do item no lugar, ou um dicionário vazio.
func peek(slot: String) -> Dictionary:
	return _worn[slot].duplicate() if _worn.has(slot) else {}


func get_items() -> Array[Item]:
	var items: Array[Item] = []
	for slot in _worn:
		items.append(get_item(slot))
	return items


func has_shield() -> bool:
	return _worn.has(OFF_HAND) and not get_item(OFF_HAND).shield.is_empty()


## Lugares em que o item cabe, do preferido ao outro. Vazio, se não for de equipar.
static func list_slots(item: Item) -> Array[String]:
	if not item.armor.is_empty():
		return [ARMOR]
	if not item.shield.is_empty():
		return [OFF_HAND]
	if not item.weapon.is_empty():
		# Na outra mão, só o que serve para lutar com duas armas.
		if item.weapon.light and not item.is_ranged_weapon():
			return [MAIN_HAND, OFF_HAND]
		return [MAIN_HAND]
	if item.wear.is_empty():
		return []
	if item.wear.slot == "ring":
		return [LEFT_RING, RIGHT_RING]
	return [item.wear.slot]


## Lugar em que o item deve entrar: o livre, ou o preferido.
func choose_slot(item: Item) -> String:
	var slots := list_slots(item)
	for slot in slots:
		if not _worn.has(slot) and not (slot == OFF_HAND and _is_holding_two_handed()):
			return slot
	return "" if slots.is_empty() else slots[0]


## Explica por que o item não cabe no lugar, ou retorna vazio se couber.
func find_problem(item: Item, slot: String) -> String:
	if slot not in list_slots(item):
		return "Não serve aí."
	var is_replacing: bool = _worn.has(slot) and get_item(slot).wear.get("attunement", false)
	if item.wear.get("attunement", false) and not is_replacing and count_attuned() >= MAX_ATTUNED:
		return "Já está em sintonia com %d itens." % MAX_ATTUNED
	return ""


func count_attuned() -> int:
	return get_items().filter(
		func(item: Item) -> bool: return item.wear.get("attunement", false)
	).size()


## Equipa um item e retorna os que precisaram sair, como espaços de `Inventory`: o que estava no
## lugar e, com uma arma de duas mãos, o da outra mão.
func put(slot: String, stack: Dictionary) -> Array[Dictionary]:
	var removed: Array[Dictionary] = []
	var slots: Array[String] = [slot]
	if slot == MAIN_HAND and ItemCatalog.find(stack.item).is_two_handed():
		slots.append(OFF_HAND)
	elif slot == OFF_HAND and _is_holding_two_handed():
		slots.append(MAIN_HAND)
	for other in slots:
		if _worn.has(other):
			removed.append(take(other))
	_worn[slot] = stack.duplicate()
	return removed


## Tira o item do lugar. Retorna um dicionário vazio se não houver nenhum.
func take(slot: String) -> Dictionary:
	var stack := peek(slot)
	_worn.erase(slot)
	return stack


func get_weight() -> int:
	return get_items().reduce(
		func(total: int, item: Item) -> int: return total + item.weight, 0
	)


## Soma de um dos bônus de `ItemSchema` entre o que se veste: `armor_class`, `saves` ou `checks`.
func get_bonus(kind: String) -> int:
	return get_items().reduce(
		func(total: int, item: Item) -> int: return total + item.wear.get(kind, 0), 0
	)


## Valor que os itens dão ao atributo, ou 0 se nenhum der.
func get_attribute(attribute: String) -> int:
	return get_items().reduce(func(best: int, item: Item) -> int:
		return maxi(best, item.wear.get("attributes", {}).get(attribute, 0))
	, 0)


## Nome de quem dá vantagem na perícia, ou vazio.
func find_advantage(skill: String) -> String:
	for item in get_items():
		if skill in item.wear.get("advantages", []):
			return item.name
	return ""


## Tudo o que os itens dão de uma lista do `ItemSchema`, como `resistances`.
func list_all(kind: String) -> Array[String]:
	var values: Array[String] = []
	for item in get_items():
		values.append_array(item.wear.get(kind, []))
	return values


func create_copy() -> Equipment:
	var copy := Equipment.new()
	copy._worn = _worn.duplicate(true)
	return copy


## Só com dados simples, para o ponto de retorno e para o futuro salvamento.
func to_dict() -> Dictionary:
	return _worn.duplicate(true)


func load_dict(data: Dictionary) -> void:
	_worn.clear()
	for slot: String in data:
		var stack: Dictionary = data[slot]
		_worn[slot] = {"item": str(stack.item), "count": 1, "charges": int(stack.charges)}


func _is_holding_two_handed() -> bool:
	return _worn.has(MAIN_HAND) and get_item(MAIN_HAND).is_two_handed()
