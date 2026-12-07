class_name LobbySlotCard
extends PanelContainer
## Cartão de uma vaga na sala de jogadores.

signal clicked

const _EMPTY_COLOR := Color(1.0, 1.0, 1.0, 0.3)

@onready var _banner: PanelContainer = %Banner
@onready var _name_label: Label = %NameLabel
@onready var _shield: TextureRect = %Shield
@onready var _status_label: Label = %StatusLabel
@onready var _detail_label: Label = %DetailLabel


func _gui_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
		clicked.emit()


func display(slot: PlayerSlot) -> void:
	_banner.self_modulate = slot.get_color()
	_name_label.text = "Jogador %d" % (slot.index + 1)
	_shield.self_modulate = slot.get_color()
	_shield.modulate = Color.WHITE if slot.is_occupied else _EMPTY_COLOR
	_status_label.text = "Pronto!" if slot.is_occupied else "Vaga livre"
	_detail_label.text = _get_detail(slot)


func _get_detail(slot: PlayerSlot) -> String:
	if slot.is_occupied:
		return InputDevice.get_display_name(slot.device_id)
	if slot.accepts_keyboard():
		return "Aperte Enter no teclado, clique aqui ou use um controle"
	return "Aperte A (Xbox) ou X (PlayStation) no controle"
