class_name LoadedDice
extends DiceSource
## Dados viciados: saem os valores combinados, na ordem. Sem mais nenhum, repete o último.

## Um valor alto demais vira o máximo do dado, em vez de ser um erro do teste.
var is_clamped := false

var _values: Array[int] = []
## Quantos dados já foram rolados.
var count := 0


func _init(values: Array[int] = [10]) -> void:
	load_values(values)


func load_values(values: Array[int]) -> void:
	_values = values.duplicate()


func roll_die(sides: int) -> int:
	count += 1
	var value: int = _values[0] if _values.size() == 1 else _values.pop_front()
	if is_clamped:
		return clampi(value, 1, sides)
	assert(value >= 1 and value <= sides, "Um dado de %d faces não dá %d." % [sides, value])
	return value
