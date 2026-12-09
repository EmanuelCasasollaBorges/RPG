class_name NarrationMenu
extends CanvasLayer
## Narrador e legendas, abertos pelas configurações e pela pausa. Cada mudança é gravada na hora, e a
## legenda de exemplo mostra como fica.

signal closed

const _EXAMPLE := "Assim aparecem as legendas das cenas."
## O que cada preferência mostra, pelo valor.
const _NAMES: Dictionary[String, String] = {
	NarrationSettings.VOICE: "Voz do mestre", NarrationSettings.SUBTITLES: "Legendas",
	NarrationSettings.SIZE: "Letra das legendas",
	NarrationSettings.AUTOMATIC: "Virar as páginas com a voz",
}
const _VALUES: Dictionary[String, Array] = {
	NarrationSettings.VOICE: ["desligada", "ligada"],
	NarrationSettings.SUBTITLES: ["só sem voz", "sempre"],
	NarrationSettings.SIZE: ["pequena", "média", "grande"],
	NarrationSettings.AUTOMATIC: ["não", "sim"],
}

## Quem tinha o foco, para devolvê-lo.
var _previous: Control

@onready var _buttons: Dictionary[String, Button] = {
	NarrationSettings.VOICE: %VoiceButton, NarrationSettings.SUBTITLES: %SubtitlesButton,
	NarrationSettings.SIZE: %SizeButton, NarrationSettings.AUTOMATIC: %AutomaticButton,
}
@onready var _volume_row: VolumeRow = %VolumeRow
@onready var _example: SubtitleBox = %Example
@onready var _back_button: Button = %BackButton


func _ready() -> void:
	for key in _buttons:
		_buttons[key].pressed.connect(_on_button_pressed.bind(key))
	_volume_row.changed.connect(
		func(volume: int) -> void: AudioManager.set_volume(AudioSettings.VOICE, volume)
	)
	_back_button.pressed.connect(close)
	AudioManager.volumes_changed.connect(_refresh)
	NarrationManager.settings_changed.connect(_refresh)
	MenuSounds.watch(self, [_back_button])
	var speech := Speech.new(_EXAMPLE, 1.0)
	speech.state = Speech.State.SPEAKING
	_example.speech = speech
	hide()


func _unhandled_input(event: InputEvent) -> void:
	if visible and (
		Gamepad.is_button_press(event, Gamepad.BACK_BUTTON)
		or Keyboard.is_key_press(event, [KEY_ESCAPE])
	):
		get_viewport().set_input_as_handled()
		MenuSounds.say(MenuSounds.CANCEL)
		close()


func open() -> void:
	_previous = get_viewport().gui_get_focus_owner()
	_refresh()
	MenuSounds.say(MenuSounds.OPEN)
	show()
	_buttons[NarrationSettings.VOICE].grab_focus()


func close() -> void:
	hide()
	if is_instance_valid(_previous) and _previous.is_visible_in_tree():
		_previous.grab_focus()
	closed.emit()


func _refresh() -> void:
	for key in _buttons:
		_buttons[key].text = "%s: %s" % [_NAMES[key], _VALUES[key][NarrationManager.get_setting(key)]]
	_volume_row.volume = AudioManager.get_volume(AudioSettings.VOICE)
	_volume_row.is_silent = AudioManager.is_muted() or not NarrationManager.is_enabled()


## Passa para o valor seguinte, e do último volta ao primeiro.
func _on_button_pressed(key: String) -> void:
	var value := NarrationManager.get_setting(key) + 1
	NarrationManager.set_setting(key, value % NarrationSettings.count_choices(key))
