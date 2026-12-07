class_name NarrationBanner
extends PanelContainer
## Narração curta, que não para a aventura. Vira as páginas sozinha e some.

const _LINES_PER_PAGE := 3
const _MARGIN := 92
const _FADE_DURATION := 0.35
## Tempo de leitura: uma base e mais um pouco por letra, com folga para quem lê da sala.
const _BASE_TIME := 1.6
const _TIME_PER_LETTER := 0.06

## Enquanto verdadeiro, a narração se esconde e espera, sem perder nada.
var is_on_hold := false:
	set(value):
		is_on_hold = value
		visible = _tween != null and not value
		if _tween == null:
			_show_next()
		elif value:
			_tween.pause()
		else:
			_tween.play()

## Narrações à espera, como nos eventos `narration_requested`.
var _waiting: Array[Dictionary] = []
var _tween: Tween

@onready var _title_label: Label = %TitleLabel
@onready var _text_label: Label = %TextLabel


func _ready() -> void:
	hide()


func announce(narration: Dictionary) -> void:
	_waiting.append(narration)
	if _tween == null:
		_show_next()


func _show_next() -> void:
	if _waiting.is_empty() or is_on_hold:
		return
	var narration: Dictionary = _waiting.pop_front()
	GameEvents.publish(GameEvent.NARRATION_STARTED, {
		"narration": narration.narration, "title": narration.title, "text": narration.text
	})
	var title: String = narration.title
	_title_label.text = "O Mestre" if title.is_empty() else "O Mestre · %s" % title
	modulate.a = 0.0
	show()
	_tween = create_tween()
	for page in TextPages.split(narration.text, _text_label, _LINES_PER_PAGE):
		_tween.tween_callback(_show_page.bind(page))
		_tween.tween_property(self, "modulate:a", 1.0, _FADE_DURATION)
		_tween.tween_interval(_BASE_TIME + page.length() * _TIME_PER_LETTER)
		_tween.tween_property(self, "modulate:a", 0.0, _FADE_DURATION)
	_tween.tween_callback(_finish.bind(narration))


func _show_page(page: String) -> void:
	_text_label.text = page
	# A faixa cresce para cima: o pé fica sempre no mesmo lugar, acima dos avisos.
	set_anchors_and_offsets_preset(PRESET_CENTER_BOTTOM, PRESET_MODE_MINSIZE, _MARGIN)


func _finish(narration: Dictionary) -> void:
	hide()
	_tween = null
	GameEvents.publish(GameEvent.NARRATION_ENDED, {"narration": narration.narration})
	_show_next()
