class_name Inventory
extends RefCounted
## Uma mochila: itens em espaços, cada um com até `Item.stack` iguais.
##
## Toda operação confere antes e muda tudo de uma vez: ou acontece inteira, ou não acontece. Assim,
## nada se perde nem se repete, por mais que duas pessoas mexam juntas.
##
## Um espaço é um dicionário com `item`, o identificador, `count` e `charges`, os usos que restam.

var _stacks: Array[Dictionary] = []


## Cria um espaço com um item novo. `charges` só importa para um que já foi usado.
static func create_stack(item_id: String, count := 1, charges := -1) -> Dictionary:
	return {
		"item": item_id, "count": count,
		"charges": ItemCatalog.find(item_id).charges if charges < 0 else charges,
	}


func get_size() -> int:
	return _stacks.size()


func is_empty() -> bool:
	return _stacks.is_empty()


## Cópia do espaço, ou um dicionário vazio se não existir.
func peek(index: int) -> Dictionary:
	return _stacks[index].duplicate() if _has(index) else {}


func get_item(index: int) -> Item:
	return ItemCatalog.find(_stacks[index].item) if _has(index) else null


## Cópia de todos os espaços, na ordem.
func get_stacks() -> Array[Dictionary]:
	return _stacks.duplicate(true)


## Quantos há do item, em todos os espaços.
func count(item_id: String) -> int:
	var total := 0
	for stack in _stacks:
		if stack.item == item_id:
			total += stack.count
	return total


func has(item_id: String, amount := 1) -> bool:
	return count(item_id) >= amount


## Primeiro espaço com o item, ou -1.
func find(item_id: String) -> int:
	return _stacks.find_custom(func(stack: Dictionary) -> bool: return stack.item == item_id)


## Primeira ferramenta de um tipo de `D20Test`, ou -1.
func find_tool(tool: String) -> int:
	return _stacks.find_custom(
		func(stack: Dictionary) -> bool: return ItemCatalog.find(stack.item).tool == tool
	)


## Peso de tudo, em gramas.
func get_weight() -> int:
	var total := 0
	for stack in _stacks:
		total += ItemCatalog.find(stack.item).weight * stack.count
	return total


## Guarda itens, primeiro completando os espaços que já têm iguais.
func add(item_id: String, amount := 1, charges := -1) -> void:
	var item := ItemCatalog.find(item_id)
	assert(item != null and amount > 0, "Item ou quantidade inválida: %s" % item_id)
	for stack in _stacks:
		if stack.item == item_id and stack.count < item.stack:
			var moved := mini(item.stack - stack.count, amount)
			stack.count += moved
			amount -= moved
		if amount == 0:
			return
	while amount > 0:
		var moved := mini(item.stack, amount)
		_stacks.append(create_stack(item_id, moved, charges))
		amount -= moved


func add_stack(stack: Dictionary) -> void:
	add(stack.item, stack.count, stack.charges)


## Tira itens iguais, de quaisquer espaços. Se não houver tantos, não tira nenhum e retorna `false`.
func remove(item_id: String, amount := 1) -> bool:
	if amount < 1 or not has(item_id, amount):
		return false
	for index in range(_stacks.size() - 1, -1, -1):
		if _stacks[index].item == item_id and amount > 0:
			amount -= take(index, mini(_stacks[index].count, amount)).count
	return true


## Tira itens de um espaço e os devolve como um espaço novo. Retorna um dicionário vazio, sem mudar
## nada, se não houver tantos.
func take(index: int, amount := 1) -> Dictionary:
	if not _has(index) or amount < 1 or _stacks[index].count < amount:
		return {}
	var taken := _stacks[index].duplicate()
	taken.count = amount
	_stacks[index].count -= amount
	if _stacks[index].count == 0:
		_stacks.remove_at(index)
	return taken


## Gasta um uso do item do espaço, ou o próprio item, se ele não tiver usos contados.
func spend(index: int) -> bool:
	if not _has(index):
		return false
	if get_item(index).charges == 0:
		return not take(index).is_empty()
	_stacks[index].charges -= 1
	if _stacks[index].charges <= 0:
		_stacks.remove_at(index)
	return true


## Separa parte de um espaço em outro, logo depois dele.
func split(index: int, amount: int) -> bool:
	if not _has(index) or amount < 1 or amount >= _stacks[index].count:
		return false
	var part := _stacks[index].duplicate()
	part.count = amount
	_stacks[index].count -= amount
	_stacks.insert(index + 1, part)
	return true


## Leva um espaço para o lugar de outro. Iguais se juntam até encher; diferentes trocam de lugar.
func move(from: int, to: int) -> bool:
	if not _has(from) or not _has(to) or from == to:
		return false
	var item := get_item(to)
	if _stacks[from].item == item.id and _stacks[to].count < item.stack:
		var moved := mini(item.stack - _stacks[to].count, _stacks[from].count)
		_stacks[to].count += moved
		_stacks[from].count -= moved
		if _stacks[from].count == 0:
			_stacks.remove_at(from)
		return true
	var other := _stacks[to]
	_stacks[to] = _stacks[from]
	_stacks[from] = other
	return true


## Junta os iguais e ordena por categoria e nome.
func sort() -> void:
	var old := _stacks
	_stacks = []
	for stack in old:
		add_stack(stack)
	_stacks.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var first := ItemCatalog.find(a.item)
		var second := ItemCatalog.find(b.item)
		if first.category != second.category:
			return (
				ItemSchema.CATEGORIES.find(first.category)
				< ItemSchema.CATEGORIES.find(second.category)
			)
		if first.name != second.name:
			return first.name.naturalnocasecmp_to(second.name) < 0
		return a.count > b.count
	)


func clear() -> void:
	_stacks.clear()


## Só com dados simples, para o ponto de retorno e para o futuro salvamento.
func to_dict() -> Dictionary:
	return {"stacks": get_stacks()}


func load_dict(data: Dictionary) -> void:
	_stacks.clear()
	for stack: Dictionary in data.stacks:
		_stacks.append({
			"item": str(stack.item), "count": int(stack.count), "charges": int(stack.charges)
		})


func _has(index: int) -> bool:
	return index >= 0 and index < _stacks.size()
