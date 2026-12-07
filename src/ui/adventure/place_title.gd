class_name PlaceTitle
extends PanelContainer
## Nome do lugar em que o grupo acabou de chegar. Some sozinho.

const _MARGIN := 40
const _FADE_DURATION := 0.4
const _READING_TIME := 2.2

var _tween: Tween

@onready var _label: Label = $Label


func announce(place_name: String) -> void:
	_label.text = place_name
	# Ajusta a fita ao nome e a centraliza de novo.
	set_anchors_and_offsets_preset(PRESET_CENTER_TOP, PRESET_MODE_MINSIZE, _MARGIN)
	modulate.a = 0.0
	show()
	if _tween != null:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(self, "modulate:a", 1.0, _FADE_DURATION)
	_tween.tween_interval(_READING_TIME)
	_tween.tween_property(self, "modulate:a", 0.0, _FADE_DURATION)
	_tween.tween_callback(hide)
