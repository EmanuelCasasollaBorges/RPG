class_name Purse
extends RefCounted
## Dinheiro do grupo, guardado em peças de cobre. Nunca fica negativo.

const COPPER_PER_GOLD := 100

var copper: int:
	get:
		return _copper

var _copper := 0


func add(amount: int) -> void:
	assert(amount >= 0, "Para gastar, use `pay`.")
	_copper += amount


## Gasta, se houver o bastante. Senão, não gasta nada e retorna `false`.
func pay(amount: int) -> bool:
	if amount < 0 or amount > _copper:
		return false
	_copper -= amount
	return true


## Valor em peças de ouro, como "15 PO" ou "0,50 PO".
static func describe(amount: int) -> String:
	@warning_ignore("integer_division")
	var gold := amount / COPPER_PER_GOLD
	var rest := amount % COPPER_PER_GOLD
	return "%d PO" % gold if rest == 0 else "%d,%02d PO" % [gold, rest]


func to_dict() -> Dictionary:
	return {"copper": _copper}


func load_dict(data: Dictionary) -> void:
	_copper = int(data.copper)
