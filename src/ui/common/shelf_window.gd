class_name ShelfWindow
extends AdventureWindow
## Base das janelas de coleções, como a mochila, a loja e o grimório: abas, um painel ao lado, os
## espaços no meio e, à direita, os detalhes e o que fazer com o que está escolhido.
##
## A janela só mostra e pede. Quem confere e muda são `PartyGoods`, `Market` e `PartyMagic`. Cada tipo
## de janela diz o que lista e que ações oferece.

enum Focus { TABS, SIDE, CELLS, ACTIONS }

const _ROW_SCENE := preload("res://src/ui/common/menu_row.tscn")
const _SELECTED_TAB_COLOR := Color(0.75, 0.29, 0.29)
const _TAB_COLOR := Color(0.62, 0.5, 0.36)
const _ACTION_VALUE_WIDTH := 168.0

var _story: Story
var _focus := Focus.CELLS
var _tab := 0
## O que a aba mostra. Os campos de cada um são assunto de cada janela.
var _entries: Array[Dictionary] = []
var _cursor := 0
var _first_row := 0
var _actions: Array[ShelfAction] = []
## De onde as ações abriram, para voltar ao mesmo lugar.
var _action_focus := Focus.CELLS
var _action_cursor := 0
## Verdadeiro depois do primeiro toque em uma ação sem volta.
var _is_sure := false

@onready var _tab_box: HBoxContainer = %Tabs
@onready var _side: VBoxContainer = %Side
@onready var _cell_box: GridContainer = %Cells
@onready var _empty_label: Label = %EmptyLabel
@onready var _page_label: Label = %PageLabel
@onready var _details: DetailsBox = %Details
@onready var _action_box: VBoxContainer = %Actions
@onready var _message_label: Label = %MessageLabel


# Métodos de cada janela.

func _get_tab_names() -> Array[String]:
	return []


## Quantas colunas e linhas de espaços cabem.
func _get_grid() -> Vector2i:
	return Vector2i.ONE


func _list_entries() -> Array[Dictionary]:
	return []


## Mostra à direita o que está escolhido. `is_short` deixa espaço para as ações.
func _show_entry(_entry: Dictionary, _is_short: bool) -> void:
	pass


## Cria o controle do item, com `is_selected` e `clicked`.
func _create_cell(_entry: Dictionary) -> Control:
	return null


## Molduras vazias depois do último item, para completar a grade.
func _create_blank() -> Control:
	return null


func _list_actions(_entry: Dictionary) -> Array[ShelfAction]:
	return []


func _get_empty_text() -> String:
	return "Nada aqui."


func _refresh_side() -> void:
	pass


## Mostra o item do painel lateral, se houver.
func _show_side_details() -> void:
	pass


func _list_side_actions() -> Array[ShelfAction]:
	return []


## Move a seleção no painel lateral. Retorna `false` se não houver para onde ir.
func _move_in_side(_step: Vector2i) -> bool:
	return false


func _has_side_selection() -> bool:
	return false


func _execute_extra(_command: MenuInput.Command) -> void:
	pass


# O resto é igual em todas.

func _open_for(story: Story, slot: PlayerSlot) -> void:
	_story = story
	_tab = 0
	_focus = Focus.CELLS
	_cursor = 0
	_first_row = 0
	_message_label.text = ""
	_create_tabs()
	_show_for(slot)
	_refresh()


func _get_hero() -> Hero:
	return _story.get_hero(_slot.index)


## Nesta janela, o Esc do teclado volta, como o botão do controle.
func _is_pause_command(device_id: int, command: MenuInput.Command) -> bool:
	return device_id != InputDevice.KEYBOARD and super(device_id, command)


func _execute(command: MenuInput.Command) -> void:
	match command:
		MenuInput.Command.PREVIOUS:
			_show_tab(_tab - 1)
		MenuInput.Command.NEXT:
			_show_tab(_tab + 1)
		MenuInput.Command.UP:
			_move(Vector2i.UP)
		MenuInput.Command.DOWN:
			_move(Vector2i.DOWN)
		MenuInput.Command.LEFT:
			_move(Vector2i.LEFT)
		MenuInput.Command.RIGHT:
			_move(Vector2i.RIGHT)
		MenuInput.Command.CONFIRM:
			_confirm()
		MenuInput.Command.BACK:
			if _focus == Focus.ACTIONS:
				_leave_actions()
			else:
				_close()
		_:
			_execute_extra(command)


