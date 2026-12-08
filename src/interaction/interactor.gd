class_name Interactor
extends Area2D
## Escolhe o que um jogador pode usar e o aciona quando ele confirma.

signal target_changed
## O jogador acabou de usar o alvo.
signal target_used

## Quanto o alvo à frente é favorecido, em pixels, em relação ao que está atrás.
const _REACH_AHEAD := 12.0

var slot: PlayerSlot
## Para onde o personagem está virado.
var direction := Vector2.DOWN
## Enquanto falso, não há alvo e o botão não faz nada.
var is_active := true:
	set(value):
		is_active = value
		_update_target()
## O que será usado ao confirmar, ou `null`.
var target: Interactable


func _physics_process(_delta: float) -> void:
	_update_target()


func _unhandled_input(event: InputEvent) -> void:
	if target == null or slot.is_missing_controller() or not _is_confirm_press(event):
		return
	get_viewport().set_input_as_handled()
	target_used.emit()
	target.interact(slot, global_position)


func _is_confirm_press(event: InputEvent) -> bool:
	if Gamepad.is_button_press(event, Gamepad.CONFIRM_BUTTON):
		return event.device == slot.device_id
	return slot.accepts_keyboard() and Keyboard.is_key_press(event, Keyboard.CONFIRM_KEYS)


func _update_target() -> void:
	var nearest := _find_nearest() if is_active and not slot.is_absent else null
	if nearest == target:
		return
	if target != null:
		target.remove_interactor(self)
	target = nearest
	if target != null:
		target.add_interactor(self)
	target_changed.emit()


func _find_nearest() -> Interactable:
	var origin := global_position + direction * _REACH_AHEAD
	var nearest: Interactable = null
	for area in get_overlapping_areas():
		var candidate := area as Interactable
		if candidate == null or not candidate.is_enabled:
			continue
		if nearest == null or (
			origin.distance_squared_to(candidate.global_position)
			< origin.distance_squared_to(nearest.global_position)
		):
			nearest = candidate
	return nearest
