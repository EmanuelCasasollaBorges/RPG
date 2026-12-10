class_name JournalWindow
extends AdventureWindow
## Diário do grupo: a jornada até aqui, as missões, com os objetivos, as anotações, os testes, o que o
## mestre já narrou e o guia, com as dicas do jogo. Qualquer um folheia.
##
## Um item com muito texto ocupa várias páginas, e descer passa por todas antes do próximo.

## O grupo quer ver e ouvir de novo uma narração.
signal replay_requested(narration_id: String)
## O grupo quer ouvir o mestre contar o que aconteceu até agora.
signal recap_requested

enum Tab { JOURNEY, QUESTS, NOTES, CHECKS, TALES, GUIDE }

const _ROW_SCENE := preload("res://src/ui/common/menu_row.tscn")
const _TAB_NAMES: Dictionary[Tab, String] = {
	Tab.JOURNEY: "Nossa Jornada", Tab.QUESTS: "Missões", Tab.NOTES: "Anotações",
	Tab.CHECKS: "Testes", Tab.TALES: "Narrações",
	Tab.GUIDE: "Guia",
}
const _EMPTY_TEXTS: Dictionary[Tab, String] = {
	Tab.JOURNEY: "A jornada mal começou.",
	Tab.QUESTS: "O grupo ainda não aceitou nenhuma missão.",
	Tab.NOTES: "Nada anotado ainda.",
	Tab.CHECKS: "Ninguém rolou os dados ainda.",
	Tab.TALES: "O mestre ainda não contou nada.",
	Tab.GUIDE: "Nenhuma dica disponível.",
}
## As abas com uma lista ao lado. As outras são só texto.
const _LIST_TABS: Array[Tab] = [Tab.QUESTS, Tab.TALES, Tab.GUIDE]
## Letras do começo de uma narração sem título, na lista.
const _MAX_TITLE_LENGTH := 44
const _SELECTED_TAB_COLOR := Color(0.75, 0.29, 0.29)
const _TAB_COLOR := Color(0.62, 0.5, 0.36)
const _CLOSED_COLOR := Color(1, 1, 1, 0.65)
## Quantos itens cabem na lista de uma vez.
const _VISIBLE_ROWS := 8
const _NOTE_STYLE := &"InkLabel"


## Parte de uma aba que cabe na tela. Cada linha é um par de texto e estilo.
class Page:
	## Missão ou narração, ou vazio nas abas sem lista.
	var entry_id := ""
	var lines: Array = []

	func _init(of_entry: String, shown_lines: Array) -> void:
		entry_id = of_entry
		lines = shown_lines


var _story: Story
var _tab := Tab.QUESTS
## Itens das abas com lista. As missões em andamento vêm primeiro.
var _entries: Dictionary[Tab, Array] = {}
var _pages: Dictionary[Tab, Array] = {}
## Página aberta em cada aba.
var _cursors: Dictionary[Tab, int] = {}

