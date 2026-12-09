class_name SettingsScreen
extends Control
## Configurações do jogo, que valem para todas as aventuras deste computador.


@onready var _sound_menu: SoundMenu = $SoundMenu
@onready var _narration_menu: NarrationMenu = $NarrationMenu


func _ready() -> void:
	AudioManager.set_screen("menu")
	%BackButton.pressed.connect(SceneRouter.go_to_main_menu)
	%SoundButton.pressed.connect(_sound_menu.open)
	%NarrationButton.pressed.connect(_narration_menu.open)
	MenuSounds.watch($Center, [%BackButton])
	%FullscreenToggle.grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if not _sound_menu.visible and not _narration_menu.visible and (
		Gamepad.is_button_press(event, Gamepad.BACK_BUTTON)
		or Keyboard.is_key_press(event, [KEY_ESCAPE])
	):
		get_viewport().set_input_as_handled()
		MenuSounds.say(MenuSounds.CANCEL)
		SceneRouter.go_to_main_menu()
