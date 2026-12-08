class_name AdventureWindow
extends PanelContainer
## Base das janelas da aventura. Todos leem, mas só quem a abriu comanda.
##
## Uma janela que não é de ninguém, como uma narração, obedece a qualquer jogador. Cada tipo
## reage aos comandos em `_execute`.

signal closed
signal pause_requested

## Largura máxima do título na fita. Um título maior ocupa mais linhas.
const _MAX_TITLE_WIDTH := 460.0

## Vaga de quem comanda, ou `null` se for de todos.
var _slot: PlayerSlot

@onready var _menu_input: MenuInput = $MenuInput
@onready var _hint_label: Label = %HintLabel


func _ready() -> void:
	_menu_input.command_issued.connect(MenuSounds.wrap(_on_command_issued))
	_menu_input.set_active(false)
	PlayerRoster.slots_changed.connect(_on_slots_changed)


## Executa um comando de quem pode comandar a janela.
func _execute(_command: MenuInput.Command) -> void:
	pass


## Recebe os comandos de todos os jogadores. Só os de quem pode comandar a janela seguem adiante.
func _execute_for(slot: PlayerSlot, command: MenuInput.Command) -> void:
	if _slot == null or slot == _slot:
		_execute(command)


## O que os botões fazem agora. `confirm` é o nome do botão de confirmar.
func _get_hint(confirm: String) -> String:
	return "%s: continuar" % confirm


## Som de quando a janela abre, ou vazio se algo do mundo já a anuncia.
func _get_opening_sound() -> String:
	return MenuSounds.OPEN


## Exibe a janela, já preenchida, e passa a receber os comandos.
func _show_for(slot: PlayerSlot) -> void:
	MenuSounds.say(_get_opening_sound())
	_appear(slot)


func _appear(slot: PlayerSlot) -> void:
	_slot = slot
	_refresh_player()
	show()
	_menu_input.set_active(true)


## Sai da frente de outra janela sem fechar.
func suspend() -> void:
	_menu_input.set_active(false)
	hide()


## Volta a aparecer, quando a outra fechar.
func resume() -> void:
	_appear(_slot)


## Escreve o título em uma fita, que fica com a largura dele.
func _show_title(label: Label, title: String) -> void:
	var font := label.get_theme_font("font")
	var font_size := label.get_theme_font_size("font_size")
	var width := font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	label.text = title
	label.custom_minimum_size.x = minf(ceilf(width) + 1.0, _MAX_TITLE_WIDTH)


func _close() -> void:
	MenuSounds.say(MenuSounds.CLOSE)
	_menu_input.set_active(false)
	hide()
	closed.emit()


## O mouse, como o teclado, é do jogador 1.
func _accepts_mouse() -> bool:
	var slot := PlayerRoster.find_commanded_by(InputDevice.KEYBOARD)
	if slot == null or slot.is_missing_controller():
		return false
	return _slot == null or _slot == slot


## Atualiza os botões exibidos, que mudam se outro dispositivo assumir a vaga.
func _refresh_player() -> void:
	if _slot != null and _slot.is_missing_controller():
		_hint_label.text = "Esperando um controle"
	else:
		_hint_label.text = _get_hint(_get_button_names(MenuInput.Command.CONFIRM))


## Nome do botão do comando para quem comanda. Em uma janela de todos, o de cada dispositivo.
func _get_button_names(command: MenuInput.Command) -> String:
	if _slot == null:
		return PlayerRoster.get_button_names(command)
	return InputDevice.get_button_name(_slot.device_id, command)


func _on_slots_changed() -> void:
	if visible:
		_refresh_player()


func _on_command_issued(device_id: int, command: MenuInput.Command) -> void:
	if _is_pause_command(device_id, command):
		pause_requested.emit()
		return
	var is_confirming := command == MenuInput.Command.CONFIRM
	var slot := PlayerRoster.find_commanded_slot(device_id, is_confirming)
	if slot != null:
		_execute_for(slot, command)


## Os mesmos botões que pausam com as janelas fechadas.
func _is_pause_command(device_id: int, command: MenuInput.Command) -> bool:
	if device_id == InputDevice.KEYBOARD:
		return command == MenuInput.Command.BACK
	return (
		command == MenuInput.Command.START and PlayerRoster.find_by_device(device_id) != null
	)
