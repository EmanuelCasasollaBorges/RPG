class_name RestPanel
extends PanelContainer
## Um herói em um descanso: o que ele tem, o que vai recuperar e as escolhas de quem joga com ele.
##
## Mexe só na `RestSession`, que confere cada escolha.

const _ROW_SCENE := preload("res://src/ui/common/menu_row.tscn")
const _FIGURE_SIZE := Vector2(0, 112)
const _ROW_HEIGHT := 38.0
const _VALUE_WIDTH := 30.0
const _TEXT_MARGIN := 10
const _DIE_SIZE := 78.0
const _ROLL_TIME := 0.7
const _ABSENT_COLOR := Color(1.0, 1.0, 1.0, 0.55)

## O que cada linha faz, com `kind`: `roll`, `slot`, com `level`, ou `done`.
var _rows: Array[Dictionary] = []
var _cursor := 0
## O que o último dado curou, à espera de ele parar.
var _amount := 0

var _story: Story
var _slot: PlayerSlot
var _hero: Hero
var _session: RestSession

var _content := VBoxContainer.new()
var _banner := PanelContainer.new()
var _name_label := _create_label(&"BannerLabel", 22)
var _figure := HeroFigure.new()
var _health_bar := HealthBar.new()
var _health_label := _create_label(&"InkStrongLabel", 20)
var _dice_label := _create_label(&"InkLabel", 18)
var _pips := SlotPips.new()
var _die_box := VBoxContainer.new()
var _die := DieView.new()
var _roll_label := _create_label(&"InkTitleLabel", 22)
var _details_margin := MarginContainer.new()
var _details := DetailsBox.new()
var _row_box := VBoxContainer.new()
var _state_label := _create_label(&"InkStrongLabel", 20)


func _init() -> void:
	theme_type_variation = &"CompactPanel"
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	_banner.theme_type_variation = &"BannerPanel"
	_banner.add_child(_name_label)
	_name_label.clip_text = true
	_name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_figure.custom_minimum_size = _FIGURE_SIZE
	_health_bar.custom_minimum_size.y = 16.0
	_pips.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_die.custom_minimum_size = Vector2.ONE * _DIE_SIZE
	_die.roll_time = _ROLL_TIME
	_die.landed.connect(_show_roll)
	_die_box.custom_minimum_size = _FIGURE_SIZE
	_die_box.add_theme_constant_override("separation", 0)
	_die_box.add_child(_die)
	_die_box.add_child(_roll_label)
	for side: String in ["margin_left", "margin_right"]:
		_details_margin.add_theme_constant_override(side, _TEXT_MARGIN)
	_details_margin.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_details_margin.add_child(_details)
	_row_box.add_theme_constant_override("separation", 2)
	_row_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_state_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART


func _ready() -> void:
	add_child(_content)
	_content.add_theme_constant_override("separation", 4)
	for control: Control in [
		_banner, _figure, _die_box, _health_bar, _health_label, _dice_label, _pips, _details_margin,
		_row_box, _state_label,
	]:
		_content.add_child(control)
	_show_die(false)


func setup(story: Story, slot: PlayerSlot, session: RestSession, width: float) -> void:
	_story = story
	_slot = slot
	_hero = story.get_hero(slot.index)
	_session = session
	custom_minimum_size.x = width
	_banner.self_modulate = slot.get_color()
	_name_label.text = _hero.sheet.character_name
	_figure.display(_hero.sheet)
	_figure.modulate = _ABSENT_COLOR if slot.is_absent else Color.WHITE
	if not slot.accepts_keyboard():
		mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED
	_die.show_die(_hero.sheet.character_class.hit_die, slot.get_color())
	refresh()


## Comando de quem joga com o herói, no descanso curto. Aceitar e desistir são da janela.
func execute(command: MenuInput.Command) -> void:
	if _rows.is_empty():
		return
	match command:
		MenuInput.Command.UP:
			_select(_cursor - 1)
		MenuInput.Command.DOWN:
			_select(_cursor + 1)
		MenuInput.Command.LEFT:
			_adjust(-1)
		MenuInput.Command.RIGHT:
			_adjust(1)
		MenuInput.Command.CONFIRM:
			_confirm()


## O dado toma o lugar do retrato, para tudo caber na tela.
func _show_die(is_shown: bool) -> void:
	_die_box.visible = is_shown
	_figure.visible = not is_shown


func refresh() -> void:
	var vitality := _hero.vitality
	_health_bar.show_points(vitality.hit_points, vitality.max_hit_points, 0, true)
	_health_label.text = "Vida %d de %d" % [vitality.hit_points, vitality.max_hit_points]
	_dice_label.text = "Dados de vida: %d de %d" % [_hero.get_hit_dice_left(), _hero.sheet.level]
	_pips.display(_hero.magic)
	_list_rows()
	_build_rows()
	_details.clear()
	match _session.step:
		RestSession.Step.CONFIRM:
			_show_gains()
		RestSession.Step.RECOVER:
			_show_choices()
		_:
			_show_results()


func _show_gains() -> void:
	var gains := RestTexts.list_gains(_hero, _session.kind)
	for gain in gains:
		_details.add_fact(gain)
	if gains.is_empty():
		_details.add_text("Não precisa de nada agora.")
	if _slot.is_absent:
		_state_label.text = "Segue o grupo"
	elif _session.has_accepted(_slot.index):
		_state_label.text = "◆ Aceitou"
	elif _slot.is_missing_controller():
		_state_label.text = "Sem controle"
	else:
		_state_label.text = "%s: aceitar" % InputDevice.get_button_name(
			_slot.device_id, MenuInput.Command.CONFIRM
		)


