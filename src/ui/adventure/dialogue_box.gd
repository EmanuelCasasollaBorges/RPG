class_name DialogueBox
extends AdventureWindow
## Janela de conversa. Todos leem, mas só quem iniciou a conversa responde.
##
## Uma fala longa é dividida em páginas, com as respostas na última. Assim a letra continua
## grande e a janela não cobre o grupo.

const _ROW_SCENE := preload("res://src/ui/common/menu_row.tscn")
const _LINES_PER_PAGE := 3

var _runner: DialogueRunner
## Partes da fala atual e qual delas está na tela.
var _pages: Array[String] = []
var _page := 0
var _rows: Array[MenuRow] = []
var _cursor := 0
var _ballots: Dictionary[int, int] = {}
var _is_tied := false

@onready var _stage: Control = %Stage
@onready var _visual: CharacterVisual = %CharacterVisual
@onready var _name_label: Label = %NameLabel
@onready var _player_banner: PanelContainer = %PlayerBanner
@onready var _player_label: Label = %PlayerLabel
@onready var _text_label: Label = %TextLabel
@onready var _option_box: VBoxContainer = %Options
@onready var _page_label: Label = %PageLabel


func _ready() -> void:
	super()
	_stage.resized.connect(_center_portrait)


## Exibe uma conversa já iniciada, respondida pelo jogador da vaga.
func open(runner: DialogueRunner, npc_sheet: CharacterSheet, slot: PlayerSlot) -> void:
	_runner = runner
	_visual.display(npc_sheet)
	_show_title(_name_label, npc_sheet.character_name)
	_show_node()
	_show_for(slot)


func _show_node() -> void:
	_ballots.clear()
	_is_tied = false
	_pages = TextPages.split(_runner.text, _text_label, _LINES_PER_PAGE)
	_show_page(0)


func _show_page(page: int) -> void:
	_page = page
	_text_label.text = _pages[page]
	_page_label.text = "Página %d de %d" % [page + 1, _pages.size()] if _pages.size() > 1 else ""
	if not _is_last_page():
		_show_rows(["Continuar"])
	elif _runner.options.is_empty():
		_show_rows(["Continuar" if _runner.has_next else "Encerrar"])
	else:
		_show_rows(_runner.options)
	_refresh_player()


func _is_last_page() -> bool:
	return _page == _pages.size() - 1


func _show_rows(titles: Array[String]) -> void:
	for row in _rows:
		_option_box.remove_child(row)
		row.queue_free()
	_rows.clear()
	for index in titles.size():
		var row: MenuRow = _ROW_SCENE.instantiate()
		_rows.append(row)
		_option_box.add_child(row)
		row.set_title(titles[index])
		row.wrap_title()
		row.clicked.connect(_on_row_clicked.bind(index))
	_select(0)


func _execute(command: MenuInput.Command) -> void:
	match command:
		MenuInput.Command.UP:
			_select(wrapi(_cursor - 1, 0, _rows.size()))
		MenuInput.Command.DOWN:
			_select(wrapi(_cursor + 1, 0, _rows.size()))
		MenuInput.Command.CONFIRM:
			_confirm()


func _on_row_clicked(index: int) -> void:
	if _is_voting():
		var slot := PlayerRoster.find_commanded_by(InputDevice.KEYBOARD)
		if slot in GroupVote.list_voters():
			_select(index)
			_vote(slot)
		return
	if _accepts_mouse():
		_select(index)
		_confirm()


func _select(index: int) -> void:
	_cursor = index
	for row_index in _rows.size():
		_rows[row_index].is_selected = row_index == index


func _confirm() -> void:
	if not _is_last_page():
		_show_page(_page + 1)
		return
	if _runner.options.is_empty():
		_runner.advance()
	else:
		_runner.choose(_cursor)
	if not _runner.is_waiting:
		_show_progress()


func _is_voting() -> bool:
	return _is_last_page() and _runner.needs_vote


func _execute_for(slot: PlayerSlot, command: MenuInput.Command) -> void:
	if not _is_voting():
		super(slot, command)
	elif slot in GroupVote.list_voters():
		if command == MenuInput.Command.CONFIRM:
			_vote(slot)
		else:
			_execute(command)


func _vote(slot: PlayerSlot) -> void:
	_ballots[slot.index] = _cursor
	_is_tied = false
	_count_ballots()


func _count_ballots() -> void:
	var voters := GroupVote.list_voters()
	var counts: Dictionary[int, int] = {}
	for voter in voters:
		if not _ballots.has(voter.index):
			_refresh_player()
			return
		var option := _ballots[voter.index]
		counts[option] = counts.get(option, 0) + 1
	if counts.is_empty():
		return
	var highest: int = counts.values().max()
	var winners := counts.keys().filter(func(option: int) -> bool: return counts[option] == highest)
	_ballots.clear()
	if winners.size() == 1:
		_select(winners[0])
		_confirm()
	else:
		_is_tied = true
		_refresh_player()


func _on_slots_changed() -> void:
	if visible and _runner != null and _is_voting():
		var voters := GroupVote.list_voters()
		for player in _ballots.keys():
			if not voters.any(func(slot: PlayerSlot) -> bool: return slot.index == player):
				_ballots.erase(player)
		if not _ballots.is_empty():
			_count_ballots()
	super()


## Retoma a conversa depois do teste que ela pediu.
func resume() -> void:
	_runner.resume()
	_appear(_slot)
	_show_progress()


## Verdadeiro se a conversa espera o fim de um teste.
func is_waiting() -> bool:
	return visible and _runner.is_waiting


func _show_progress() -> void:
	if _runner.is_finished:
		_close()
	else:
		_show_node()


func _get_hint(confirm: String) -> String:
	if _is_voting():
		if _is_tied:
			return "Empate · conversem e votem novamente"
		return "%s: votar · %d/%d" % [
			PlayerRoster.get_button_names(MenuInput.Command.CONFIRM),
			_ballots.size(), GroupVote.list_voters().size(),
		]
	return "%s: confirmar" % confirm


## Mostra também quem responde.
func _refresh_player() -> void:
	if _slot == null:
		return
	super()
	if _is_voting():
		_hint_label.text = _get_hint("")
		_player_banner.self_modulate = Color.WHITE
		_player_label.text = "Decisão do grupo"
		return
	_player_banner.self_modulate = _slot.get_color()
	_player_label.text = "%s responde: %s" % [_slot.get_label(), _slot.sheet.character_name]


func _center_portrait() -> void:
	_visual.position = _stage.size / 2.0 - CharacterVisual.CENTER * _visual.scale
