class_name RestWindow
extends AdventureWindow
## Um descanso do grupo: todos veem o que recuperam, aceitam juntos e fazem as próprias escolhas.

const _MAX_PANEL_WIDTH := 380.0
const _AVAILABLE_WIDTH := 1184.0
const _GAP := 10
## Por quanto tempo uma etapa nova ignora os botões, para ninguém passar por ela sem querer.
const _GUARD_TIME := 0.4
const _SHADE_ALPHA := 0.55
## A noite escurece a tela, espera e clareia.
const _FADE_TIME := 0.7
const _DARK_TIME := 0.9

var _story: Story
var _session: RestSession
var _guard := 0.0
var _is_sleeping := false
var _shown_step := RestSession.Step.CONFIRM
var _panels: Dictionary[int, RestPanel] = {}
## Voz do que acontece durante a noite, ou `null`.
var _speech: Speech

@onready var _shade: ColorRect = %Shade
@onready var _sleep_label: Label = %SleepLabel
@onready var _header: Control = %Header
@onready var _title_label: Label = %TitleLabel
@onready var _info_label: Label = %InfoLabel
@onready var _panel_box: HBoxContainer = %Panels
@onready var _space: Control = %Space
@onready var _night_box: PanelContainer = %NightBox
@onready var _night_title: Label = %NightTitle
@onready var _night_text: Label = %NightText


func _process(delta: float) -> void:
	_guard = maxf(_guard - delta, 0.0)


func open(story: Story, session: RestSession, slots: Array[PlayerSlot]) -> void:
	_story = story
	_session = session
	_guard = _GUARD_TIME
	_is_sleeping = false
	_speech = null
	_shown_step = session.step
	for panel in _panel_box.get_children():
		_panel_box.remove_child(panel)
		panel.queue_free()
	_panels.clear()
	var width := floorf((_AVAILABLE_WIDTH - _GAP * (slots.size() - 1)) / slots.size())
	for slot in slots:
		var panel := RestPanel.new()
		_panels[slot.index] = panel
		_panel_box.add_child(panel)
		panel.setup(story, slot, session, minf(width, _MAX_PANEL_WIDTH))
	session.changed.connect(_refresh)
	_title_label.text = RestTexts.get_title(session.kind)
	_info_label.text = _get_info()
	_shade.modulate.a = 0.0
	create_tween().tween_property(_shade, "modulate:a", _SHADE_ALPHA, _GUARD_TIME)
	_show_for(null)
	_show_step()


func _get_info() -> String:
	var lines := PackedStringArray([RestTexts.get_duration(_story, _session.kind)])
	var cost := RestTexts.get_cost(_story, _session.kind)
	if not cost.is_empty():
		lines.append(cost)
	return "\n".join(lines)


func _get_hint(confirm: String) -> String:
	if _session == null or _is_sleeping:
		return ""
	match _session.step:
		RestSession.Step.CONFIRM:
			return "Quando todos aceitarem, o descanso começa.    %s: desistir" % _get_button_names(
				MenuInput.Command.BACK
			)
		RestSession.Step.RECOVER:
			return "Cima e baixo: escolher    Esquerda e direita: mudar    %s: confirmar" % confirm
	return "%s: continuar" % confirm


## No começo, o Esc desiste. Para pausar, há o Start dos controles.
func _is_pause_command(device_id: int, command: MenuInput.Command) -> bool:
	return (
		(device_id != InputDevice.KEYBOARD or _session.step != RestSession.Step.CONFIRM)
		and super(device_id, command)
	)


func _execute_for(slot: PlayerSlot, command: MenuInput.Command) -> void:
	if _guard > 0.0 or _is_sleeping:
		return
	match _session.step:
		RestSession.Step.CONFIRM:
			if command == MenuInput.Command.BACK:
				_close()
			elif command == MenuInput.Command.CONFIRM:
				_accept(slot.index)
		RestSession.Step.RECOVER:
			if _panels.has(slot.index):
				_panels[slot.index].execute(command)
		RestSession.Step.NIGHT:
			if command == MenuInput.Command.CONFIRM:
				MenuSounds.touch()
				NarrationManager.stop(_speech)
				_session.wake_up()
				if _session.is_interrupted():
					_close()
		RestSession.Step.DONE:
			if command == MenuInput.Command.CONFIRM:
				_close()


