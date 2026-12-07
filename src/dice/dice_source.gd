class_name DiceSource
extends RefCounted
## De onde vem o acaso. Com uma semente, a sequência é sempre a mesma; os testes usam outra fonte, com
## os valores já escolhidos.

var _generator := RandomNumberGenerator.new()


func _init() -> void:
	# `randomize` usa o relógio: duas fontes criadas no mesmo instante dariam os mesmos valores.
	_generator.seed = Crypto.new().generate_random_bytes(8).decode_s64(0)


## Fonte que repete a mesma sequência a cada partida com a mesma semente.
static func from_seed(number: int) -> DiceSource:
	var source := DiceSource.new()
	source._generator.seed = number
	return source


## Valor de um dado, de 1 ao número de faces.
func roll_die(sides: int) -> int:
	return _generator.randi_range(1, sides)
