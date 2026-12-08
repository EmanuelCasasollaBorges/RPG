class_name PauseMenu
extends CanvasLayer
## Menu de pausa da aventura, aberto com Esc ou com o Start de um jogador.

signal difficulty_changed(difficulty: String)

@onready var _resume_button: Button = %ResumeButton


func _ready() -> void:
	_resume_button.pressed.connect(close)
	%DifficultyToggle.changed.connect(difficulty_changed.emit)
	%MainMenuButton.pressed.connect(_go_to_main_menu)
	hide()


func _unhandled_input(event: InputEvent) -> void:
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
	show()
	_resume_button.grab_focus()


func close() -> void:
	hide()
	get_tree().paused = false


func _is_toggle_press(event: InputEvent) -> bool:
	if Gamepad.is_button_press(event, Gamepad.START_BUTTON):
		return PlayerRoster.find_by_device(event.device) != null
	return Keyboard.is_key_press(event, [KEY_ESCAPE])


func _go_to_main_menu() -> void:
	close()
	SceneRouter.go_to_main_menu()