## Serve às abas com lista.
@onready var _quests_page: Control = %QuestsPage
@onready var _notes_page: Control = %NotesPage
@onready var _tab_ribbons: Dictionary[Tab, PanelContainer] = {
	Tab.JOURNEY: %JourneyTab, Tab.QUESTS: %QuestsTab, Tab.NOTES: %NotesTab, Tab.CHECKS: %ChecksTab,
	Tab.TALES: %TalesTab,
	Tab.GUIDE: %GuideTab,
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
	_entries = {
		Tab.QUESTS: _sort_quests(story.get_started_quests()), Tab.TALES: story.get_told(),
		Tab.GUIDE: TipCatalog.get_ids(),
	}
	_entries[Tab.TALES].reverse()
	var quest_pages: Array[Page] = []
	for quest_id: String in _entries[Tab.QUESTS]:
		var lines := _list_quest_lines(story.campaign.find_quest(quest_id))
		quest_pages.append_array(_split(lines, _detail_box, quest_id))
	var tale_pages: Array[Page] = []
	for narration_id: String in _entries[Tab.TALES]:
		var lines: Array[Array] = []
		for paragraph: String in story.campaign.narrations[narration_id].text.split("\n\n"):
			lines.append([paragraph, _NOTE_STYLE])
		tale_pages.append_array(_split(lines, _detail_box, narration_id))
	var guide_pages: Array[Page] = []
	for tip_id: String in _entries[Tab.GUIDE]:
		var tip_lines: Array[Array] = [[TipCatalog.get_text(tip_id), _NOTE_STYLE]]
		guide_pages.append_array(_split(tip_lines, _detail_box, tip_id))
	var notes: Array[Array] = []
	for note in story.get_journal():
		notes.push_front([note, _NOTE_STYLE])
	_pages = {
		Tab.JOURNEY: _split(Journey.list_lines(story), _note_box),
		Tab.QUESTS: quest_pages,
		Tab.NOTES: _split(notes, _note_box),
		Tab.CHECKS: _split(_list_check_lines(), _note_box),
		Tab.TALES: tale_pages,
		Tab.GUIDE: guide_pages,
	}
	_cursors = {
		Tab.JOURNEY: 0, Tab.QUESTS: 0, Tab.NOTES: 0, Tab.CHECKS: 0, Tab.TALES: 0, Tab.GUIDE: 0
	}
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
		MenuInput.Command.CONFIRM:
			if _has_tale():
				replay_requested.emit(_pages[_tab][_cursors[_tab]].entry_id)
			elif _tab == Tab.JOURNEY:
				recap_requested.emit()
			elif _can_track():
				_story.track_quest(_pages[_tab][_cursors[_tab]].entry_id)
				MenuSounds.touch()
				_show_page(_cursors[_tab])
				_refresh_player()
			else:
				_close()
		MenuInput.Command.BACK, MenuInput.Command.JOURNAL:
			_close()


func _get_hint(confirm: String) -> String:
	if _has_tale():
		return "Direções: folhear    %s: contar de novo    %s: fechar" % [
			confirm, _get_button_names(MenuInput.Command.JOURNAL)
		]
	if _tab == Tab.JOURNEY:
		return "Direções: folhear    %s: O que aconteceu até agora?    %s: fechar" % [
			confirm, _get_button_names(MenuInput.Command.JOURNAL)
		]
	if _can_track():
		return "Direções: folhear    %s: acompanhar esta missão    %s: fechar" % [
			confirm, _get_button_names(MenuInput.Command.JOURNAL)
		]
	return "Direções: folhear    %s: fechar" % confirm


## Verdadeiro se a missão aberta está em andamento e não é a acompanhada.
func _can_track() -> bool:
	if _tab != Tab.QUESTS or _pages[_tab].is_empty():
		return false
	var quest_id: String = _pages[_tab][_cursors[_tab]].entry_id
	return (
		_story.get_quest_state(quest_id) == QuestLog.ACTIVE
		and _story.guide.get_tracked_quest() != quest_id
	)


func _has_tale() -> bool:
	return _tab == Tab.TALES and not _pages[_tab].is_empty()


func _show_tab(tab: Tab) -> void:
	if tab != _tab:
		MenuSounds.say(MenuSounds.PAGE)
	_tab = tab
	_quests_page.visible = tab in _LIST_TABS and not _pages[tab].is_empty()
	_notes_page.visible = tab not in _LIST_TABS and not _pages[tab].is_empty()
	for other in _tab_ribbons:
		_tab_ribbons[other].self_modulate = _SELECTED_TAB_COLOR if other == tab else _TAB_COLOR
		var label: Label = _tab_ribbons[other].get_child(0)
		label.text = "› %s ‹" % _TAB_NAMES[other] if other == tab else _TAB_NAMES[other]
	_empty_label.visible = _pages[tab].is_empty()
	_empty_label.text = _EMPTY_TEXTS[tab]
	_show_page(_cursors[tab])
	_refresh_player()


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
		var quest := _story.campaign.find_quest(page.entry_id)
		_name_label.text = quest.name
		_state_label.text = "%s · %s" % [
			QuestTexts.get_kind_name(quest),
			QuestTexts.get_state_name(_story.get_quest_state(quest.id)).to_lower(),
		]
		if _story.guide.get_tracked_quest() == quest.id:
			_state_label.text += " · acompanhada"
	elif _tab == Tab.TALES:
		var narration: Dictionary = _story.campaign.narrations[page.entry_id]
		_name_label.text = "O Mestre" if narration.title.is_empty() else narration.title
		_state_label.text = "Narração" if narration.shots.is_empty() else "Cena"
	elif _tab == Tab.GUIDE:
		var tip := TipCatalog.find(page.entry_id)
		_name_label.text = tip.title
		_state_label.text = "Regras do RPG" if tip.level == "rules" else "Como se joga"
	if _tab in _LIST_TABS:
		_show_rows(page.entry_id)
	TextPages.show_lines(page.lines, _detail_box if _tab in _LIST_TABS else _note_box)


func _show_rows(selected_id: String) -> void:
	for row in _row_box.get_children():
		_row_box.remove_child(row)
		row.queue_free()
	var entries := _entries[_tab]
	var selected := entries.find(selected_id)
	var first := maxi(selected - _VISIBLE_ROWS + 1, 0)
	for index in range(first, mini(first + _VISIBLE_ROWS, entries.size())):
		var row: MenuRow = _ROW_SCENE.instantiate()
		_row_box.add_child(row)
		row.set_title(_get_entry_name(entries[index]))
		row.wrap_title(2)
		row.is_selected = index == selected
		row.clicked.connect(_on_row_clicked.bind(entries[index]))
		if _tab == Tab.QUESTS and _story.get_quest_state(entries[index]) != QuestLog.ACTIVE:
			row.modulate = _CLOSED_COLOR


## Uma narração sem título é lembrada pelas primeiras palavras.
func _get_entry_name(entry_id: String) -> String:
	if _tab == Tab.QUESTS:
		return _story.campaign.find_quest(entry_id).name
	if _tab == Tab.GUIDE:
		return TipCatalog.find(entry_id).title
	var narration: Dictionary = _story.campaign.narrations[entry_id]
	if not narration.title.is_empty():
		return narration.title
	var text: String = narration.text.get_slice("\n", 0)
	if text.length() <= _MAX_TITLE_LENGTH:
		return text
	return "%s…" % text.left(text.rfind(" ", _MAX_TITLE_LENGTH)).rstrip(" ,.;:")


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
func _split(lines: Array[Array], box: Container, entry_id := "") -> Array[Page]:
	var pages: Array[Page] = []
	for page_lines in TextPages.split_lines(lines, box, box.custom_minimum_size.y):
		pages.append(Page.new(entry_id, page_lines))
	return pages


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


func _on_row_clicked(entry_id: String) -> void:
	if not _accepts_mouse():
		return
	for index: int in _pages[_tab].size():
		if _pages[_tab][index].entry_id == entry_id:
			_show_page(index)
			return


func _on_tab_input(event: InputEvent, tab: Tab) -> void:
	var click := event as InputEventMouseButton
	if click != null and click.pressed and _accepts_mouse():
		_show_tab(tab)
