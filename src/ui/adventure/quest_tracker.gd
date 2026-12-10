class_name QuestTracker
extends VBoxContainer
## Acompanhamento no canto da tela: a missão acompanhada, o que falta fazer nela e onde.
##
## O grupo escolhe a missão no diário. Sem escolha, vale a principal mais recente.

const _MAX_OBJECTIVES := 3
const _WAY_COLOR := Color(1.0, 0.86, 0.45)
const _LOST_COLOR := Color(1.0, 0.7, 0.3)

## Verdadeiro depois de muito tempo sem avanço: o caminho pisca e a ajuda do mestre é lembrada.
var is_lost := false:
	set(value):
		if value != is_lost:
			is_lost = value
			_refresh()
## Folga do fundo escuro em volta do texto.
const _PADDING := 12.0

var _story: Story
## Missão exibida, ou vazio.
var _quest_id := ""
var _way_label: Label
var _time := 0.0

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


func _process(delta: float) -> void:
	if _way_label == null or not is_lost:
		return
	_time += delta
	_way_label.modulate.a = 0.6 + 0.4 * absf(sin(_time * 3.0))


func _on_event_published(event: GameEvent) -> void:
	match event.type:
		GameEvent.QUEST_STARTED, GameEvent.OBJECTIVE_COMPLETED, GameEvent.OBJECTIVE_REVEALED, \
		GameEvent.QUEST_COMPLETED, GameEvent.QUEST_FAILED, GameEvent.CHECKPOINT_RESTORED, \
		GameEvent.MAP_ENTERED, GameEvent.ADVENTURE_RESUMED, GameEvent.QUEST_TRACKED, \
		GameEvent.DIALOGUE_ENDED:
			_refresh()


func _refresh() -> void:
	if _story == null:
		return
	_quest_id = _story.guide.get_tracked_quest()
	_hint_label.text = "%s: diário    %s: mochila    %s: magias" % [
		PlayerRoster.get_button_names(MenuInput.Command.JOURNAL),
		PlayerRoster.get_button_names(MenuInput.Command.INVENTORY),
		PlayerRoster.get_button_names(MenuInput.Command.PREVIOUS),
	]
	if is_lost:
		_hint_label.text = "Perdidos? Pausa: Ajuda do mestre    " + _hint_label.text
	_way_label = null
	_name_label.visible = not _quest_id.is_empty()
	for label in _objective_labels.get_children():
		_objective_labels.remove_child(label)
		label.queue_free()
	queue_redraw()
	if _quest_id.is_empty():
		return
	var quest := _story.campaign.find_quest(_quest_id)
	var others := _story.guide.list_active_quests().size() - 1
	_name_label.text = "◆ %s" % quest.name
	if others > 0:
		_name_label.text += "  (+%d no diário)" % others
	var objectives := _story.guide.list_objectives(_quest_id)
	for objective: Dictionary in objectives.slice(0, _MAX_OBJECTIVES):
		_add_line("• %s" % QuestTexts.get_objective(objective))
	if objectives.size() > _MAX_OBJECTIVES:
		_add_line("e mais %d no diário" % (objectives.size() - _MAX_OBJECTIVES))
	if not objectives.is_empty():
		var way := _story.guide.describe_way(objectives[0])
		if not way.is_empty():
			_way_label = _add_line("➜ %s" % way)
			_way_label.self_modulate = _LOST_COLOR if is_lost else _WAY_COLOR


func _add_line(text: String) -> Label:
	var label := Label.new()
	label.theme_type_variation = &"BackdropLabel"
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.text = text
	_objective_labels.add_child(label)
	return label
