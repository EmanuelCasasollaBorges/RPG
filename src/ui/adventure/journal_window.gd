class_name JournalWindow
extends AdventureWindow
## Diário do grupo: as missões, com os objetivos, as anotações e os testes. Qualquer um folheia.
##
## Uma missão com muito texto ocupa várias páginas, e descer passa por todas antes da próxima.

enum Tab { QUESTS, NOTES, CHECKS }

const _ROW_SCENE := preload("res://src/ui/common/menu_row.tscn")
const _TAB_NAMES: Dictionary[Tab, String] = {
	Tab.QUESTS: "Missões", Tab.NOTES: "Anotações", Tab.CHECKS: "Testes"
}
const _EMPTY_TEXTS: Dictionary[Tab, String] = {
	Tab.QUESTS: "O grupo ainda não aceitou nenhuma missão.",
	Tab.NOTES: "Nada anotado ainda.",
	Tab.CHECKS: "Ninguém rolou os dados ainda.",
}
const _SELECTED_TAB_COLOR := Color(0.75, 0.29, 0.29)
const _TAB_COLOR := Color(0.62, 0.5, 0.36)
const _CLOSED_COLOR := Color(1, 1, 1, 0.65)
## Quantas missões cabem na lista de uma vez.
const _VISIBLE_ROWS := 8
const _NOTE_STYLE := &"InkLabel"


## Parte de uma aba que cabe na tela. Cada linha é um par de texto e estilo.
class Page:
	var quest_id := ""
	var lines: Array[Array] = []

	func _init(of_quest: String) -> void:
		quest_id = of_quest


var _story: Story
var _tab := Tab.QUESTS
## Missões que já começaram: primeiro as que estão em andamento.
var _quest_ids: Array[String] = []
var _pages: Dictionary[Tab, Array] = {}
## Página aberta em cada aba.
var _cursors: Dictionary[Tab, int] = {}

@onready var _quests_page: Control = %QuestsPage
## Serve às anotações e aos testes, que são só texto.
@onready var _notes_page: Control = %NotesPage
@onready var _tab_ribbons: Dictionary[Tab, PanelContainer] = {
	Tab.QUESTS: %QuestsTab, Tab.NOTES: %NotesTab, Tab.CHECKS: %ChecksTab
}
@onready var _row_box: VBoxContainer = %Rows
@onready var _name_label: Label = %NameLabel
@onready var _state_label: Label = %StateLabel
@onready var _detail_box: VBoxContainer = %Details
@onready var _note_box: VBoxContainer = %Notes
@onready var _empty_label: Label = %EmptyLabel
@onready var _page_label: Label = %PageLabel
@onready var _time_label: Label = %TimeLabel


func _ready() -> void:
	super()
	for tab in _tab_ribbons:
		_tab_ribbons[tab].gui_input.connect(_on_tab_input.bind(tab))


func open(story: Story) -> void:
	_story = story
	_quest_ids = _sort_quests(story.get_started_quests())
	var quest_pages: Array[Page] = []
	for quest_id in _quest_ids:
		var lines := _list_quest_lines(story.campaign.find_quest(quest_id))
		quest_pages.append_array(_split(lines, _detail_box, quest_id))
	var notes: Array[Array] = []
	for note in story.get_journal():
		notes.push_front([note, _NOTE_STYLE])
	_pages = {
		Tab.QUESTS: quest_pages,
		Tab.NOTES: _split(notes, _note_box),
		Tab.CHECKS: _split(_list_check_lines(), _note_box),
	}
	_cursors = {Tab.QUESTS: 0, Tab.NOTES: 0, Tab.CHECKS: 0}
	_time_label.text = "" if story.campaign.clock == null else TimeTexts.get_moment(story.clock)
	_show_tab(Tab.QUESTS)
	_show_for(null)


func _get_opening_sound() -> String:
	return "book_open"


func _execute(command: MenuInput.Command) -> void:
	match command:
		MenuInput.Command.LEFT:
			_show_tab(maxi(_tab - 1, 0) as Tab)
		MenuInput.Command.RIGHT:
			_show_tab(mini(_tab + 1, Tab.size() - 1) as Tab)
		MenuInput.Command.UP:
			_show_page(_cursors[_tab] - 1)
		MenuInput.Command.DOWN:
			_show_page(_cursors[_tab] + 1)
		MenuInput.Command.CONFIRM, MenuInput.Command.BACK, MenuInput.Command.JOURNAL:
			_close()


func _get_hint(confirm: String) -> String:
	return "Direções: folhear    %s: fechar" % confirm


func _show_tab(tab: Tab) -> void:
	if tab != _tab:
		MenuSounds.say(MenuSounds.PAGE)
	_tab = tab
	_quests_page.visible = tab == Tab.QUESTS and not _pages[tab].is_empty()
	_notes_page.visible = tab != Tab.QUESTS and not _pages[tab].is_empty()
	for other in _tab_ribbons:
		_tab_ribbons[other].self_modulate = _SELECTED_TAB_COLOR if other == tab else _TAB_COLOR
		var label: Label = _tab_ribbons[other].get_child(0)
		label.text = "› %s ‹" % _TAB_NAMES[other] if other == tab else _TAB_NAMES[other]
	_empty_label.visible = _pages[tab].is_empty()
	_empty_label.text = _EMPTY_TEXTS[tab]
	_show_page(_cursors[tab])


