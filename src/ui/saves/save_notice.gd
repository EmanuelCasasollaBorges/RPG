class_name SaveNotice
extends PanelContainer
## Aviso rápido, no canto, de que a aventura foi gravada. Um problema fica mais tempo na tela.

const _MARGIN := 24
const _FADE_DURATION := 0.25
const _TIME := 1.6
const _PROBLEM_TIME := 6.0

var _tween: Tween

@onready var _label: Label = $Label


func announce(problem: String) -> void:
	_label.text = "Aventura salva" if problem.is_empty() else problem
	show()
	modulate.a = 0.0
	set_anchors_and_offsets_preset(PRESET_BOTTOM_LEFT, PRESET_MODE_MINSIZE, _MARGIN)
	if _tween != null:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(self, "modulate:a", 1.0, _FADE_DURATION)
	_tween.tween_interval(_TIME if problem.is_empty() else _PROBLEM_TIME)
	_tween.tween_property(self, "modulate:a", 0.0, _FADE_DURATION)
	_tween.tween_callback(hide)
