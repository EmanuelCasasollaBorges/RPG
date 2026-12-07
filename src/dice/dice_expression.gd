class_name DiceExpression
extends RefCounted
## Dados a rolar e um ajuste, como em "2d6+2".

## Faces dos dados que existem.
const SIDES: Array[int] = [4, 6, 8, 10, 12, 20, 100]
const MAX_COUNT := 100
const MAX_MODIFIER := 1000

static var _pattern := RegEx.create_from_string("^(\\d{0,4})d(\\d{1,4})([+-]\\d{1,5})?\\z")

var count: int
var sides: int
## Valor somado uma vez ao total, que pode ser negativo.
var modifier: int


func _init(dice_count: int, die_sides: int, total_modifier := 0) -> void:
	count = dice_count
	sides = die_sides
	modifier = total_modifier
	assert(find_problem(str(self)).is_empty(), "Dados inválidos: %s" % self)


## Lê uma expressão como "1d20+3", "2d6", "d8" ou "1d20-1", ou retorna `null` se ela não for válida.
static func parse(text: String) -> DiceExpression:
	if not find_problem(text).is_empty():
		return null
	var parts := _split(text)
	return DiceExpression.new(parts[0], parts[1], parts[2])


## Explica por que o texto não é uma expressão, ou retorna vazio se for.
static func find_problem(text: String) -> String:
	var parts := _split(text)
	if parts.is_empty():
		return "'%s' não é uma rolagem como 1d20+3" % text
	if parts[1] not in SIDES:
		return "não existe dado de %d faces" % parts[1]
	if parts[0] < 1 or parts[0] > MAX_COUNT:
		return "são de 1 a %d dados, e não %d" % [MAX_COUNT, parts[0]]
	if absi(parts[2]) > MAX_MODIFIER:
		return "o ajuste vai até %d" % MAX_MODIFIER
	return ""


## A mesma rolagem com o dobro de dados. O ajuste não muda.
func with_double_dice() -> DiceExpression:
	return DiceExpression.new(count * 2, sides, modifier)


func _to_string() -> String:
	return "%dd%d%s" % [count, sides, "%+d" % modifier if modifier != 0 else ""]


## Quantidade, faces e ajuste, ou vazio se o texto não tiver a forma de uma expressão.
static func _split(text: String) -> Array[int]:
	var found := _pattern.search(text.to_lower().replace(" ", ""))
	if found == null:
		return []
	var count_text := found.get_string(1)
	return [
		1 if count_text.is_empty() else count_text.to_int(),
		found.get_string(2).to_int(),
		found.get_string(3).to_int(),
	]
