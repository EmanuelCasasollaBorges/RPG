class_name MenuInput
extends Node
## Converte eventos de controles e teclado em comandos de menu, por dispositivo.
##
## Permite que várias pessoas naveguem ao mesmo tempo, o que o foco do Godot não faz.
## Manter uma direção apertada repete o comando.

signal command_issued(device_id: int, command: Command)

enum Command {
	NONE, UP, DOWN, LEFT, RIGHT, CONFIRM, BACK, START, JOURNAL, INVENTORY, PREVIOUS, NEXT, MAP
}

const _BUTTON_COMMANDS: Dictionary[JoyButton, Command] = {
	Gamepad.CONFIRM_BUTTON: Command.CONFIRM, Gamepad.BACK_BUTTON: Command.BACK,
	Gamepad.START_BUTTON: Command.START, Gamepad.JOURNAL_BUTTON: Command.JOURNAL,
	Gamepad.INVENTORY_BUTTON: Command.INVENTORY, Gamepad.PREVIOUS_BUTTON: Command.PREVIOUS,
	Gamepad.NEXT_BUTTON: Command.NEXT, Gamepad.MAP_BUTTON: Command.MAP,
}
const _REPEAT_DELAY := 0.4
const _REPEAT_INTERVAL := 0.1
## Inclinação do analógico que conta como uma direção e a que a desfaz. A diferença
## evita comandos repetidos quando o analógico oscila perto do limite.
const _STICK_PRESS := 0.6
const _STICK_RELEASE := 0.35
## Quantidade de controles que o Godot reconhece.
const _MAX_GAMEPADS := 16

## Enquanto verdadeiro, o teclado serve para digitar: só Enter e Esc viram comandos.
var is_typing := false

## Direção mantida por cada controle e o tempo até a próxima repetição.
var _held_commands: Dictionary[int, Command] = {}
var _repeat_times: Dictionary[int, float] = {}
## Verdadeiro até uma tecla ser apertada de novo, depois de `set_active`.
var _ignores_key_echo := false


func _input(event: InputEvent) -> void:
	if event is InputEventJoypadButton or event is InputEventJoypadMotion:
		# Marcado antes de emitir: o comando pode trocar de tela e remover este nó.
		get_viewport().set_input_as_handled()
		_read_gamepad(event)
	elif event is InputEventKey:
		var command := _get_key_command(event)
		if command != Command.NONE:
			get_viewport().set_input_as_handled()
			command_issued.emit(InputDevice.KEYBOARD, command)


func _process(delta: float) -> void:
	for device_id: int in _held_commands.keys():
		# Um controle desconectado solta a direção sem enviar evento.
		if Gamepad.get_move_vector(device_id).length() <= _STICK_RELEASE:
			_release_direction(device_id)
			continue
		_repeat_times[device_id] -= delta
		if _repeat_times[device_id] <= 0.0:
			_repeat_times[device_id] = _REPEAT_INTERVAL
			command_issued.emit(device_id, _held_commands[device_id])


## Liga ou desliga os comandos. Ao ligar, uma direção já mantida, que movia o personagem,
## não vira comando até ser solta.
func set_active(is_active: bool) -> void:
	process_mode = PROCESS_MODE_INHERIT if is_active else PROCESS_MODE_DISABLED
	_held_commands.clear()
	_repeat_times.clear()
	if not is_active:
		return
	_ignores_key_echo = true
	for device_id in _MAX_GAMEPADS:
		var direction := _get_direction(Gamepad.get_move_vector(device_id))
		if direction != Command.NONE:
			_held_commands[device_id] = direction
			_repeat_times[device_id] = INF


func _read_gamepad(event: InputEvent) -> void:
	for button in _BUTTON_COMMANDS:
		if Gamepad.is_button_press(event, button):
			command_issued.emit(event.device, _BUTTON_COMMANDS[button])
			return
	_update_held_direction(event.device)


func _update_held_direction(device_id: int) -> void:
	var previous: Command = _held_commands.get(device_id, Command.NONE)
	var move := Gamepad.get_move_vector(device_id)
	var current := _get_direction(move)
	var is_wobbling := move.length() < _STICK_PRESS and move.length() > _STICK_RELEASE
	if is_wobbling or current == previous:
		return

	if current == Command.NONE:
		_release_direction(device_id)
	else:
		_held_commands[device_id] = current
		_repeat_times[device_id] = _REPEAT_DELAY
		command_issued.emit(device_id, current)


func _release_direction(device_id: int) -> void:
	_held_commands.erase(device_id)
	_repeat_times.erase(device_id)


func _get_direction(move: Vector2) -> Command:
	if move.length() <= _STICK_RELEASE:
		return Command.NONE
	if absf(move.x) > absf(move.y):
		return Command.RIGHT if move.x > 0.0 else Command.LEFT
	return Command.DOWN if move.y > 0.0 else Command.UP


func _get_key_command(event: InputEventKey) -> Command:
	if not event.pressed or (event.echo and _ignores_key_echo):
		return Command.NONE
	_ignores_key_echo = false
	var key := event.physical_keycode
	if not event.echo:
		if key in Keyboard.ENTER_KEYS:
			return Command.START if is_typing else Command.CONFIRM
		if key == KEY_ESCAPE:
			return Command.BACK
		if key == KEY_SPACE and not is_typing:
			return Command.CONFIRM
	if is_typing:
		return Command.NONE
	if not event.echo:
		if key in Keyboard.JOURNAL_KEYS:
			return Command.JOURNAL
		if key in Keyboard.INVENTORY_KEYS:
			return Command.INVENTORY
		if key in Keyboard.MAP_KEYS:
			return Command.MAP
		if key in Keyboard.PREVIOUS_KEYS:
			return Command.PREVIOUS
		if key in Keyboard.NEXT_KEYS:
			return Command.NEXT
	if key in Keyboard.UP_KEYS:
		return Command.UP
	if key in Keyboard.DOWN_KEYS:
		return Command.DOWN
	if key in Keyboard.LEFT_KEYS:
		return Command.LEFT
	if key in Keyboard.RIGHT_KEYS:
		return Command.RIGHT
	return Command.NONE
