class_name QuestTracker
extends VBoxContainer
## Acompanhamento no canto da tela: a missão que mudou por último e o que falta fazer nela.

const _MAX_OBJECTIVES := 3
## Folga do fundo escuro em volta do texto.
const _PADDING := 12.0

var _story: Story
## Missão exibida, ou vazio.
var _quest_id := ""

@onready var _background := get_theme_stylebox("panel", "TrackerPanel")
@onready var _name_label: Label = %NameLabel
@onready var _objective_labels: VBoxContainer = %Objectives
@onready var _hint_label: Label = %HintLabel


func _ready() -> void:
	GameEvents.published.connect(_on_event_published)
	PlayerRoster.slots_changed.connect(_refresh)


func setup(story: Story) -> void:
	_story = story
	_refresh()


## O fundo fica atrás dos textos, que continuam alinhados à margem da TV.
func _draw() -> void:
	if not _quest_id.is_empty():
		draw_style_box(_background, Rect2(Vector2.ZERO, size).grow(_PADDING))


func _on_event_published(event: GameEvent) -> void:
	match event.type:
		GameEvent.QUEST_STARTED, GameEvent.OBJECTIVE_COMPLETED, GameEvent.OBJECTIVE_REVEALED:
			if _story.get_quest_state(event.data.quest) == QuestLog.ACTIVE:
				_quest_id = event.data.quest
			_refresh()
		GameEvent.QUEST_COMPLETED, GameEvent.QUEST_FAILED, GameEvent.CHECKPOINT_RESTORED:
			_refresh()


func _refresh() -> void:
	if _story == null:
		return
	if not _is_active(_quest_id):
		_quest_id = _choose_quest()
	_hint_label.text = "%s: diário    %s: mochila    %s: magias" % [
		PlayerRoster.get_button_names(MenuInput.Command.JOURNAL),
		PlayerRoster.get_button_names(MenuInput.Command.INVENTORY),
		PlayerRoster.get_button_names(MenuInput.Command.PREVIOUS),
	]
	_name_label.visible = not _quest_id.is_empty()
	for label in _objective_labels.get_children():
		_objective_labels.remove_child(label)
		label.queue_free()
	queue_redraw()
	if _quest_id.is_empty():
		return
	_name_label.text = _story.campaign.find_quest(_quest_id).name
	var objectives := _story.get_open_objectives(_quest_id)
	for objective: Dictionary in objectives.slice(0, _MAX_OBJECTIVES):
		_add_line("• %s" % QuestTexts.get_objective(objective))
	if objectives.size() > _MAX_OBJECTIVES:
		_add_line("e mais %d no diário" % (objectives.size() - _MAX_OBJECTIVES))


func _add_line(text: String) -> void:
	var label := Label.new()
	label.theme_type_variation = &"BackdropLabel"
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.text = text
	_objective_labels.add_child(label)


func _is_active(quest_id: String) -> bool:
	return not quest_id.is_empty() and _story.get_quest_state(quest_id) == QuestLog.ACTIVE


## A missão principal mais recente em andamento ou, sem nenhuma, a secundária.
func _choose_quest() -> String:
	var active := _story.get_started_quests().filter(_is_active)
	var main := active.filter(
		func(quest_id: String) -> bool: return _story.campaign.find_quest(quest_id).is_main
	)
	if not main.is_empty():
		return main[-1]
	return "" if active.is_empty() else active[-1]