func _accept(player: int) -> void:
	# Enquanto a tela escurece, os painéis ainda mostram o que cada um tinha.
	var is_night := _session.kind == Hero.LONG_REST
	_is_sleeping = is_night
	MenuSounds.touch()
	var problem := _session.toggle(player)
	_is_sleeping = is_night and _session.step != RestSession.Step.CONFIRM
	if not problem.is_empty():
		_info_label.text = problem
		MenuSounds.say(MenuSounds.REFUSED)
	if _is_sleeping:
		_sleep()
	else:
		_refresh()


func _sleep() -> void:
	_refresh_player()
	var tween := create_tween()
	tween.tween_property(_shade, "modulate:a", 1.0, _FADE_TIME)
	tween.parallel().tween_property(_panel_box, "modulate:a", 0.0, _FADE_TIME)
	tween.parallel().tween_property(_header, "modulate:a", 0.0, _FADE_TIME)
	tween.parallel().tween_property(_sleep_label, "modulate:a", 1.0, _FADE_TIME)
	tween.tween_interval(_DARK_TIME)
	tween.tween_callback(_wake)


func _wake() -> void:
	_is_sleeping = false
	_refresh()
	var tween := create_tween().set_parallel()
	tween.tween_property(_shade, "modulate:a", _SHADE_ALPHA, _FADE_TIME)
	tween.tween_property(_sleep_label, "modulate:a", 0.0, _FADE_TIME)
	tween.tween_property(_panel_box, "modulate:a", 1.0, _FADE_TIME)
	tween.tween_property(_header, "modulate:a", 1.0, _FADE_TIME)


func _refresh() -> void:
	if not visible or _is_sleeping:
		return
	_finish_for_lost()
	for panel: RestPanel in _panels.values():
		panel.refresh()
	_show_step()


func _show_step() -> void:
	var is_night := _session.step == RestSession.Step.NIGHT
	_night_box.visible = is_night
	_panel_box.visible = not is_night
	_header.visible = not is_night
	_space.visible = is_night
	if is_night:
		var title: String = _session.night.title
		_night_title.text = "No meio da noite" if title.is_empty() else title
		_night_text.text = _session.night.text
		if _speech == null:
			_speech = NarrationManager.say(_session.night.text, _session.night.voice)
	if _session.step == RestSession.Step.DONE:
		_info_label.text = _get_ending()
	if _session.step != _shown_step:
		_shown_step = _session.step
		_guard = _GUARD_TIME
	_refresh_player()


func _get_ending() -> String:
	var is_long := _session.kind == Hero.LONG_REST
	var ending := "O grupo acorda." if is_long else "O grupo está pronto para seguir."
	if _story.campaign.clock == null:
		return ending
	return "%s %s." % [ending, TimeTexts.get_moment(_story.clock)]


## Quem perde o controle no meio da hora não prende os outros: quando eles terminam, vale a
## sugestão.
func _finish_for_lost() -> void:
	if _session.step != RestSession.Step.RECOVER:
		return
	var is_lost := func(player: int) -> bool:
		return PlayerRoster.get_slots()[player].is_missing_controller()
	var waiting := _panels.keys().filter(
		func(player: int) -> bool: return not _session.is_finished(player)
	)
	if waiting.size() < _panels.size() and waiting.all(is_lost):
		for player: int in waiting:
			_session.finish_alone(player)


func _on_slots_changed() -> void:
	if visible and _session != null:
		_refresh()


func _close() -> void:
	_session.changed.disconnect(_refresh)
	NarrationManager.stop(_speech)
	super()
