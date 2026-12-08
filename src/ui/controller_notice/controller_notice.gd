class_name ControllerNotice
extends CanvasLayer
## Aviso exibido enquanto algum jogador estiver sem controle. Quem não veio não é cobrado, mas um
## controle livre pode assumir o herói dele.

@onready var _panel: PanelContainer = %Panel
@onready var _label: Label = %Label


func _ready() -> void:
	PlayerRoster.slots_changed.connect(_refresh)
	_refresh()


func _unhandled_input(event: InputEvent) -> void:
	var has_claimed := false
	if Gamepad.is_button_press(event, Gamepad.CONFIRM_BUTTON):
		has_claimed = PlayerRoster.claim(event.device)
	elif Keyboard.is_key_press(event, Keyboard.ENTER_KEYS):
		has_claimed = PlayerRoster.claim(InputDevice.KEYBOARD)
	if has_claimed:
		# Assumir o personagem não deve também acionar o que está na frente dele.
		get_viewport().set_input_as_handled()


func _refresh() -> void:
	var names := PackedStringArray()
	var can_use_keyboard := false
	for slot in PlayerRoster.get_slots():
		if slot.is_missing_controller() and not slot.is_absent:
			names.append(_get_player_name(slot))
			can_use_keyboard = can_use_keyboard or slot.accepts_keyboard()

	_panel.visible = not names.is_empty()
	_label.text = "Sem controle: %s\nAperte A (Xbox) ou X (PlayStation) em um controle livre%s" % [
		", ".join(names),
		", ou Enter no teclado" if can_use_keyboard else "",
	]


func _get_player_name(slot: PlayerSlot) -> String:
	if slot.sheet == null:
		return slot.get_label()
	return "%s (%s)" % [slot.get_label(), slot.sheet.character_name]
