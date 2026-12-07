extends Node
## Autoload `PlayerRoster`: associa dispositivos e personagens aos jogadores.
##
## Na sala, a lista fica aberta: jogadores entram e saem. Depois dela, fica travada:
## ninguém entra ou sai, e uma vaga cujo controle caiu espera outro controle.

## Emitido sempre que uma vaga muda de ocupação, de dispositivo ou de personagem.
signal slots_changed

const MAX_PLAYERS := 4

var _slots: Array[PlayerSlot] = []
var _is_locked := false


func _init() -> void:
	_create_slots()


func _ready() -> void:
	Input.joy_connection_changed.connect(_on_joy_connection_changed)


## Esvazia todas as vagas e passa a aceitar jogadores.
func reset() -> void:
	_is_locked = false
	_create_slots()
	slots_changed.emit()


## Volta a aceitar jogadores, mantendo os atuais, que escolherão o personagem de novo.
func open() -> void:
	_is_locked = false
	for slot in _slots:
		slot.sheet = null
		slot.is_occupied = slot.has_controller()
	slots_changed.emit()


## Fixa os jogadores atuais.
func lock() -> void:
	_is_locked = true


func get_slots() -> Array[PlayerSlot]:
	return _slots


func get_occupied_slots() -> Array[PlayerSlot]:
	return _slots.filter(func(slot: PlayerSlot) -> bool: return slot.is_occupied)


## Verdadeiro se há jogadores e todos já escolheram um personagem.
func is_everyone_ready() -> bool:
	var occupied := get_occupied_slots()
	return (
		not occupied.is_empty()
		and occupied.all(func(slot: PlayerSlot) -> bool: return slot.sheet != null)
	)


## Vaga associada ao dispositivo, ou `null` se ele estiver livre.
func find_by_device(device_id: int) -> PlayerSlot:
	for slot in _slots:
		if slot.has_controller() and slot.device_id == device_id:
			return slot
	return null


## Vaga que obedece ao dispositivo, ou `null`. Difere de `find_by_device` no teclado, que
## comanda o jogador 1 mesmo quando ele entrou com um controle.
func find_commanded_by(device_id: int) -> PlayerSlot:
	if device_id != InputDevice.KEYBOARD:
		return find_by_device(device_id)
	for slot in get_occupied_slots():
		if slot.accepts_keyboard():
			return slot
	return null


## Vaga que deve executar um comando de menu, ou `null` se o comando não for de ninguém.
## Confirmar em um dispositivo livre assume uma vaga sem controle e não faz mais nada.
func find_commanded_slot(device_id: int, is_confirming: bool) -> PlayerSlot:
	var slot := find_commanded_by(device_id)
	if slot != null and not slot.is_missing_controller():
		return slot
	if is_confirming:
		claim(device_id)
	return null


## Nomes do botão do comando nos dispositivos dos jogadores, sem repetir, como "Enter ou A".
func get_button_names(command: MenuInput.Command) -> String:
	var names: Array[String] = []
	for slot in get_occupied_slots():
		var button := InputDevice.get_button_name(slot.device_id, command)
		if slot.has_controller() and button not in names:
			names.append(button)
	return " ou ".join(names)


## Associa um dispositivo livre a uma vaga.
## Retorna `false` se ele já tem vaga ou se não há vaga para ele.
func claim(device_id: int) -> bool:
	if find_by_device(device_id) != null:
		return false
	var slot := _find_available_slot()
	if device_id == InputDevice.KEYBOARD:
		slot = _make_room_for_keyboard(slot)
	if slot == null:
		return false
	slot.is_occupied = true
	slot.device_id = device_id
	slots_changed.emit()
	return true


## Desfaz a associação do dispositivo. Com a lista travada, o jogador continua nela.
func release(device_id: int) -> void:
	var slot := find_by_device(device_id)
	if slot == null:
		return
	slot.device_id = InputDevice.NONE
	slot.is_occupied = _is_locked
	slots_changed.emit()


## Define o personagem da vaga, ou o remove com `null`.
## Retorna `false` se outro jogador já estiver com ele.
func choose_sheet(slot: PlayerSlot, sheet: CharacterSheet) -> bool:
	if sheet != null and is_sheet_taken(sheet, slot):
		return false
	slot.sheet = sheet
	slots_changed.emit()
	return true


## Verdadeiro se um jogador diferente de `slot` estiver com o personagem.
func is_sheet_taken(sheet: CharacterSheet, slot: PlayerSlot) -> bool:
	return _slots.any(
		func(other: PlayerSlot) -> bool:
			return other != slot and other.sheet != null and other.sheet.id == sheet.id
	)


func _find_available_slot() -> PlayerSlot:
	for slot in _slots:
		var is_available := slot.is_missing_controller() if _is_locked else not slot.is_occupied
		if is_available:
			return slot
	return null


## O teclado só serve à vaga 1. Na sala, se um controle estiver nela, ele passa para a
## vaga livre. Retorna `null` se não for possível.
func _make_room_for_keyboard(available: PlayerSlot) -> PlayerSlot:
	if available == null or available.accepts_keyboard():
		return available
	if _is_locked:
		return null
	var first := _slots[0]
	available.is_occupied = true
	available.device_id = first.device_id
	return first


func _create_slots() -> void:
	_slots.clear()
	for index in MAX_PLAYERS:
		_slots.append(PlayerSlot.new(index))


func _on_joy_connection_changed(device_id: int, connected: bool) -> void:
	if not connected:
		release(device_id)
