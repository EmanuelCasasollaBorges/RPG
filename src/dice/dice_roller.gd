class_name DiceRoller
extends RefCounted
## Rola os dados, guarda o histórico e publica cada resultado. Não conhece regras nem interface.

## Rolagens que vão para o salvamento, da mais nova para trás.
const _MAX_SAVED := 200

var source: DiceSource

var _history: Array[DiceRoll] = []
var _by_request: Dictionary[String, DiceRoll] = {}


func _init(dice_source := DiceSource.new()) -> void:
	source = dice_source


## Atende um pedido. Se ele já foi atendido, devolve o mesmo resultado, sem rolar nem publicar nada:
## apertar o botão duas vezes não dá uma segunda chance.
func roll(request: DiceRequest) -> DiceRoll:
	if _by_request.has(request.id):
		return _by_request[request.id]
	var expression := request.expression
	var dice: Array[int] = []
	for _die in expression.count:
		dice.append(source.roll_die(expression.sides))
	var rerolled := dice.find(1) if request.rerolls_one else -1
	if rerolled >= 0:
		dice[rerolled] = source.roll_die(expression.sides)
	for index in dice.size():
		if dice[index] <= request.rerolls_up_to:
			dice[index] = source.roll_die(expression.sides)

	var kept := _choose_kept(dice, request.keep)
	var total := expression.modifier
	for index in kept:
		total += dice[index]
	var result := DiceRoll.new({
		"request": request.id,
		"character": request.character,
		"player": request.player,
		"purpose": request.purpose,
		"expression": str(expression),
		"dice": dice,
		"kept": kept,
		"rerolled": rerolled,
		"modifier": expression.modifier,
		"total": total,
	})
	_by_request[request.id] = result
	_history.append(result)
	GameEvents.publish(GameEvent.DICE_ROLLED, result.to_dict())
	return result


func has_rolled(request_id: String) -> bool:
	return _by_request.has(request_id)


## Todas as rolagens, da mais antiga para a mais nova.
func get_history() -> Array[DiceRoll]:
	return _history.duplicate()


## As últimas rolagens, como no evento `dice_rolled`.
func to_list() -> Array[Dictionary]:
	var rolls: Array[Dictionary] = []
	for result in _history.slice(-_MAX_SAVED):
		rolls.append(result.to_dict())
	return rolls


## Recupera o histórico. Só para consulta: um pedido novo sempre rola de novo.
func load_list(rolls: Array) -> void:
	_history.clear()
	_by_request.clear()
	for data: Dictionary in rolls:
		_history.append(DiceRoll.new(data))


## Posições dos dados que contam. Entre iguais, vale o primeiro.
func _choose_kept(dice: Array[int], keep: DiceRequest.Keep) -> Array[int]:
	var positions: Array[int] = []
	match keep:
		DiceRequest.Keep.ALL:
			positions.assign(range(dice.size()))
		DiceRequest.Keep.HIGHEST:
			positions.append(dice.find(dice.max()))
		DiceRequest.Keep.LOWEST:
			positions.append(dice.find(dice.min()))
	return positions
