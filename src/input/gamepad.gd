class_name Gamepad
## Leitura física de um controle, identificado pelo número do dispositivo.

const CONFIRM_BUTTON := JOY_BUTTON_A
const BACK_BUTTON := JOY_BUTTON_B
const START_BUTTON := JOY_BUTTON_START
const JOURNAL_BUTTON := JOY_BUTTON_Y
const INVENTORY_BUTTON := JOY_BUTTON_X
## Create, no DualSense; Share, no DualShock 4.
const MAP_BUTTON := JOY_BUTTON_BACK
const GRIMOIRE_BUTTON := JOY_BUTTON_LEFT_SHOULDER
## Passam de uma aba a outra.
const PREVIOUS_BUTTON := JOY_BUTTON_LEFT_SHOULDER
const NEXT_BUTTON := JOY_BUTTON_RIGHT_SHOULDER

const _DEADZONE := 0.2


## Direção pedida pelo jogador, com comprimento entre 0 e 1.
## O direcional tem prioridade sobre o analógico.
static func get_move_vector(device_id: int) -> Vector2:
	if device_id < 0:
		return Vector2.ZERO

	var dpad := Vector2(
		_button_axis(device_id, JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT),
		_button_axis(device_id, JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_DOWN)
	)
	if dpad != Vector2.ZERO:
		return dpad.normalized()

	var stick := Vector2(
		Input.get_joy_axis(device_id, JOY_AXIS_LEFT_X),
		Input.get_joy_axis(device_id, JOY_AXIS_LEFT_Y)
	)
	return apply_deadzone(stick)


## Zona morta radial: ignora a folga do analógico e cresce suavemente a partir dela.
static func apply_deadzone(stick: Vector2) -> Vector2:
	var strength := clampf(inverse_lerp(_DEADZONE, 1.0, stick.length()), 0.0, 1.0)
	return stick.normalized() * strength


## Verdadeiro se o evento é o instante em que `button` foi apertado em algum controle.
static func is_button_press(event: InputEvent, button: JoyButton) -> bool:
	var button_event := event as InputEventJoypadButton
	return button_event != null and button_event.pressed and button_event.button_index == button


static func _button_axis(device_id: int, negative: JoyButton, positive: JoyButton) -> float:
	return (
		float(Input.is_joy_button_pressed(device_id, positive))
		- float(Input.is_joy_button_pressed(device_id, negative))
	)
