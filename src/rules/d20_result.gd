class_name D20Result
extends RefCounted
## Resultado de um d20, com tudo o que entrou na conta. Não muda depois de criado.

## Dificuldade de quem rola sem uma meta, como em uma disputa.
const NO_DIFFICULTY := -1

## Identifica o pedido. É o mesmo da rolagem em `DiceRoller`.
var id: String:
	get:
		return _data.id
var character: String:
	get:
		return _data.character
## Posição da vaga de quem rolou, ou -1.
var player: int:
	get:
		return _data.player
## O que foi rolado, como "Inteligência (Investigação)".
var title: String:
	get:
		return _data.title
## Cada modificador, com `reason` e `value`.
var modifiers: Array:
	get:
		return _data.modifiers
## Motivos de cada vantagem e desvantagem, inclusive das que se anularam.
var advantages: Array:
	get:
		return _data.advantages
var disadvantages: Array:
	get:
		return _data.disadvantages
var stance: D20Test.Stance:
	get:
		return _data.stance
## Valor de cada d20, na ordem em que caiu.
var dice: Array:
	get:
		return _data.dice
## Posição, em `dice`, do que vale.
var kept: int:
	get:
		return _data.kept
## Posição do dado que deu 1 e foi rolado de novo, ou -1.
var rerolled: int:
	get:
		return _data.rerolled
## O d20 que vale, sem modificadores.
var natural: int:
	get:
		return _data.dice[_data.kept]
var total: int:
	get:
		return _data.total
var difficulty: int:
	get:
		return _data.difficulty
## Verdadeiro se igualou ou superou a dificuldade.
var is_success: bool:
	get:
		return _data.is_success

var _data: Dictionary


func _init(data: Dictionary) -> void:
	_data = PlainData.copy_read_only(data)


## O mesmo ataque, se a defesa do alvo mudar depois do dado.
func against(new_difficulty: int) -> D20Result:
	return D20Result.new(_data.merged({
		"difficulty": new_difficulty,
		"is_success": natural == 20 or (natural != 1 and total >= new_difficulty),
	}, true))


## Os mesmos dados, simples e somente leitura.
func to_dict() -> Dictionary:
	return _data
