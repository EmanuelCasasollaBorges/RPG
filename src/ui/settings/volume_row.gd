class_name VolumeRow
extends Button
## Um volume na tela de som: o nome, a barra e o valor. Esquerda e direita mudam, e o mouse arrasta.
##
## Manter a direção apertada repete, no teclado e nos controles.

signal changed(volume: int)

const _STEP := 5
const _REPEAT_DELAY := 0.4
const _REPEAT_INTERVAL := 0.08
const _BAR_WIDTH := 240.0
const _BAR_HEIGHT := 16.0
const _VALUE_WIDTH := 72.0
const _SIDE_MARGIN := 18.0
const _BORDER := 2.0
const _INK := Color("1b1a2c")
const _EMPTY := Color("4a3340")
const _FILL := Color("e3a93b")
const _SILENT_ALPHA := 0.45

var volume := 0:
	set(value):
		volume = clampi(value, 0, AudioSettings.MAX_VOLUME)
		queue_redraw()

## O silêncio geral está ligado: o valor continua, mas não se ouve.
var is_silent := false:
	set(value):
		is_silent = value
		queue_redraw()

var _step := 0
var _repeat_time := 0.0


func _init() -> void:
	alignment = HORIZONTAL_ALIGNMENT_LEFT
	action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS


func _process(delta: float) -> void:
	if _step == 0:
		return
	if not has_focus() or not Input.is_action_pressed("ui_right" if _step > 0 else "ui_left"):
		_step = 0
		return
	_repeat_time -= delta
	if _repeat_time <= 0.0:
		_repeat_time = _REPEAT_INTERVAL
		_change(volume + _step * _STEP)


func _gui_input(event: InputEvent) -> void:
	for action: String in ["ui_left", "ui_right"]:
		if event.is_action(action):
			accept_event()
			if event.is_action_pressed(action):
				_step = 1 if action == "ui_right" else -1
				_repeat_time = _REPEAT_DELAY
				_change(volume + _step * _STEP)
			return
	var mouse := event as InputEventMouse
	if mouse != null and mouse.button_mask & MOUSE_BUTTON_MASK_LEFT:
		var bar := get_bar()
		if mouse.position.x >= bar.position.x - _SIDE_MARGIN:
			var part := (mouse.position.x - bar.position.x) / bar.size.x
			_change(roundi(part * AudioSettings.MAX_VOLUME / _STEP) * _STEP)


## Lugar da barra, dentro da linha.
func get_bar() -> Rect2:
	return Rect2(
		size.x - _SIDE_MARGIN - _VALUE_WIDTH - _BAR_WIDTH, roundf(_get_middle() - _BAR_HEIGHT / 2.0),
		_BAR_WIDTH, _BAR_HEIGHT
	)


## Altura do meio do texto, que a moldura do botão deixa um pouco acima do meio dele.
func _get_middle() -> float:
	var style := get_theme_stylebox("normal")
	return (size.y + style.get_margin(SIDE_TOP) - style.get_margin(SIDE_BOTTOM)) / 2.0


func _draw() -> void:
	var alpha := _SILENT_ALPHA if is_silent else 1.0
	var bar := get_bar()
	draw_rect(bar, Color(_INK, alpha))
	var inner := bar.grow(-_BORDER)
	draw_rect(inner, Color(_EMPTY, alpha))
	inner.size.x *= volume / float(AudioSettings.MAX_VOLUME)
	draw_rect(inner, Color(_FILL, alpha))
	var font := get_theme_font("font")
	var font_size := get_theme_font_size("font_size")
	var baseline := _get_middle() \
			+ (font.get_ascent(font_size) - font.get_descent(font_size)) / 2.0
	draw_string(
		font, Vector2(bar.end.x, baseline), "%d%%" % volume, HORIZONTAL_ALIGNMENT_RIGHT,
		_VALUE_WIDTH, font_size, Color(get_theme_color("font_color"), alpha)
	)


func _change(value: int) -> void:
	value = clampi(value, 0, AudioSettings.MAX_VOLUME)
	if value != volume:
		volume = value
		changed.emit(volume)
