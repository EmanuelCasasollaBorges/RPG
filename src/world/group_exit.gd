class_name GroupExit
extends Node
## Reúne o grupo em uma saída antes da troca de mapa.
##
## Um jogador chama os outros ao usar uma porta ou pisar em uma saída. A viagem só acontece
## quando todos os que têm controle estão perto; se quem chamou se afastar, o pedido é
## cancelado. Só uma saída é atendida de cada vez: vale a primeira.

## Quem ainda falta chegar mudou. Vazio quando ninguém está esperando.
signal missing_changed(missing: Array[PlayerSlot])
## Todos chegaram. `place` tem `map` e `entry`.
signal gathered(place: Dictionary)

## Distância até a saída em que um personagem conta como presente.
const _RADIUS := 130.0

var _party: Party
var _caller: PlayerCharacter
var _position := Vector2.ZERO
var _place: Dictionary = {}
var _missing: Array[PlayerSlot] = []


func setup(party: Party) -> void:
	_party = party


## Um jogador quer sair por um ponto do mapa.
func request(place: Dictionary, position: Vector2, player: int) -> void:
	if is_waiting():
		return
	for character in _party.get_characters():
		if character.slot.index == player:
			_caller = character
	_place = place
	_position = position


func is_waiting() -> bool:
	return not _place.is_empty()


func cancel() -> void:
	_place = {}
	_set_missing([])


func _physics_process(_delta: float) -> void:
	# Com uma janela aberta, ninguém consegue chegar nem desistir.
	if not is_waiting() or _party.is_frozen:
		return
	if not _is_near(_caller):
		cancel()
		return
	var missing: Array[PlayerSlot] = []
	for character in _party.get_characters():
		if not _is_near(character) and not character.slot.is_missing_controller():
			missing.append(character.slot)
	if missing.is_empty():
		var place := _place
		cancel()
		gathered.emit(place)
	else:
		_set_missing(missing)


func _is_near(character: PlayerCharacter) -> bool:
	return character.global_position.distance_to(_position) <= _RADIUS


func _set_missing(missing: Array[PlayerSlot]) -> void:
	if _missing != missing:
		_missing = missing
		missing_changed.emit(missing)