func _show_page(index: int) -> void:
	var pages := _pages[_tab]
	_page_label.text = ""
	if pages.is_empty():
		return
	index = clampi(index, 0, pages.size() - 1)
	if index != _cursors[_tab]:
		MenuSounds.say(MenuSounds.PAGE)
	_cursors[_tab] = index
	if pages.size() > 1:
		_page_label.text = "Página %d de %d" % [_cursors[_tab] + 1, pages.size()]
	var page: Page = pages[_cursors[_tab]]
	if _tab == Tab.QUESTS:
		_show_quest(_story.campaign.find_quest(page.quest_id))
	_fill(_detail_box if _tab == Tab.QUESTS else _note_box, page.lines)


func _show_quest(quest: Quest) -> void:
	_name_label.text = quest.name
	_state_label.text = "%s · %s" % [
		QuestTexts.get_kind_name(quest),
		QuestTexts.get_state_name(_story.get_quest_state(quest.id)).to_lower(),
	]
	_clear(_row_box)
	var selected := _quest_ids.find(quest.id)
	var first := maxi(selected - _VISIBLE_ROWS + 1, 0)
	for index in range(first, mini(first + _VISIBLE_ROWS, _quest_ids.size())):
		var row: MenuRow = _ROW_SCENE.instantiate()
		_row_box.add_child(row)
		row.set_title(_story.campaign.find_quest(_quest_ids[index]).name)
		row.wrap_title(2)
		row.is_selected = index == selected
		row.clicked.connect(_on_row_clicked.bind(_quest_ids[index]))
		if _story.get_quest_state(_quest_ids[index]) != QuestLog.ACTIVE:
			row.modulate = _CLOSED_COLOR


func _list_quest_lines(quest: Quest) -> Array[Array]:
	var lines: Array[Array] = [[quest.description, &"InkLabel"]]
	for objective in _story.get_open_objectives(quest.id):
		lines.append(["• %s" % QuestTexts.get_objective(objective), &"InkStrongLabel"])
	var done: Array = quest.objectives.filter(func(objective: Dictionary) -> bool:
		return _story.is_objective_done(quest.id, objective.id)
	)
	if not done.is_empty():
		lines.append(["Já feito", &"InkTitleLabel"])
	for objective: Dictionary in done:
		lines.append(["• %s" % objective.text, &"InkLabel"])
	if quest.reward != null and _story.get_quest_state(quest.id) == QuestLog.COMPLETED:
		lines.append(["Recompensa: %s" % QuestTexts.get_reward(quest.reward), &"InkStrongLabel"])
	return lines


## Cada teste em um só bloco, para não ser cortado entre páginas. O mais novo vem antes.
func _list_check_lines() -> Array[Array]:
	var lines: Array[Array] = []
	for entry in _story.get_check_history():
		var check: Dictionary = _story.campaign.checks[entry.check]
		var texts := PackedStringArray([
			"%s: %s" % [check.name, "sucesso" if entry.passed else "falha"],
			CheckTexts.get_rule(
				entry.results[0].title, check.who == "group", check.difficulty,
				not _story.campaign.shows_difficulty(check.id)
			),
			"; ".join(entry.results.map(CheckTexts.get_entry)),
		])
		lines.push_front(["\n".join(texts), _NOTE_STYLE])
	return lines


## Divide as linhas em páginas que cabem em `box`, sem cortar nenhuma ao meio.
func _split(lines: Array[Array], box: Container, quest_id := "") -> Array[Page]:
	var pages: Array[Page] = []
	var room := 0.0
	for line in lines:
		var height := _measure(line[0], line[1], box.custom_minimum_size.x)
		height += box.get_theme_constant("separation")
		if pages.is_empty() or height > room:
			pages.append(Page.new(quest_id))
			room = box.custom_minimum_size.y
		pages[-1].lines.append(line)
		room -= height
	return pages


func _measure(text: String, style: StringName, width: float) -> float:
	return get_theme_font("font", style).get_multiline_string_size(
		text, HORIZONTAL_ALIGNMENT_LEFT, width, get_theme_font_size("font_size", style), -1,
		TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE
	).y


func _fill(box: Container, lines: Array[Array]) -> void:
	_clear(box)
	for line in lines:
		var label := Label.new()
		label.theme_type_variation = line[1]
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.text = line[0]
		box.add_child(label)


func _clear(box: Container) -> void:
	for child in box.get_children():
		box.remove_child(child)
		child.queue_free()


## Primeiro as que estão em andamento, com as principais na frente; depois as encerradas. A mais
## nova vem antes em cada grupo.
func _sort_quests(quest_ids: Array[String]) -> Array[String]:
	var groups: Array[Array] = [[], [], []]
	for quest_id in quest_ids:
		var is_active := _story.get_quest_state(quest_id) == QuestLog.ACTIVE
		var is_main := _story.campaign.find_quest(quest_id).is_main
		groups[(0 if is_main else 1) if is_active else 2].push_front(quest_id)
	var sorted: Array[String] = []
	for group in groups:
		sorted.append_array(group)
	return sorted


func _on_row_clicked(quest_id: String) -> void:
	if not _accepts_mouse():
		return
	for index: int in _pages[Tab.QUESTS].size():
		if _pages[Tab.QUESTS][index].quest_id == quest_id:
			_show_page(index)
			return


func _on_tab_input(event: InputEvent, tab: Tab) -> void:
	var click := event as InputEventMouseButton
	if click != null and click.pressed and _accepts_mouse():
		_show_tab(tab)
