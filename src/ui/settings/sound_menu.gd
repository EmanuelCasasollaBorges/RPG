class_name SoundMenu
extends CanvasLayer
## Volumes do jogo, abertos pelas configurações e pela pausa. Cada mudança se ouve e é gravada na hora.

signal closed

const _NAMES: Dictionary[String, String] = {
	AudioSettings.MASTER: "Geral", AudioSettings.MUSIC: "Música", AudioSettings.EFFECTS: "Efeitos",
	AudioSettings.AMBIENCE: "Ambiente", AudioSettings.INTERFACE: "Interface",
	AudioSettings.VOICE: "Narração",
}
## Som de cada volume, para ouvir a mudança. A música e o ambiente já estão tocando.
const _SAMPLES: Dictionary[String, String] = {
	AudioSettings.MASTER: MenuSounds.CONFIRM, AudioSettings.EFFECTS: "chest_open",
	AudioSettings.INTERFACE: MenuSounds.CONFIRM,
}
const _ROW_SIZE := Vector2(0, 42)
const _FONT_SIZE := 24

var _rows: Dictionary[String, VolumeRow] = {}
## Quem tinha o foco, para devolvê-lo.
var _previous: Control
var _track := {}

@onready var _row_box: VBoxContainer = %Rows
@onready var _mute_button: Button = %MuteButton
@onready var _restore_button: Button = %RestoreButton
@onready var _track_label: Label = %TrackLabel
@onready var _back_button: Button = %BackButton


func _ready() -> void:
	for channel in AudioSettings.CHANNELS:
		var row := VolumeRow.new()
		row.text = _NAMES[channel]
		row.custom_minimum_size = _ROW_SIZE
		row.add_theme_font_size_override("font_size", _FONT_SIZE)
		row.changed.connect(_on_row_changed.bind(channel))
		_row_box.add_child(row)
		_rows[channel] = row
	_mute_button.pressed.connect(_on_mute_pressed)
	_restore_button.pressed.connect(AudioManager.restore_default_volumes)
	_back_button.pressed.connect(close)
	AudioManager.volumes_changed.connect(_refresh)
	MenuSounds.watch(self, [_back_button])
	hide()


func _process(_delta: float) -> void:
	if visible and _track != AudioManager.get_current_track():
		_show_track()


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
	_show_track()
	MenuSounds.say(MenuSounds.OPEN)
	show()
	_rows[AudioSettings.MASTER].grab_focus()


func close() -> void:
	hide()
	if is_instance_valid(_previous) and _previous.is_visible_in_tree():
		_previous.grab_focus()
	closed.emit()


func _refresh() -> void:
	for channel in _rows:
		_rows[channel].volume = AudioManager.get_volume(channel)
		_rows[channel].is_silent = AudioManager.is_muted()
	_mute_button.text = "Ligar o som" if AudioManager.is_muted() else "Silenciar tudo"


func _show_track() -> void:
	_track = AudioManager.get_current_track()
	_track_label.text = "" if _track.is_empty() else "Tocando agora: %s, de %s" % [
		_track.title, _track.author
	]


func _on_row_changed(volume: int, channel: String) -> void:
	AudioManager.set_volume(channel, volume)
	AudioManager.play(_SAMPLES.get(channel, ""))


func _on_mute_pressed() -> void:
	AudioManager.set_muted(not AudioManager.is_muted())
