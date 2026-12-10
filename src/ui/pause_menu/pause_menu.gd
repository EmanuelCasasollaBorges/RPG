class_name PauseMenu
extends CanvasLayer
## Menu de pausa da aventura, aberto com Esc ou com o Start de um jogador.

signal difficulty_changed(difficulty: String)
## O grupo quer que o mestre diga o objetivo e por onde seguir.
signal help_requested
## O grupo quer ouvir o que aconteceu até agora.
signal recap_requested

## Explica por que não dá para salvar agora, ou retorna vazio.
var _find_save_problem: Callable
## Salva e retorna o que impediu, ou vazio.
var _save: Callable
## Minutos desde o último salvamento, ou -1.
var _get_minutes: Callable
var _story: Story

@onready var _place_label: Label = %PlaceLabel
@onready var _resume_button: Button = %ResumeButton
@onready var _save_button: Button = %SaveButton
@onready var _save_label: Label = %SaveLabel
@onready var _main_menu_button: Button = %MainMenuButton
@onready var _confirm_box: ConfirmBox = $ConfirmBox
@onready var _sound_menu: SoundMenu = $SoundMenu
@onready var _narration_menu: NarrationMenu = $NarrationMenu
@onready var _tips_menu: TipsMenu = $TipsMenu


func _ready() -> void:
	_resume_button.pressed.connect(close)
	_save_button.pressed.connect(_on_save_pressed)
	%DifficultyToggle.changed.connect(difficulty_changed.emit)
	_main_menu_button.pressed.connect(_leave)
	%SoundButton.pressed.connect(_sound_menu.open)
	%NarrationButton.pressed.connect(_narration_menu.open)
	%TipsButton.pressed.connect(func() -> void: _tips_menu.open(_story))
	_add_button("Ajuda do mestre", help_requested.emit, 1)
	_add_button("O que aconteceu até agora?", recap_requested.emit, 2)
	MenuSounds.watch($Center, [_resume_button])
	hide()


## Um botão como o de continuar, que fecha o menu antes de pedir.
func _add_button(title: String, request: Callable, position: int) -> void:
	var button: Button = _resume_button.duplicate(Node.DUPLICATE_GROUPS | Node.DUPLICATE_SCRIPTS)
	button.unique_name_in_owner = false
	button.name = title.validate_node_name()
	button.text = title
	_resume_button.get_parent().add_child(button)
	_resume_button.get_parent().move_child(button, _resume_button.get_index() + position)
	button.pressed.connect(func() -> void:
		close()
		request.call()
	)


func setup(
	story: Story, find_save_problem: Callable, save: Callable, get_minutes: Callable
) -> void:
	_story = story
	_find_save_problem = find_save_problem
	_save = save
	_get_minutes = get_minutes


func _unhandled_input(event: InputEvent) -> void:
	if _confirm_box.visible or _sound_menu.visible or _narration_menu.visible or _tips_menu.visible:
		return
	if _is_toggle_press(event):
		get_viewport().set_input_as_handled()
		if visible:
			close()
		else:
			open()
	elif visible and Gamepad.is_button_press(event, Gamepad.BACK_BUTTON):
		get_viewport().set_input_as_handled()
		close()


func open() -> void:
	get_tree().paused = true
	_place_label.text = TimeTexts.get_place(_story)
	var problem: String = _find_save_problem.call()
	_save_label.text = SaveTexts.get_last(_get_minutes.call()) if problem.is_empty() else problem
	_main_menu_button.text = "Salvar e sair" if problem.is_empty() else "Sair sem salvar"
	MenuSounds.say(MenuSounds.OPEN)
	show()
	_resume_button.grab_focus()


func close() -> void:
	MenuSounds.say(MenuSounds.CLOSE)
	hide()
	get_tree().paused = false


func _is_toggle_press(event: InputEvent) -> bool:
	if Gamepad.is_button_press(event, Gamepad.START_BUTTON):
		return PlayerRoster.find_by_device(event.device) != null
	return Keyboard.is_key_press(event, [KEY_ESCAPE])


func _on_save_pressed() -> void:
	var problem: String = _save.call()
	_save_label.text = "Aventura salva." if problem.is_empty() else problem
	if not problem.is_empty():
		MenuSounds.say(MenuSounds.REFUSED)


## Volta ao menu principal, com tudo gravado ou com a certeza de que podem perder o que não foi.
func _leave() -> void:
	var problem: String = _save.call()
	if not problem.is_empty() and not await _confirm_box.ask(
		"Sair sem salvar?", "%s\n%s" % [problem, SaveTexts.get_loss(_get_minutes.call())], "Sair"
	):
		return
	close()
	SceneRouter.go_to_main_menu()
