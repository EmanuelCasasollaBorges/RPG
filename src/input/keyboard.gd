class_name Keyboard
## Leitura física do teclado.
##
## As letras são lidas pela posição da tecla, e não pelo caractere, para que WASD
## funcione em qualquer layout.

const LEFT_KEYS: Array[Key] = [KEY_A, KEY_LEFT]
const RIGHT_KEYS: Array[Key] = [KEY_D, KEY_RIGHT]
const UP_KEYS: Array[Key] = [KEY_W, KEY_UP]
const DOWN_KEYS: Array[Key] = [KEY_S, KEY_DOWN]
const ENTER_KEYS: Array[Key] = [KEY_ENTER, KEY_KP_ENTER]
const CONFIRM_KEYS: Array[Key] = [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]
const JOURNAL_KEYS: Array[Key] = [KEY_J, KEY_TAB]
const INVENTORY_KEYS: Array[Key] = [KEY_I]
const MAP_KEYS: Array[Key] = [KEY_M]
const GRIMOIRE_KEYS: Array[Key] = [KEY_Q]
const PREVIOUS_KEYS: Array[Key] = [KEY_Q]
const NEXT_KEYS: Array[Key] = [KEY_E]


## Direção pedida por WASD ou pelas setas, com comprimento 0 ou 1.
static func get_move_vector() -> Vector2:
	return Vector2(
		float(_is_any_pressed(RIGHT_KEYS)) - float(_is_any_pressed(LEFT_KEYS)),
		float(_is_any_pressed(DOWN_KEYS)) - float(_is_any_pressed(UP_KEYS))
	).normalized()


## Verdadeiro se o evento é o instante em que uma das teclas foi apertada.
static func is_key_press(event: InputEvent, keys: Array[Key]) -> bool:
	var key_event := event as InputEventKey
	return (
		key_event != null
		and key_event.pressed
		and not key_event.echo
		and key_event.physical_keycode in keys
	)


static func _is_any_pressed(keys: Array[Key]) -> bool:
	return keys.any(func(key: Key) -> bool: return Input.is_physical_key_pressed(key))
