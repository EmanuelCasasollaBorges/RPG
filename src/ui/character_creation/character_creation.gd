class_name CharacterCreation
extends Control
## Criação e seleção de personagens: todos ao mesmo tempo, cada um no seu painel.

const _PANEL_SCENE := preload("res://src/ui/character_creation/creation_panel.tscn")
const _MAX_PANEL_WIDTH := 720.0

## Verdadeiro se é só para criar heróis, sem começar uma aventura.
static var is_workshop := false

## Painel de cada jogador, pela posição da vaga.
var _panels: Dictionary[int, CreationPanel] = {}

@onready var _menu_input: MenuInput = $MenuInput
@onready var _safe_area: MarginContainer = %SafeArea
@onready var _panel_box: HBoxContainer = %Panels
@onready var _status_label: Label = %StatusLabel
@onready var _start_button: Button = %StartButton


func _ready() -> void:
	AudioManager.set_screen("creation")
	_create_panels()
	_menu_input.command_issued.connect(MenuSounds.wrap(_on_command_issued))
	_start_button.pressed.connect(_start_adventure)
	if is_workshop:
		_start_button.text = "Voltar aos heróis"
	PlayerRoster.slots_changed.connect(_refresh)
	_update_typing()
	_refresh()


func _create_panels() -> void:
	var slots := PlayerRoster.get_occupied_slots()
	var gaps := _panel_box.get_theme_constant("separation") * (slots.size() - 1)
	var safe_margins := 2 * _safe_area.get_theme_constant("margin_left")
	var available := get_viewport_rect().size.x - safe_margins - gaps
	var width := minf(floorf(available / slots.size()), _MAX_PANEL_WIDTH)
	for slot in slots:
		var panel: CreationPanel = _PANEL_SCENE.instantiate()
		_panels[slot.index] = panel
		_panel_box.add_child(panel)
		panel.setup(slot, width)
		panel.leave_requested.connect(_on_leave_requested.bind(panel))
		panel.step_changed.connect(_update_typing)


func _on_command_issued(device_id: int, command: MenuInput.Command) -> void:
	var slot := PlayerRoster.find_commanded_slot(device_id, command == MenuInput.Command.CONFIRM)
	if slot == null:
		return

	var is_confirming := command in [MenuInput.Command.CONFIRM, MenuInput.Command.START]
	if is_confirming and PlayerRoster.is_everyone_ready():
		_start_adventure()
	else:
		_panels[slot.index].handle_command(command)


## Voltar à sala vale para todos, então não pode descartar o trabalho de ninguém.
func _on_leave_requested(panel: CreationPanel) -> void:
	for other: CreationPanel in _panels.values():
		if not other.is_at_first_step():
			panel.show_message("Os outros ainda estão aqui.")
			return
	MenuSounds.touch()
	if is_workshop:
		SceneRouter.go_to_characters()
	else:
		SceneRouter.go_to_lobby()


func _start_adventure() -> void:
	MenuSounds.say(MenuSounds.CONFIRM)
	if is_workshop:
		SceneRouter.go_to_characters()
	else:
		SceneRouter.go_to_world()


## Enquanto o jogador 1 escreve o nome, as letras do teclado não são comandos.
func _update_typing() -> void:
	_menu_input.is_typing = _panels.has(0) and _panels[0].wants_typing()


func _refresh() -> void:
	var waiting := PackedStringArray()
	for slot in PlayerRoster.get_occupied_slots():
		if slot.sheet == null:
			waiting.append(slot.get_label())
	_start_button.disabled = not PlayerRoster.is_everyone_ready()
	if waiting.is_empty() and is_workshop:
		_status_label.text = "Herói salvo. Enter, A (Xbox) ou X (PlayStation) volta à lista"
	elif waiting.is_empty():
		_status_label.text = "Todos prontos! Aperte Enter, A (Xbox) ou X (PlayStation)"
	else:
		_status_label.text = "Escolhendo: %s" % ", ".join(waiting)
