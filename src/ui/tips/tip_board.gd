class_name TipBoard
extends CanvasLayer
## Dicas do tutorial na tela: uma de cada vez, ao lado, sem parar o jogo e sem pedir botão. Ninguém
## perde a vez por causa delas. Ver `docs/TUTORIAL_DESIGN.md`.
##
## Uma dica só conta como vista quando aparece. Se houver dicas demais de uma vez, as que sobram
## esperam a próxima vez que a mecânica aparecer.

## Dicas na fila, além da que está na tela.
const MAX_WAITING := 2
const VOICE := {"book": TipCatalog.DIRECTORY, "priority": "low", "duck": "soft"}
const _SLIDE := 60.0
const _TOP := 168.0
const _LOW_MARGIN := 24.0
const _MOVE_DURATION := 0.3
## Mais tempo do que uma legenda, porque a dica divide a atenção com o jogo.
const _READING_FACTOR := 1.4
const _EXTRA_TIME := 1.5

var _story: Story
## Diz se a dica pode aparecer agora. Sem ela, sempre pode.
var _can_show := func() -> bool: return true
## Na luta, o cartão desce para o canto de baixo, sobre o registro, e deixa o campo livre.
var _is_low := func() -> bool: return false
## Dicas à espera, cada uma com `tip` e `readers`.
var _waiting: Array[Dictionary] = []
var _shown := ""
var _speech: Speech
var _tween: Tween

@onready var _card: PanelContainer = %Card
@onready var _heading_label: Label = %HeadingLabel
@onready var _title_label: Label = %TitleLabel
@onready var _text_label: Label = %TextLabel
@onready var _readers_label: Label = %ReadersLabel
@onready var _right := _card.offset_right


func _ready() -> void:
	_card.hide()
	GameEvents.published.connect(_on_event_published)


func _exit_tree() -> void:
	_stop_voice()


func setup(story: Story, can_show: Callable, is_low := Callable()) -> void:
	if is_low.is_valid():
		_is_low = is_low
	_story = story
	_can_show = can_show


## A dica que está na tela, ou vazio.
func get_shown() -> String:
	return _shown


## Tira a dica da tela e esvazia a fila. As que não apareceram continuam sem ser vistas.
func clear() -> void:
	_waiting.clear()
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_finish()


func list_waiting() -> Array[String]:
	var tips: Array[String] = []
	for entry in _waiting:
		tips.append(entry.tip)
	return tips


func _process(_delta: float) -> void:
	if not _can_show.call():
		if _card.visible:
			_card.hide()
			_tween.pause()
			_stop_voice()
		return
	if not _shown.is_empty() and not _card.visible:
		_card.show()
		_tween.play()
	elif _shown.is_empty() and not _waiting.is_empty():
		_show_next()


func _on_event_published(event: GameEvent) -> void:
	if _story == null or _story.campaign == null:
		return
	for tip_id in TipTriggers.list(event, _story):
		_ask(tip_id)


func _ask(tip_id: String) -> void:
	if tip_id == _shown or tip_id in list_waiting() or _waiting.size() >= MAX_WAITING:
		return
	var players: Array[int] = []
	for slot in PlayerRoster.get_present_slots():
		if _story.heroes.has(slot.index):
			players.append(slot.index)
	var readers := _story.tutorial.list_readers(tip_id, players)
	if not readers.is_empty():
		_waiting.append({"tip": tip_id, "readers": readers})


func _show_next() -> void:
	var entry: Dictionary = _waiting.pop_front()
	var tip := TipCatalog.find(entry.tip)
	_shown = entry.tip
	_story.tutorial.mark_seen(entry.tip, entry.readers)
	var text := TipCatalog.get_text(entry.tip)
	_heading_label.text = "Dica"
	_title_label.text = tip.title
	_text_label.text = text
	_readers_label.text = _describe_readers(entry.readers)
	_readers_label.visible = not _readers_label.text.is_empty()
	var duration := Speech.get_reading_time(text) * _READING_FACTOR + _EXTRA_TIME
	if tip.important and not NarrationManager.is_speaking():
		_speech = NarrationManager.say(text, VOICE)
		if _speech.has_voice():
			duration = maxf(duration, _speech.duration + _EXTRA_TIME)
	_card.reset_size()
	_place_card()
	_card.show()
	_move(1.0)
	_card.modulate.a = 0.0
	_tween = create_tween()
	_tween.tween_method(_move, 1.0, 0.0, _MOVE_DURATION).set_ease(Tween.EASE_OUT).set_trans(
		Tween.TRANS_BACK
	)
	_tween.parallel().tween_property(_card, "modulate:a", 1.0, _MOVE_DURATION)
	_tween.tween_interval(duration)
	_tween.tween_property(_card, "modulate:a", 0.0, _MOVE_DURATION)
	_tween.tween_callback(_finish)


## Quando nem todos leem a dica, ela diz para quem é: os outros escolheram menos ajuda.
func _describe_readers(readers: Array[int]) -> String:
	var present := PlayerRoster.get_present_slots().filter(
		func(slot: PlayerSlot) -> bool: return _story.heroes.has(slot.index)
	)
	if readers.size() >= present.size():
		return ""
	var labels: Array[String] = []
	for player in readers:
		labels.append(PlayerRoster.get_slots()[player].get_label())
	return "Para %s" % BattleTexts.join(labels)


func _finish() -> void:
	_stop_voice()
	_card.hide()
	_shown = ""


func _stop_voice() -> void:
	if _speech != null and not _speech.is_over():
		NarrationManager.stop(_speech)
	_speech = null


## Distância até o lugar, de 0 a 1.
func _move(distance: float) -> void:
	var width := _card.size.x
	_card.offset_right = _right + distance * _SLIDE
	_card.offset_left = _card.offset_right - width


func _place_card() -> void:
	var top := _TOP
	if _is_low.call():
		top = get_viewport().get_visible_rect().size.y - _LOW_MARGIN - _card.get_combined_minimum_size().y
	_card.offset_top = top
	_card.offset_bottom = top
