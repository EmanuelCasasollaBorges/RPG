class_name SubtitleBox
extends PanelContainer
## Legenda de uma fala: uma frase por vez, em até duas linhas, para ler da sala.
##
## Uma frase mais longa é dividida, e a passagem entre as partes é estimada pelas letras.

const _MAX_LINES := 2
const _MAX_WIDTH := 1080.0
const _WIDTH_STEP := 20.0
const _BACKGROUND := Color(0.02, 0.02, 0.05, 0.78)
const _TEXT_COLOR := Color(1.0, 0.97, 0.88)
const _OUTLINE_COLOR := Color(0.02, 0.02, 0.05)

## Fala que está na tela, ou `null`.
var speech: Speech:
	set(value):
		speech = value
		_phrase = -1
		_refresh()

var _label := Label.new()
## Frase dividida em `_parts`, ou -1.
var _phrase := -1
var _parts: Array[String] = []


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	size_flags_horizontal = SIZE_SHRINK_CENTER
	size_flags_vertical = SIZE_SHRINK_END
	var background := StyleBoxFlat.new()
	background.bg_color = _BACKGROUND
	background.set_corner_radius_all(6)
	background.content_margin_left = 22.0
	background.content_margin_right = 22.0
	background.content_margin_top = 6.0
	background.content_margin_bottom = 10.0
	add_theme_stylebox_override("panel", background)
	_label.theme_type_variation = &"BackdropLabel"
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label.add_theme_color_override("font_color", _TEXT_COLOR)
	_label.add_theme_color_override("font_outline_color", _OUTLINE_COLOR)
	_label.add_theme_constant_override("line_spacing", 0)
	add_child(_label)


func _ready() -> void:
	NarrationManager.settings_changed.connect(_resize)
	_resize()


func _process(_delta: float) -> void:
	_refresh()


## Texto na tela agora, ou vazio.
func get_text() -> String:
	return _label.text if visible else ""


func _refresh() -> void:
	visible = _is_needed()
	if not visible:
		return
	var phrase := speech.get_phrase()
	if phrase != _phrase:
		_phrase = phrase
		_label.custom_minimum_size.x = _MAX_WIDTH
		_parts = TextPages.split(speech.get_phrase_text(phrase), _label, _MAX_LINES)
		# A medida usou a largura toda: a faixa é ajustada de novo, mesmo com as palavras de antes.
		_label.text = ""
	_show(_parts[_find_part()])


## Sem voz para ouvir, a legenda aparece mesmo desligada: nada é dito só em áudio.
func _is_needed() -> bool:
	if speech == null or speech.state == Speech.State.WAITING or speech.text.is_empty():
		return false
	var is_wanted := NarrationManager.get_setting(NarrationSettings.SUBTITLES) == 1
	return is_wanted or not NarrationManager.is_audible(speech)


func _find_part() -> int:
	var letters := 0
	for part in _parts:
		letters += part.length()
	var said := speech.get_phrase_progress() * letters
	for index in _parts.size() - 1:
		said -= _parts[index].length()
		if said < 0.0:
			return index
	return _parts.size() - 1


## A faixa fica da largura do texto. Em duas linhas, elas ficam parecidas: nenhuma palavra sobra
## sozinha embaixo.
func _show(text: String) -> void:
	if _label.text == text:
		return
	_label.text = text
	var width := _measure(text, -1.0).x
	if width > _MAX_WIDTH:
		var height := _measure(text, _MAX_WIDTH).y
		width = _MAX_WIDTH
		while _measure(text, width - _WIDTH_STEP).y <= height:
			width -= _WIDTH_STEP
	_label.custom_minimum_size.x = minf(ceilf(width) + 2.0, _MAX_WIDTH)


func _measure(text: String, width: float) -> Vector2:
	return _label.get_theme_font("font").get_multiline_string_size(
		text, HORIZONTAL_ALIGNMENT_LEFT, width, _label.get_theme_font_size("font_size")
	)


func _resize() -> void:
	var font_size := NarrationSettings.SIZES[NarrationManager.get_setting(NarrationSettings.SIZE)]
	_label.add_theme_font_size_override("font_size", font_size)
	_label.text = ""
	_phrase = -1
	_refresh()
