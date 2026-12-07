class_name InteractionPrompt
extends PanelContainer
## Aviso de interação de um jogador, na cor dele. Some quando não há o que usar.

var _interactor: Interactor

@onready var _label: Label = $Label


func follow(interactor: Interactor) -> void:
	_interactor = interactor
	self_modulate = interactor.slot.get_color()
	interactor.target_changed.connect(_refresh)
	PlayerRoster.slots_changed.connect(_refresh)
	_refresh()


func _refresh() -> void:
	var slot := _interactor.slot
	visible = _interactor.target != null and not slot.is_missing_controller()
	if visible:
		_label.text = "%s  %s: %s" % [
			slot.get_label(),
			InputDevice.get_button_name(slot.device_id, MenuInput.Command.CONFIRM),
			_interactor.target.action,
		]