func _show_tab(tab: int) -> void:
	MenuSounds.say(MenuSounds.PAGE)
	_tab = wrapi(tab, 0, _get_tab_names().size())
	if _focus != Focus.TABS:
		_focus = Focus.CELLS
	_cursor = 0
	_first_row = 0
	_message_label.text = ""
	_refresh()


func _move(step: Vector2i) -> void:
	var place := [_focus, _cursor]
	match _focus:
		Focus.TABS:
			if step.x != 0:
				_show_tab(_tab + step.x)
				return
			if step == Vector2i.DOWN:
				_focus = Focus.CELLS
		Focus.SIDE:
			if not _move_in_side(step):
				if step == Vector2i.RIGHT:
					_focus = Focus.CELLS
				elif step == Vector2i.UP:
					_focus = Focus.TABS
		Focus.CELLS:
			_move_in_cells(step)
		Focus.ACTIONS:
			_move_in_actions(step)
			return
	_message_label.text = ""
	if _focus == Focus.SIDE or place != [_focus, _cursor]:
		_refresh_selection()


func _move_in_cells(step: Vector2i) -> void:
	var columns := _get_grid().x
	if step == Vector2i.LEFT and (_cursor % columns == 0 or _entries.is_empty()):
		if _has_side_selection():
			_focus = Focus.SIDE
	elif step == Vector2i.UP and (_cursor < columns or _entries.is_empty()):
		_focus = Focus.TABS
	elif not _entries.is_empty():
		if step.x != 0 and columns == 1:
			return
		var next := _cursor + step.x + step.y * columns
		# Descer para uma linha mais curta leva ao último.
		@warning_ignore("integer_division")
		var has_row_below := (_entries.size() - 1) / columns > _cursor / columns
		if step == Vector2i.DOWN and has_row_below:
			next = mini(next, _entries.size() - 1)
		if next >= 0 and next < _entries.size():
			_cursor = next


func _move_in_actions(step: Vector2i) -> void:
	_is_sure = false
	if step.y != 0:
		_action_cursor = wrapi(_action_cursor + step.y, 0, _actions.size())
	else:
		_actions[_action_cursor].adjust(step.x)
	_show_actions()


func _confirm() -> void:
	match _focus:
		Focus.TABS:
			_focus = Focus.CELLS
			_refresh_selection()
		Focus.SIDE:
			_open_actions(_list_side_actions())
		Focus.CELLS:
			if not _entries.is_empty():
				_open_actions(_list_actions(_entries[_cursor]))
		Focus.ACTIONS:
			_run_action()


func _open_actions(actions: Array[ShelfAction]) -> void:
	if actions.is_empty():
		return
	_actions = actions
	# Começa na primeira que faz algo, e não na quantidade.
	_action_cursor = maxi(_actions.find_custom(
		func(action: ShelfAction) -> bool: return action.run.is_valid()
	), 0)
	_is_sure = false
	_action_focus = _focus
	_focus = Focus.ACTIONS
	_message_label.text = ""
	_refresh_selection()


func _leave_actions() -> void:
	_actions.clear()
	_focus = _action_focus
	_message_label.text = ""
	_refresh_selection()


func _run_action() -> void:
	var action := _actions[_action_cursor]
	if not action.run.is_valid():
		_move_in_actions(Vector2i.DOWN)
		return
	var problem := action.get_problem()
	if problem.is_empty() and action.is_final and not _is_sure:
		_is_sure = true
		_show_actions()
		return
	if problem.is_empty():
		problem = action.execute()
	if not problem.is_empty():
		_tell(problem, true)
		MenuSounds.say(MenuSounds.REFUSED)
		return
	_actions.clear()
	_focus = _action_focus
	_refresh()


## Frase no pé dos detalhes, até o próximo comando.
func _tell(text: String, is_problem := false) -> void:
	_message_label.text = text
	_message_label.theme_type_variation = &"WarningLabel" if is_problem else &"InkStrongLabel"


func _refresh() -> void:
	_entries = _list_entries()
	_cursor = clampi(_cursor, 0, maxi(_entries.size() - 1, 0))
	_refresh_side()
	_refresh_selection()


