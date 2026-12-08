extends Node
## Autoload `PlayerRoster`: associa dispositivos e personagens aos jogadores.
##
## Na sala, a lista fica aberta: jogadores entram e saem. Ao retomar uma aventura, as vagas já têm
## heróis, e cada pessoa assume um. Depois, fica travada: ninguém sai, uma vaga cujo controle caiu
## espera outro controle, e a de quem não veio pode ser assumida a qualquer momento.

## Emitido sempre que uma vaga muda de ocupação, de dispositivo ou de personagem.
signal slots_changed

enum _Mode { OPEN, SEATING, LOCKED }

const MAX_PLAYERS := 4

var _slots: Array[PlayerSlot] = []
var _mode := _Mode.OPEN


func _init() -> void:
	_create_slots()


func _ready() -> void:
	Input.joy_connection_changed.connect(_on_joy_connection_changed)


## Esvazia todas as vagas e passa a aceitar jogadores.
func reset() -> void:
	_mode = _Mode.OPEN
	_create_slots()
	slots_changed.emit()


## Volta a aceitar jogadores, mantendo os atuais, que escolherão o personagem de novo.
func open() -> void:
	_mode = _Mode.OPEN
	for slot in _slots:
		slot.sheet = null
		slot.is_absent = false
		slot.is_occupied = slot.has_controller()
	slots_changed.emit()


## Põe nas vagas os heróis de uma aventura gravada, todos sem ninguém, para cada pessoa assumir o seu.
func seat(sheets: Dictionary[int, CharacterSheet]) -> void:
	_mode = _Mode.SEATING
	_create_slots()
	for player in sheets:
		_slots[player].is_occupied = true
		_slots[player].is_absent = true
		_slots[player].sheet = sheets[player]
	slots_changed.emit()


## Fixa os jogadores atuais. Se ninguém ficou com o teclado, ele acompanha o primeiro que veio.
func lock() -> void:
	if _mode == _Mode.SEATING and find_by_device(InputDevice.KEYBOARD) == null:
		_give_keyboard(get_present_slots()[0])
	_mode = _Mode.LOCKED


func get_slots() -> Array[PlayerSlot]:
	return _slots


func get_occupied_slots() -> Array[PlayerSlot]:
	return _slots.filter(func(slot: PlayerSlot) -> bool: return slot.is_occupied)


## Vagas de quem veio jogar, mesmo que o controle tenha caído.
func get_present_slots() -> Array[PlayerSlot]:
	return _slots.filter(
		func(slot: PlayerSlot) -> bool: return slot.is_occupied and not slot.is_absent
	)


## Quem decide pelo herói da vaga: o dono ou, se ele não veio, o primeiro que veio.
func get_commander(player: int) -> PlayerSlot:
	var slot := _slots[player]
	return get_present_slots()[0] if slot.is_absent else slot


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
	var slot := _find_slot_for(device_id)
	if slot == null:
		return false
	_occupy(slot, device_id)
	slots_changed.emit()
	return true


## Passa quem está escolhendo para o próximo herói sem ninguém. Retorna `false` se não houver outro ou
## se a aventura já continuou.
func change_seat(device_id: int, step: int) -> bool:
	var slot := find_by_device(device_id)
	if _mode != _Mode.SEATING or slot == null:
		return false
	for distance in range(1, MAX_PLAYERS):
		var other := _slots[posmod(slot.index + step * distance, MAX_PLAYERS)]
		if other.is_absent:
			slot.device_id = InputDevice.NONE
			slot.is_absent = true
			_occupy(other, device_id)
			slots_changed.emit()
			return true
	return false


## Desfaz a associação do dispositivo. Com a lista travada, o jogador continua nela.
func release(device_id: int) -> void:
	var slot := find_by_device(device_id)
	if slot == null:
		return
	slot.device_id = InputDevice.NONE
	slot.is_occupied = _mode != _Mode.OPEN
	slot.is_absent = _mode == _Mode.SEATING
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


func _occupy(slot: PlayerSlot, device_id: int) -> void:
	slot.is_occupied = true
	slot.is_absent = false
	slot.device_id = device_id
	if device_id == InputDevice.KEYBOARD:
		_give_keyboard(slot)


func _give_keyboard(owner_slot: PlayerSlot) -> void:
	for slot in _slots:
		slot.has_keyboard = slot == owner_slot


## Vaga que o dispositivo pode assumir, ou `null`. Depois que a aventura começa, quem perdeu o controle
## vem antes de quem não veio, e o teclado só serve à vaga dele.
func _find_slot_for(device_id: int) -> PlayerSlot:
	var is_keyboard := device_id == InputDevice.KEYBOARD
	var free := _slots.filter(func(slot: PlayerSlot) -> bool:
		if _mode == _Mode.OPEN:
			return not slot.is_occupied
		if _mode == _Mode.LOCKED and is_keyboard and not slot.accepts_keyboard():
			return false
		return slot.is_missing_controller()
	)
	if free.is_empty():
		return null
	if _mode == _Mode.OPEN and is_keyboard:
		return _make_room_for_keyboard(free[0])
	for slot: PlayerSlot in free:
		if not slot.is_absent:
			return slot
	return free[0]


## Na sala, o teclado só serve à vaga 1. Se um controle estiver nela, ele passa para a vaga livre.
func _make_room_for_keyboard(free: PlayerSlot) -> PlayerSlot:
	var first := _slots[0]
	if free != first:
		_occupy(free, first.device_id)
	return first


func _create_slots() -> void:
	_slots.clear()
	for index in MAX_PLAYERS:
		_slots.append(PlayerSlot.new(index))


func _on_joy_connection_changed(device_id: int, connected: bool) -> void:
	if not connected:
		release(device_id)
