class_name SaveNotice
extends PanelContainer
## Aviso rápido, no canto, de que a aventura foi gravada. Um problema fica mais tempo na tela.

const _MARGIN := 24
const _FADE_DURATION := 0.25
const _TIME := 1.6
const _PROBLEM_TIME := 6.0

var _tween: Tween

@onready var _label: Label = $Label


## Com `free_area`, aparece no alto dela, e não no canto da tela, que uma janela cobre.
func announce(problem: String, free_area := Rect2()) -> void:
	_label.text = "Aventura salva" if problem.is_empty() else problem
	AudioManager.play("save_done" if problem.is_empty() else MenuSounds.REFUSED)
	show()
	modulate.a = 0.0
	if free_area.has_area():
		set_anchors_preset(PRESET_TOP_LEFT)
		reset_size()
		position = free_area.position
	else:
		set_anchors_and_offsets_preset(PRESET_BOTTOM_LEFT, PRESET_MODE_MINSIZE, _MARGIN)
	if _tween != null:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(self, "modulate:a", 1.0, _FADE_DURATION)
	_tween.tween_interval(_TIME if problem.is_empty() else _PROBLEM_TIME)
	_tween.tween_property(self, "modulate:a", 0.0, _FADE_DURATION)
	_tween.tween_callback(hide)
