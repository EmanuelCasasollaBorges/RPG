class_name SettingsScreen
extends Control
## Configurações do jogo, que valem para todas as aventuras deste computador.


func _ready() -> void:
	%BackButton.pressed.connect(SceneRouter.go_to_main_menu)
	%FullscreenToggle.grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if (
		Gamepad.is_button_press(event, Gamepad.BACK_BUTTON)
		or Keyboard.is_key_press(event, [KEY_ESCAPE])
	):
		get_viewport().set_input_as_handled()
		SceneRouter.go_to_main_menu()
