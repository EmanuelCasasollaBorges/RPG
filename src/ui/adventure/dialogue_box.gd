class_name DialogueBox
extends PanelContainer
## Janela de conversa. Todos leem, mas só quem iniciou a conversa responde.
##
## Uma fala longa é dividida em páginas, com as respostas na última. Assim a letra continua
## grande e a janela não cobre o grupo.

signal closed
signal pause_requested

const _ROW_SCENE := preload("res://src/ui/common/menu_row.tscn")
const _LINES_PER_PAGE := 3
## Largura máxima do nome na fita. Um nome maior ocupa mais linhas.
const _MAX_NAME_WIDTH := 460.0

var _runner: DialogueRunner
## Vaga de quem responde.
var _slot: PlayerSlot
## Partes da fala atual e qual delas está na tela.
var _pages: Array[String] = []
var _page := 0
var _rows: Array[MenuRow] = []
var _cursor := 0

@onready var _menu_input: MenuInput = $MenuInput
@onready var _stage: Control = %Stage
@onready var _visual: CharacterVisual = %CharacterVisual
@onready var _name_label: Label = %NameLabel
@onready var _player_banner: PanelContainer = %PlayerBanner
@onready var _player_label: Label = %PlayerLabel
@onready var _text_label: Label = %TextLabel
@onready var _option_box: VBoxContainer = %Options
@onready var _page_label: Label = %PageLabel
@onready var _hint_label: Label = %HintLabel


func _ready() -> void:
	_menu_input.command_issued.connect(_on_command_issued)
	_menu_input.set_active(false)
	_stage.resized.connect(_center_portrait)
	PlayerRoster.slots_changed.connect(_refresh_player)


## Exibe uma conversa já iniciada, respondida pelo jogador da vaga.
func open(runner: DialogueRunner, npc_sheet: CharacterSheet, slot: PlayerSlot) -> void:
	_runner = runner
	_slot = slot
	_visual.display(npc_sheet)
	_show_name(npc_sheet.character_name)
	_refresh_player()
	_show_node()
	show()
	_menu_input.set_active(true)


## A fita do nome tem a largura dele.
func _show_name(npc_name: String) -> void:
	var font := _name_label.get_theme_font("font")
	var font_size := _name_label.get_theme_font_size("font_size")
	var width := font.get_string_size(
		npc_name, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size
	).x
	_name_label.text = npc_name
	_name_label.custom_minimum_size.x = minf(ceilf(width) + 1.0, _MAX_NAME_WIDTH)


func _show_node() -> void:
	_pages = _split_into_pages(_runner.text)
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


func _is_last_page() -> bool:
	return _page == _pages.size() - 1


## Divide a fala sem perder nenhuma palavra.
func _split_into_pages(text: String) -> Array[String]:
	var pages: Array[String] = []
	var rest := text.strip_edges()
	while not rest.is_empty():
		var length := _get_page_length(rest)
		pages.append(rest.left(length).strip_edges())
		rest = rest.substr(length).strip_edges()
	return pages


## Quantas letras do começo do texto cabem em uma página, medidas com a letra e a largura da
## janela. Se não couber tudo, prefere parar no fim de uma frase.
func _get_page_length(text: String) -> int:
	var paragraph := TextParagraph.new()
	paragraph.width = _text_label.custom_minimum_size.x
	paragraph.break_flags = (
		TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE
	)
	paragraph.add_string(
		text, _text_label.get_theme_font("font"), _text_label.get_theme_font_size("font_size")
	)
	if paragraph.get_line_count() <= _LINES_PER_PAGE:
		return text.length()

	var length := paragraph.get_line_range(_LINES_PER_PAGE - 1).y
	var page := text.left(length)
	var sentence_end := 0
	for ending: String in [". ", "! ", "? ", "… ", "\n"]:
		sentence_end = maxi(sentence_end, page.rfind(ending) + 1)
	# Uma página quase vazia seria pior do que uma frase dividida.
	return sentence_end if sentence_end > length / 2.0 else length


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


func _on_command_issued(device_id: int, command: MenuInput.Command) -> void:
	if _is_pause_command(device_id, command):
		pause_requested.emit()
		return
	var is_confirming := command == MenuInput.Command.CONFIRM
	if PlayerRoster.find_commanded_slot(device_id, is_confirming) != _slot:
		return
	match command:
		MenuInput.Command.UP:
			_select(wrapi(_cursor - 1, 0, _rows.size()))
		MenuInput.Command.DOWN:
			_select(wrapi(_cursor + 1, 0, _rows.size()))
		MenuInput.Command.CONFIRM:
			_confirm()


## Os mesmos botões que pausam fora da conversa.
func _is_pause_command(device_id: int, command: MenuInput.Command) -> bool:
	if device_id == InputDevice.KEYBOARD:
		return command == MenuInput.Command.BACK
	return (
		command == MenuInput.Command.START and PlayerRoster.find_by_device(device_id) != null
	)


## O mouse, como o teclado, é do jogador 1.
func _on_row_clicked(index: int) -> void:
	if _slot.accepts_keyboard() and not _slot.is_missing_controller():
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
	if _runner.is_finished:
		_close()
	else:
		_show_node()


func _close() -> void:
	_menu_input.set_active(false)
	hide()
	closed.emit()


## Mostra quem responde e o botão do dispositivo dele, que pode mudar durante a conversa.
func _refresh_player() -> void:
	if _slot == null:
		return
	_player_banner.self_modulate = _slot.get_color()
	_player_label.text = "%s responde: %s" % [_slot.get_label(), _slot.sheet.character_name]
	if _slot.is_missing_controller():
		_hint_label.text = "Esperando um controle"
	else:
		_hint_label.text = "%s: confirmar" % InputDevice.get_button_name(
			_slot.device_id, MenuInput.Command.CONFIRM
		)


func _center_portrait() -> void:
	_visual.position = _stage.size / 2.0 - CharacterVisual.CENTER * _visual.scale
