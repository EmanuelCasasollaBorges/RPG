class_name Lobby
extends Control
## Sala de jogadores: cada pessoa ocupa uma vaga com o próprio dispositivo.

@onready var _cards: Array[Node] = %Cards.get_children()
@onready var _difficulty_toggle: DifficultyToggle = %DifficultyToggle
@onready var _status_label: Label = %StatusLabel
@onready var _continue_button: Button = %ContinueButton


func _ready() -> void:
	AudioManager.set_screen("creation")
	PlayerRoster.open()
	PlayerRoster.slots_changed.connect(_refresh)
	Input.joy_connection_changed.connect(_on_joy_connection_changed)
	$MenuInput.command_issued.connect(MenuSounds.wrap(_on_command_issued))
	%BackButton.pressed.connect(SceneRouter.go_to_main_menu)
	_continue_button.pressed.connect(_continue)
	# O mouse é do jogador 1, então só o cartão dele reage ao clique.
	var first_card: LobbySlotCard = _cards[0]
	first_card.clicked.connect(PlayerRoster.claim.bind(InputDevice.KEYBOARD))
	MenuSounds.watch(self, [%BackButton])
	_refresh()


func _on_command_issued(device_id: int, command: MenuInput.Command) -> void:
	var has_slot := PlayerRoster.find_by_device(device_id) != null
	match command:
		MenuInput.Command.CONFIRM:
			if not has_slot:
				PlayerRoster.claim(device_id)
			elif device_id == InputDevice.KEYBOARD:
				# O teclado não tem um botão Start: Enter entra e depois continua.
				_continue()
		MenuInput.Command.START:
			if has_slot:
				_continue()
		MenuInput.Command.BACK:
			if has_slot:
				PlayerRoster.release(device_id)
			else:
				MenuSounds.touch()
				SceneRouter.go_to_main_menu()
		MenuInput.Command.JOURNAL:
			if has_slot:
				_difficulty_toggle.change()
				MenuSounds.touch()


func _continue() -> void:
	MenuSounds.touch()
	PlayerRoster.lock()
	SceneRouter.go_to_character_creation()


func _refresh() -> void:
	MenuSounds.touch()
	for slot in PlayerRoster.get_slots():
		var card: LobbySlotCard = _cards[slot.index]
		card.display(slot)
	var joined := PlayerRoster.get_occupied_slots().size()
	_continue_button.disabled = joined == 0
	_status_label.text = (
		"Controles detectados: %d   |   Jogadores prontos: %d"
		% [Input.get_connected_joypads().size(), joined]
	)


func _on_joy_connection_changed(_device_id: int, _connected: bool) -> void:
	_refresh()
