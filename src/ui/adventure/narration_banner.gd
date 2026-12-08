class_name NarrationBanner
extends PanelContainer
## Narração curta, que não para a aventura. Vira as páginas sozinha e some.
##
## Descreve o lugar em que o grupo está, então é abandonada se ele mudar de mapa.

const _LINES_PER_PAGE := 3
const _MARGIN := 92
## Altura em que aparece se o grupo estiver embaixo, atrás dela.
const _HIGH_MARGIN := 250
const _TEXT_WIDTH := 700.0
const _FRAME_WIDTH := 72.0
## Espaço de um personagem com o nome, em volta dos pés.
const _BODY := Rect2(-24.0, -80.0, 48.0, 90.0)
const _FADE_DURATION := 0.35
## Tempo de leitura: uma base e mais um pouco por letra, com folga para quem lê da sala.
const _BASE_TIME := 1.6
const _TIME_PER_LETTER := 0.06

## Enquanto verdadeiro, a narração se esconde e espera.
var is_on_hold := false:
	set(value):
		is_on_hold = value
		visible = _tween != null and not value
		if _tween == null:
			_show_next()
		elif value:
			_tween.pause()
		elif _current.map != _story.current_map:
			_tween.kill()
			_finish()
		else:
			_tween.play()

## Parte da tela que sobra ao lado de uma janela. Sem área, é a tela inteira.
var free_area := Rect2():
	set(value):
		if free_area == value:
			return
		free_area = value
		_text_label.custom_minimum_size.x = _TEXT_WIDTH
		if value.has_area():
			_text_label.custom_minimum_size.x = minf(_TEXT_WIDTH, value.size.x - _FRAME_WIDTH)
		if visible:
			_place()

var _story: Story
var _party: Party
## Narração na tela, como nos eventos `narration_requested`, e o mapa em que surgiu, em `map`.
var _current: Dictionary = {}
## As seguintes, iguais.
var _waiting: Array[Dictionary] = []
var _tween: Tween

@onready var _title_label: Label = %TitleLabel
@onready var _text_label: Label = %TextLabel


func _ready() -> void:
	hide()


func setup(story: Story, party: Party) -> void:
	_story = story
	_party = party


func announce(narration: Dictionary) -> void:
	_waiting.append(narration.merged({"map": _story.current_map}))
	if _tween == null:
		_show_next()


func _show_next() -> void:
	if is_on_hold:
		return
	_waiting = _waiting.filter(
		func(narration: Dictionary) -> bool: return narration.map == _story.current_map
	)
	if _waiting.is_empty():
		return
	_current = _waiting.pop_front()
	var title: String = _current.title
	_title_label.text = "O Mestre" if title.is_empty() else "O Mestre · %s" % title
	modulate.a = 0.0
	show()
	_tween = create_tween()
	for page in TextPages.split(_current.text, _text_label, _LINES_PER_PAGE):
		_tween.tween_callback(_show_page.bind(page))
		_tween.tween_property(self, "modulate:a", 1.0, _FADE_DURATION)
		_tween.tween_interval(_BASE_TIME + page.length() * _TIME_PER_LETTER)
		_tween.tween_property(self, "modulate:a", 0.0, _FADE_DURATION)
	_tween.tween_callback(_finish)
	GameEvents.publish(GameEvent.NARRATION_STARTED, {
		"narration": _current.narration, "title": _current.title, "text": _current.text
	})


func _show_page(page: String) -> void:
	_text_label.text = page
	_place()


func _place() -> void:
	if free_area.has_area():
		reset_size()
		position = Vector2(free_area.get_center().x - size.x / 2.0, free_area.end.y - size.y)
		return
	# Embaixo, a faixa cresce para cima: o pé fica sempre no mesmo lugar, acima dos avisos.
	set_anchors_and_offsets_preset(PRESET_CENTER_TOP, PRESET_MODE_MINSIZE, _HIGH_MARGIN)
	var high_cover := _measure_cover()
	set_anchors_and_offsets_preset(PRESET_CENTER_BOTTOM, PRESET_MODE_MINSIZE, _MARGIN)
	if _measure_cover() > high_cover:
		set_anchors_and_offsets_preset(PRESET_CENTER_TOP, PRESET_MODE_MINSIZE, _HIGH_MARGIN)


## Quanto do grupo, em área da tela, fica atrás da faixa na posição atual.
func _measure_cover() -> float:
	var area := get_global_rect()
	var cover := 0.0
	for character in _party.get_characters():
		var body := character.get_global_transform_with_canvas() * _BODY
		cover += area.intersection(body).get_area()
	return cover


func _finish() -> void:
	var narration_id: String = _current.narration
	hide()
	_tween = null
	GameEvents.publish(GameEvent.NARRATION_ENDED, {"narration": narration_id})
	if _tween == null:
		_show_next()
