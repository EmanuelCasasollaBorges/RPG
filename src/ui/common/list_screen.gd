class_name ListScreen
extends Control
## Base das telas com uma lista à esquerda e, à direita, os detalhes do que está escolhido.
##
## Qualquer dispositivo comanda, porque ainda não há jogadores. O rodapé mostra o que dá para fazer, com
## os botões do último dispositivo usado, e também aceita cliques.

const _ROW_SCENE := preload("res://src/ui/common/menu_row.tscn")

var _rows: Array[MenuRow] = []
var _cursor := 0
## Dispositivo cujos botões aparecem no rodapé.
var _device := InputDevice.KEYBOARD

@onready var _menu_input: MenuInput = $MenuInput
@onready var _title_label: Label = %TitleLabel
@onready var _scroll: ScrollContainer = %Scroll
@onready var _list: VBoxContainer = %List
@onready var _details: VBoxContainer = %Details
@onready var _empty_label: Label = %EmptyLabel
@onready var _message_label: Label = %MessageLabel
@onready var _action_box: HBoxContainer = %Actions


func _ready() -> void:
	var joypads := Input.get_connected_joypads()
	if not joypads.is_empty():
		_device = joypads[0]
	_menu_input.command_issued.connect(MenuSounds.wrap(_on_command_issued))
	_title_label.text = _get_title()
	AudioManager.set_screen("menu")
	_empty_label.text = _get_empty_text()
	_reload()


# Métodos de cada tela.

func _get_title() -> String:
	return ""


## O que dizer se não houver nada na lista.
func _get_empty_text() -> String:
	return ""


## Nome de cada linha, na ordem.
func _list_rows() -> Array[String]:
	return []


## Preenche `_details`, que chega vazio, com a linha escolhida.
func _show_details(_index: int) -> void:
	pass


## O que dá para fazer agora, pelo comando: `text` e `run`.
func _get_actions() -> Dictionary[MenuInput.Command, Dictionary]:
	return {}


## Refaz a lista e mantém a posição, se ela ainda existir.
func _reload() -> void:
	for row in _rows:
		_list.remove_child(row)
		row.queue_free()
	_rows.clear()
	for title in _list_rows():
		var row: MenuRow = _ROW_SCENE.instantiate()
		_list.add_child(row)
		row.set_title(title)
		row.custom_minimum_size.y = 44.0
		row.clicked.connect(_on_row_clicked.bind(_rows.size()))
		_rows.append(row)
	_empty_label.visible = _rows.is_empty()
	_select(clampi(_cursor, 0, maxi(_rows.size() - 1, 0)))


func _select(index: int) -> void:
	_cursor = index
	_message_label.text = ""
	for row_index in _rows.size():
		_rows[row_index].is_selected = row_index == index
	for child in _details.get_children():
		_details.remove_child(child)
		child.queue_free()
	if not _rows.is_empty():
		_show_details(index)
		# A linha só tem lugar depois que a lista se arruma.
		_scroll.ensure_control_visible.call_deferred(_rows[index])
	_refresh_actions()


## Escreve uma linha nos detalhes.
func _add_text(text: String, variation := &"InkLabel", font_size := 22) -> Label:
	var label := Label.new()
	label.theme_type_variation = variation
	label.add_theme_font_size_override("font_size", font_size)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.text = text
	_details.add_child(label)
	return label


func _refresh_actions() -> void:
	for child in _action_box.get_children():
		_action_box.remove_child(child)
		child.queue_free()
	var actions := _get_actions()
	for command in actions:
		var button := Button.new()
		button.focus_mode = Control.FOCUS_NONE
		button.custom_minimum_size = Vector2(220, 56)
		button.text = "%s: %s" % [
			InputDevice.get_button_name(_device, command), actions[command].text
		]
		# Adiado, porque a ação pode refazer o próprio botão.
		button.pressed.connect(_run.bind(command), CONNECT_DEFERRED)
		_action_box.add_child(button)


func _on_row_clicked(index: int) -> void:
	_device = InputDevice.KEYBOARD
	_select(index)


func _on_command_issued(device_id: int, command: MenuInput.Command) -> void:
	if device_id != _device:
		_device = device_id
		_refresh_actions()
	if command in [MenuInput.Command.UP, MenuInput.Command.DOWN]:
		if not _rows.is_empty():
			_select(wrapi(_cursor + (1 if command == MenuInput.Command.DOWN else -1), 0, _rows.size()))
		return
	if command == MenuInput.Command.START:
		command = MenuInput.Command.CONFIRM
	if _get_actions().has(command):
		_run(command)


func _run(command: MenuInput.Command) -> void:
	var action: Callable = _get_actions()[command].run
	MenuSounds.run(func() -> void:
		MenuSounds.touch()
		action.call()
	, command)


## Diz por que a ação não aconteceu.
func _refuse(problem: String) -> void:
	_message_label.text = problem
	MenuSounds.say(MenuSounds.REFUSED)


## Pergunta com os botões da lista desligados.
func _ask(box: ConfirmBox, question: String, detail: String, yes: String) -> bool:
	_menu_input.set_active(false)
	var accepts := await box.ask(question, detail, yes)
	if is_inside_tree():
		# O botão que respondeu não pode valer também para a lista.
		await get_tree().process_frame
		_menu_input.set_active(true)
	return accepts
