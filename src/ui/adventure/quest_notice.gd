class_name QuestNotice
extends PanelContainer
## Notificação do que mudou na história, como uma missão nova. Uma de cada vez, sem parar o jogo.

const _SLIDE := 60.0
const _MOVE_DURATION := 0.3
const _READING_TIME := 2.6

const _COMMON_COLOR := Color(0.62, 0.5, 0.36)
const _GOOD_COLOR := Color(0.36, 0.62, 0.38)
const _BAD_COLOR := Color(0.72, 0.26, 0.24)

var _story: Story
## Avisos à espera, cada um com `heading`, `text`, `color` e `quest`.
var _waiting: Array[Dictionary] = []
var _tween: Tween

@onready var _ribbon: PanelContainer = %Ribbon
@onready var _heading_label: Label = %HeadingLabel
@onready var _text_label: Label = %TextLabel
@onready var _right := offset_right


func _ready() -> void:
	hide()
	GameEvents.published.connect(_on_event_published)


func setup(story: Story) -> void:
	_story = story


func _on_event_published(event: GameEvent) -> void:
	match event.type:
		GameEvent.QUEST_STARTED:
			_announce("Nova missão", _get_quest_name(event), _COMMON_COLOR)
		GameEvent.OBJECTIVE_REVEALED:
			if _story.get_quest_state(event.data.quest) == QuestLog.ACTIVE:
				_announce("Novo objetivo", _get_objective(event), _COMMON_COLOR)
		GameEvent.OBJECTIVE_COMPLETED:
			_announce("Objetivo concluído", _get_objective(event), _GOOD_COLOR, event.data.quest)
		GameEvent.QUEST_COMPLETED:
			# O fim da missão já diz tudo sobre os objetivos dela.
			_waiting = _waiting.filter(
				func(notice: Dictionary) -> bool: return notice.quest != event.data.quest
			)
			_announce("Missão concluída", _get_quest_name(event), _GOOD_COLOR)
		GameEvent.QUEST_FAILED:
			_announce("Missão fracassada", _get_quest_name(event), _BAD_COLOR)
		GameEvent.REWARD_GRANTED:
			var reward := QuestTexts.get_reward(event.data)
			if not reward.is_empty():
				_announce("Recompensa", reward, _GOOD_COLOR)
		# Em um acampamento ou em uma hospedagem, a janela do descanso já contou tudo.
		GameEvent.HEROES_RESTED when _story.resting.get_place().is_empty():
			var is_needed: bool = not event.data.healed.is_empty()
			_announce(
				QuestTexts.get_rest_name(event.data.kind), QuestTexts.get_rest(event.data),
				_GOOD_COLOR if is_needed else _COMMON_COLOR
			)
		GameEvent.REST_ADVISED:
			var what := "dormir" if event.data.kind == Hero.LONG_REST else "parar para respirar"
			_announce("O grupo está cansado", "Dá para %s em: %s" % [what, event.data.name], _COMMON_COLOR)


func _get_quest_name(event: GameEvent) -> String:
	return _story.campaign.find_quest(event.data.quest).name


func _get_objective(event: GameEvent) -> String:
	return _story.campaign.find_quest(event.data.quest).find_objective(event.data.objective).text


func _announce(heading: String, text: String, color: Color, quest_id := "") -> void:
	_waiting.append({"heading": heading, "text": text, "color": color, "quest": quest_id})
	if _tween == null or not _tween.is_valid():
		# Espera o fim do quadro: um só acontecimento pode gerar vários avisos.
		_tween = create_tween()
		_tween.tween_callback(_show_next)


func _show_next() -> void:
	if _waiting.is_empty():
		hide()
		_tween = null
		return
	var notice: Dictionary = _waiting.pop_front()
	_heading_label.text = notice.heading
	_text_label.text = notice.text
	_ribbon.self_modulate = notice.color
	reset_size()
	show()
	_move(1.0)
	modulate.a = 0.0
	_tween = create_tween()
	_tween.tween_method(_move, 1.0, 0.0, _MOVE_DURATION).set_ease(Tween.EASE_OUT).set_trans(
		Tween.TRANS_BACK
	)
	_tween.parallel().tween_property(self, "modulate:a", 1.0, _MOVE_DURATION)
	_tween.tween_interval(_READING_TIME)
	_tween.tween_property(self, "modulate:a", 0.0, _MOVE_DURATION)
	_tween.tween_callback(_show_next)


## Distância até o lugar, de 0 a 1.
func _move(distance: float) -> void:
	var width := size.x
	offset_right = _right + distance * _SLIDE
	offset_left = offset_right - width
