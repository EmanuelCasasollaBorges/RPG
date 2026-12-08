class_name GrowthWindow
extends AdventureWindow
## Evolução do grupo: cada um escolhe no seu painel, todos ao mesmo tempo. Fecha quando o último
## terminar.

const _MAX_PANEL_WIDTH := 520.0
const _AVAILABLE_WIDTH := 1184.0
const _GAP := 10
## Por quanto tempo ignora os botões: a janela abre no meio da ação de alguém.
const _GUARD_TIME := 0.4

## Aplica as sugestões sem abrir, para os testes.
static var is_automatic := false

var _guard := 0.0
var _panels: Dictionary[int, GrowthPanel] = {}

@onready var _panel_box: HBoxContainer = %Panels
@onready var _shade: ColorRect = %Shade


func _process(delta: float) -> void:
	_guard = maxf(_guard - delta, 0.0)


## Vagas com um nível à espera. As escolhas são permanentes: quem não veio as faz quando voltar.
static func list_slots(story: Story) -> Array[PlayerSlot]:
	return PlayerRoster.get_present_slots().filter(func(slot: PlayerSlot) -> bool:
		return story.get_hero(slot.index).get_next_level() > 0
	)


func open(story: Story) -> void:
	_guard = _GUARD_TIME
	for panel in _panel_box.get_children():
		_panel_box.remove_child(panel)
		panel.queue_free()
	_panels.clear()
	var slots := list_slots(story)
	var width := floorf((_AVAILABLE_WIDTH - _GAP * (slots.size() - 1)) / slots.size())
	for slot: PlayerSlot in slots:
		var panel := GrowthPanel.new()
		_panels[slot.index] = panel
		_panel_box.add_child(panel)
		panel.setup(story, slot, minf(width, _MAX_PANEL_WIDTH))
		panel.finished.connect(_on_panel_finished)
	_show_for(null)
	_shade.modulate.a = 0.0
	create_tween().tween_property(_shade, "modulate:a", 1.0, _GUARD_TIME)


## O novo nível já foi anunciado.
func _get_opening_sound() -> String:
	return ""


func _get_hint(confirm: String) -> String:
	return "Cima e baixo: ver    %s: marcar ou continuar    %s: página anterior" % [
		confirm, _get_button_names(MenuInput.Command.BACK)
	]


## O Esc volta uma página. Para pausar, há o Start dos controles e as outras telas.
func _is_pause_command(device_id: int, command: MenuInput.Command) -> bool:
	return device_id != InputDevice.KEYBOARD and super(device_id, command)


func _execute_for(slot: PlayerSlot, command: MenuInput.Command) -> void:
	if _guard <= 0.0 and _panels.has(slot.index):
		_panels[slot.index].execute(command)


func _on_panel_finished() -> void:
	if _panels.values().all(func(panel: GrowthPanel) -> bool: return panel.is_finished()):
		# Adiado, para a janela não fechar no meio do comando de um painel.
		_close.call_deferred()
