class_name GatheringScreen
extends Control
## Reunião do grupo antes de continuar uma aventura: cada pessoa assume um herói com o dispositivo que
## tiver hoje. O herói de quem não veio continua no grupo.

var _adventure: SavedAdventure
var _cards: Array[GatheringCard] = []

@onready var _menu_input: MenuInput = $MenuInput
@onready var _title_label: Label = %TitleLabel
@onready var _place_label: Label = %PlaceLabel
@onready var _card_box: HBoxContainer = %Cards
@onready var _status_label: Label = %StatusLabel
@onready var _continue_button: Button = %ContinueButton


func _ready() -> void:
	AudioManager.set_screen("creation")
	_adventure = NextAdventure.get_saved()
	assert(_adventure != null, "Não há aventura para continuar.")
	_title_label.text = _adventure.campaign_name
	_place_label.text = "%s · %s · %s de jogo" % [
		_adventure.place, _adventure.chapter, SaveTexts.get_played(_adventure.played)
	]
	PlayerRoster.seat(_adventure.create_sheets())
	for slot in PlayerRoster.get_occupied_slots():
		var card := GatheringCard.new()
		_cards.append(card)
		_card_box.add_child(card)
		card.setup(slot)
		card.clicked.connect(_on_card_clicked.bind(slot))
	_menu_input.command_issued.connect(MenuSounds.wrap(_on_command_issued))
	PlayerRoster.slots_changed.connect(_refresh)
	%BackButton.pressed.connect(_leave)
	_continue_button.pressed.connect(_continue)
	MenuSounds.watch(self, [%BackButton])
	_refresh()


func _on_command_issued(device_id: int, command: MenuInput.Command) -> void:
	var has_hero := PlayerRoster.find_by_device(device_id) != null
	match command:
		MenuInput.Command.CONFIRM:
			if not has_hero:
				PlayerRoster.claim(device_id)
			elif device_id == InputDevice.KEYBOARD:
				# O teclado não tem um botão Start: Enter assume e depois continua.
				_continue()
		MenuInput.Command.START:
			if has_hero:
				_continue()
		MenuInput.Command.LEFT:
			PlayerRoster.change_seat(device_id, -1)
		MenuInput.Command.RIGHT:
			PlayerRoster.change_seat(device_id, 1)
		MenuInput.Command.BACK:
			if has_hero:
				PlayerRoster.release(device_id)
			else:
				_leave()


## O mouse é de quem usa o teclado: assume o herói clicado ou troca o seu por ele.
func _on_card_clicked(slot: PlayerSlot) -> void:
	if not slot.is_absent:
		return
	PlayerRoster.claim(InputDevice.KEYBOARD)
	while PlayerRoster.find_by_device(InputDevice.KEYBOARD) != slot:
		PlayerRoster.change_seat(InputDevice.KEYBOARD, 1)


func _continue() -> void:
	if not PlayerRoster.get_present_slots().is_empty():
		MenuSounds.touch()
		PlayerRoster.lock()
		SceneRouter.go_to_world()


func _leave() -> void:
	MenuSounds.touch()
	NextAdventure.take_saved()
	SceneRouter.go_to_saves()


func _refresh() -> void:
	MenuSounds.touch()
	for card in _cards:
		card.refresh()
	var absent := PackedStringArray()
	for slot in PlayerRoster.get_occupied_slots():
		if slot.is_absent:
			absent.append(slot.sheet.character_name)
	_continue_button.disabled = absent.size() == _cards.size()
	if _continue_button.disabled:
		_status_label.text = "Quem joga hoje? Cada pessoa assume o seu herói."
	elif absent.is_empty():
		_status_label.text = "O grupo está completo."
	else:
		_status_label.text = "Sem jogador hoje: %s. %s" % [
			", ".join(absent), "Continua no grupo e acompanha os outros." if absent.size() == 1
			else "Continuam no grupo e acompanham os outros."
		]