func _show_choices() -> void:
	_state_label.text = ""
	if _session.is_finished(_slot.index):
		_state_label.text = "Esperando os outros"
		_show_die(false)
		var healed := _session.get_healed(_slot.index)
		_details.add_fact("+%d de vida" % healed if healed > 0 else "Guardou os dados de vida")
		return
	var row := _rows[_cursor]
	match row.kind:
		"roll":
			var problem := _session.find_roll_problem(_slot.index)
			if not problem.is_empty():
				_details.add_text(problem)
			elif _hero.is_hit_die_worth():
				_details.add_text("Cura %s. Vale a pena agora." % _hero.get_hit_die())
			else:
				_details.add_text("Cura %s. Pode valer mais depois." % _hero.get_hit_die())
		"slot":
			var left := _session.get_budget_left(_slot.index)
			_details.add_text("Recuperação Arcana, uma vez por dia.%s" % (
				"" if left == 0 else " Ainda cabe %s." % RestTexts.count_levels(left)
			))
		"done":
			_details.add_text("O que sobrar fica para depois.")


func _show_results() -> void:
	_show_die(false)
	_state_label.text = ""
	for result: Dictionary in _session.results:
		if result.player == _slot.index:
			for line in RestTexts.list_results(result):
				_details.add_fact(line)
	if _session.kind == Hero.LONG_REST and _hero.magic.get_prepared_limit() > 0:
		_details.add_note("Pode preparar outras magias no grimório.")


func _list_rows() -> void:
	var is_new := _rows.is_empty()
	_rows.clear()
	if _session.step != RestSession.Step.RECOVER or _session.is_finished(_slot.index):
		return
	_rows.append({"kind": "roll"})
	if _hero.get_recovery_budget() > 0:
		for level in range(1, _hero.magic.get_max_level() + 1):
			if _hero.magic.get_spent_slots(level) > 0 and level <= _hero.get_recovery_budget():
				_rows.append({"kind": "slot", "level": level})
	_rows.append({"kind": "done"})
	_cursor = clampi(_cursor, 0, _rows.size() - 1)
	# Sem o que curar, a primeira linha só diria isso.
	if is_new:
		_cursor = 0 if _session.find_roll_problem(_slot.index).is_empty() else 1


func _build_rows() -> void:
	for row in _row_box.get_children():
		_row_box.remove_child(row)
		row.queue_free()
	for index in _rows.size():
		var row: MenuRow = _ROW_SCENE.instantiate()
		_row_box.add_child(row)
		row.custom_minimum_size.y = _ROW_HEIGHT
		row.is_selected = index == _cursor
		row.clicked.connect(_on_row_clicked.bind(index))
		match _rows[index].kind:
			"roll":
				row.set_title("Rolar dado de vida")
				row.is_dim = not _session.find_roll_problem(_slot.index).is_empty()
			"slot":
				var level: int = _rows[index].level
				row.set_title("Espaço de nível %d" % level)
				row.set_value(str(_session.count_picks(_slot.index, level)), _VALUE_WIDTH)
				row.adjusted.connect(_on_row_adjusted.bind(index))
			"done":
				row.set_title("Pronto")


func _select(index: int) -> void:
	_cursor = wrapi(index, 0, _rows.size())
	refresh()


func _adjust(step: int) -> void:
	var row := _rows[_cursor]
	if row.kind != "slot":
		return
	var problem := _session.change_pick(_slot.index, row.level, step)
	if not problem.is_empty():
		MenuSounds.say(MenuSounds.REFUSED)
		_details.clear()
		_details.add_warning(problem)


## Mais um espaço do nível. No limite, volta a nenhum.
func _cycle(level: int) -> void:
	if _session.count_picks(_slot.index, level) == 0:
		_adjust(1)
	elif not _session.change_pick(_slot.index, level, 1).is_empty():
		while _session.count_picks(_slot.index, level) > 0:
			_session.change_pick(_slot.index, level, -1)


func _confirm() -> void:
	match _rows[_cursor].kind:
		"roll":
			_roll()
		"slot":
			_cycle(_rows[_cursor].level)
		"done":
			_die.skip()
			MenuSounds.touch()
			_session.finish(_slot.index)


## O número já saiu quando o dado aparece. Apertar de novo termina a animação.
func _roll() -> void:
	if _die_box.visible and _roll_label.text.is_empty():
		_die.skip()
		return
	var result := _session.roll(_slot.index)
	if result.is_empty():
		MenuSounds.say(MenuSounds.REFUSED)
		return
	_amount = result.amount
	_show_die(true)
	_roll_label.text = ""
	_die.roll_to(result.natural)


func _show_roll() -> void:
	_roll_label.text = "+%d de vida" % _amount


func _on_row_clicked(index: int) -> void:
	if index == _cursor:
		_confirm()
	else:
		_select(index)


func _on_row_adjusted(step: int, index: int) -> void:
	_cursor = index
	_adjust(step)


func _create_label(style: StringName, font_size: int) -> Label:
	var label := Label.new()
	label.theme_type_variation = style
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	return label
