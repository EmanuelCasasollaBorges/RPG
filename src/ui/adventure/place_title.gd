class_name PlaceTitle
extends PanelContainer
## Nome do lugar em que o grupo acabou de chegar. Some sozinho.

const _MARGIN := 40
## Largura máxima do nome, entre o acompanhamento e as notificações. Um maior ocupa mais linhas.
const _MAX_WIDTH := 340.0
const _FADE_DURATION := 0.4
const _READING_TIME := 2.2

var _tween: Tween

@onready var _label: Label = $Label


func announce(place_name: String) -> void:
	var font_size := _label.get_theme_font_size("font_size")
	var width := _label.get_theme_font("font").get_string_size(
		place_name, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size
	).x
	_label.text = place_name
	if width > _MAX_WIDTH:
		# Com linhas parecidas, em vez de uma palavra sozinha na última.
		width = width / ceilf(width / _MAX_WIDTH) * 1.15
	_label.custom_minimum_size.x = minf(ceilf(width) + 1.0, _MAX_WIDTH)
	_label.size.x = _label.custom_minimum_size.x
	modulate.a = 0.0
	show()
	_fit()
	# A altura de um nome em várias linhas só é conhecida depois de ele ter a largura certa.
	_fit.call_deferred()
	if _tween != null:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(self, "modulate:a", 1.0, _FADE_DURATION)
	_tween.tween_interval(_READING_TIME)
	_tween.tween_property(self, "modulate:a", 0.0, _FADE_DURATION)
	_tween.tween_callback(hide)


## Ajusta a fita ao nome e a centraliza de novo.
func _fit() -> void:
	set_anchors_and_offsets_preset(PRESET_CENTER_TOP, PRESET_MODE_MINSIZE, _MARGIN)
