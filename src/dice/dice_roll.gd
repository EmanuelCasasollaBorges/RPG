class_name DiceRoll
extends RefCounted
## Resultado de uma rolagem, dado a dado. Não muda depois de criado.

var request: String:
	get:
		return _data.request
var character: String:
	get:
		return _data.character
var player: int:
	get:
		return _data.player
var purpose: String:
	get:
		return _data.purpose
## Expressão rolada, como "1d20+3".
var expression: String:
	get:
		return _data.expression
## Valor de cada dado, na ordem em que caiu.
var dice: Array:
	get:
		return _data.dice
## Posição dos dados que contam no total.
var kept: Array:
	get:
		return _data.kept
## Posição do dado que deu 1 e foi rolado de novo, ou -1.
var rerolled: int:
	get:
		return _data.rerolled
var modifier: int:
	get:
		return _data.modifier
var total: int:
	get:
		return _data.total

var _data: Dictionary


## `data` tem os mesmos campos do evento `dice_rolled`.
func _init(data: Dictionary) -> void:
	_data = PlainData.copy_read_only(data)


## Os mesmos dados do evento `dice_rolled`, somente leitura.
func to_dict() -> Dictionary:
	return _data
