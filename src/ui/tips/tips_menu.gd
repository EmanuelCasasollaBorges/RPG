class_name TipsMenu
extends CanvasLayer
## Quanta ajuda cada jogador quer, aberto pela pausa. Cada um muda a sua; a mudança vale na hora e fica
## no retrato da partida.

signal closed

var _story: Story
## Quem tinha o foco, para devolvê-lo.
var _previous: Control
## Botão de cada vaga.
var _buttons: Dictionary[int, Button] = {}

@onready var _player_box: VBoxContainer = %Players
@onready var _description_label: Label = %DescriptionLabel
@onready var _back_button: Button = %BackButton


func _ready() -> void:
	_back_button.pressed.connect(close)
	for index in _player_box.get_child_count():
		var button: Button = _player_box.get_child(index)
		button.pressed.connect(_on_button_pressed.bind(index))
		button.focus_entered.connect(_describe.bind(index))
		button.mouse_entered.connect(_describe.bind(index))
	MenuSounds.watch(self, [_back_button])
	hide()


func _unhandled_input(event: InputEvent) -> void:
	if visible and (
		Gamepad.is_button_press(event, Gamepad.BACK_BUTTON)
		or Keyboard.is_key_press(event, [KEY_ESCAPE])
	):
		get_viewport().set_input_as_handled()
		MenuSounds.say(MenuSounds.CANCEL)
		close()


func open(story: Story) -> void:
	_story = story
	_previous = get_viewport().gui_get_focus_owner()
	_build()
	MenuSounds.say(MenuSounds.OPEN)
	show()
	if not _buttons.is_empty():
		_buttons[_buttons.keys().min()].grab_focus()
	else:
		_back_button.grab_focus()


func close() -> void:
	hide()
	if is_instance_valid(_previous) and _previous.is_visible_in_tree():
		_previous.grab_focus()
	closed.emit()


## O botão de uma vaga, visível só se ela tem herói.
func get_button(player: int) -> Button:
	return _player_box.get_child(player)


## Um botão para cada vaga com herói. Os botões já existem, para os sons do menu valerem.
func _build() -> void:
	_buttons.clear()
	var first := -1
	for index in _player_box.get_child_count():
		var button: Button = _player_box.get_child(index)
		var slot := PlayerRoster.get_slots()[index]
		button.visible = slot.is_occupied and _story.heroes.has(index)
		if button.visible:
			_buttons[index] = button
			first = index if first < 0 else first
	_refresh()
	if first >= 0:
		_describe(first)


func _refresh() -> void:
	for player in _buttons:
		var level := _story.tutorial.get_level(player)
		_buttons[player].text = "%s · %s: %s" % [
			PlayerRoster.get_slots()[player].get_label(), _story.heroes[player].character_name,
			Tutorial.LEVEL_NAMES[level],
		]


func _describe(player: int) -> void:
	_description_label.text = Tutorial.LEVEL_DESCRIPTIONS[_story.tutorial.get_level(player)]


func _on_button_pressed(player: int) -> void:
	_story.tutorial.change_level(player)
	_refresh()
	_describe(player)