func _refresh_selection() -> void:
	MenuSounds.touch()
	_show_tabs()
	_show_cells()
	_refresh_side()
	_details.clear()
	_clear(_action_box)
	match _focus:
		Focus.SIDE:
			_show_side_details()
		Focus.ACTIONS:
			if _action_focus == Focus.SIDE:
				_show_side_details()
			else:
				_show_entry(_entries[_cursor], true)
			_show_actions()
		_:
			if not _entries.is_empty():
				_show_entry(_entries[_cursor], false)
	_refresh_player()


func _show_tabs() -> void:
	var names := _get_tab_names()
	for index in names.size():
		var ribbon: PanelContainer = _tab_box.get_child(index)
		ribbon.self_modulate = _SELECTED_TAB_COLOR if index == _tab else _TAB_COLOR
		var label: Label = ribbon.get_child(0)
		label.text = names[index]
		if index == _tab:
			label.text = ("»%s«" if _focus == Focus.TABS else "› %s ‹") % names[index]


func _show_cells() -> void:
	var grid := _get_grid()
	_cell_box.columns = grid.x
	@warning_ignore("integer_division")
	var row := _cursor / grid.x
	_first_row = clampi(_first_row, maxi(row - grid.y + 1, 0), row)
	_clear(_cell_box)
	var first := _first_row * grid.x
	for index in range(first, mini(first + grid.x * grid.y, _entries.size())):
		var cell := _create_cell(_entries[index])
		_cell_box.add_child(cell)
		cell.set("is_selected", index == _cursor and _focus in [Focus.CELLS, Focus.ACTIONS])
		cell.connect("clicked", _on_cell_clicked.bind(index))
	for _index in range(_cell_box.get_child_count(), grid.x * grid.y):
		var blank := _create_blank()
		if blank != null:
			_cell_box.add_child(blank)
	_empty_label.visible = _entries.is_empty()
	_empty_label.text = _get_empty_text()
	var rows := ceili(_entries.size() / float(grid.x))
	_page_label.text = "" if rows <= grid.y else "Linhas %d a %d de %d" % [
		_first_row + 1, mini(_first_row + grid.y, rows), rows
	]


func _show_actions() -> void:
	_clear(_action_box)
	for index in _actions.size():
		var action := _actions[index]
		var row: MenuRow = _ROW_SCENE.instantiate()
		_action_box.add_child(row)
		row.set_title(action.title)
		if index == _action_cursor and _is_sure:
			row.set_title("%s mesmo?" % action.title)
		if not action.options.is_empty():
			row.set_value(action.options[action.choice], _ACTION_VALUE_WIDTH)
			row.adjusted.connect(_on_action_adjusted.bind(index))
		row.is_selected = index == _action_cursor
		row.modulate.a = 1.0 if action.get_problem().is_empty() else 0.55
		row.clicked.connect(_on_action_clicked.bind(index))
	_tell(_actions[_action_cursor].get_problem(), true)
	_refresh_player()


func _create_tabs() -> void:
	_clear(_tab_box)
	for index in _get_tab_names().size():
		var ribbon := PanelContainer.new()
		ribbon.theme_type_variation = &"TintedRibbonPanel"
		var label := Label.new()
		label.theme_type_variation = &"BannerLabel"
		label.add_theme_font_size_override("font_size", 22)
		label.custom_minimum_size.x = 124.0
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		ribbon.add_child(label)
		ribbon.gui_input.connect(_on_tab_input.bind(index))
		_tab_box.add_child(ribbon)


func _clear(box: Container) -> void:
	for child in box.get_children():
		box.remove_child(child)
		child.queue_free()


## Um clique escolhe, e outro no mesmo lugar confirma.
func _on_cell_clicked(index: int) -> void:
	if not _accepts_mouse():
		return
	var was_chosen := index == _cursor and _focus == Focus.CELLS
	_cursor = index
	_focus = Focus.CELLS
	_actions.clear()
	_refresh_selection()
	if was_chosen:
		_confirm()


func _on_action_clicked(index: int) -> void:
	if not _accepts_mouse():
		return
	if index != _action_cursor:
		_is_sure = false
	_action_cursor = index
	_run_action()


func _on_action_adjusted(step: int, index: int) -> void:
	if _accepts_mouse():
		_action_cursor = index
		_move_in_actions(Vector2i(step, 0))


func _on_tab_input(event: InputEvent, index: int) -> void:
	var click := event as InputEventMouseButton
	if click != null and click.pressed and _accepts_mouse():
		_focus = Focus.CELLS
		_show_tab(index)
