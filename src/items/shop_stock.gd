class_name ShopStock
extends RefCounted
## O que resta em uma loja. Começa com o que a campanha escreveu e só muda por compras, vendas e
## reposições.

const UNLIMITED := -1

## Quantidade de cada item, ou `UNLIMITED`.
var _counts: Dictionary[String, int] = {}


## `goods` são os da loja na campanha.
func _init(goods: Array) -> void:
	fill(goods)


## Volta às quantidades da campanha. O que os jogadores venderam continua à venda.
func fill(goods: Array) -> void:
	for good: Dictionary in goods:
		_counts[good.item] = UNLIMITED if good.count == 0 else good.count


func list_items() -> Array[String]:
	return _counts.keys().filter(func(item_id: String) -> bool: return count(item_id) != 0)


## Quantos restam, ou `UNLIMITED`.
func count(item_id: String) -> int:
	return _counts.get(item_id, 0)


func has(item_id: String, amount := 1) -> bool:
	var left := count(item_id)
	return left == UNLIMITED or left >= amount


func take(item_id: String, amount: int) -> bool:
	if amount < 1 or not has(item_id, amount):
		return false
	if _counts[item_id] != UNLIMITED:
		_counts[item_id] -= amount
	return true


func put(item_id: String, amount: int) -> void:
	if count(item_id) != UNLIMITED:
		_counts[item_id] = count(item_id) + amount


func to_dict() -> Dictionary:
	return {"counts": _counts.duplicate()}


func load_dict(data: Dictionary) -> void:
	_counts.clear()
	for item_id: String in data.counts:
		_counts[item_id] = int(data.counts[item_id])
