class_name GrowthPanel
extends PanelContainer
## Evolução de um jogador: o que o nível traz e as escolhas dele, uma página de cada vez.
##
## Mexe só no plano. Quem aplica o nível é a `Story`, quando a última página termina.

## Recebeu todos os níveis que esperavam.
signal finished

const _ROW_SCENE := preload("res://src/ui/common/menu_row.tscn")
const _MARK := "◆ %s"
const _EMPTY_MARK := "◇ %s"
const _ROW_HEIGHT := 40.0
const _VISIBLE_ROWS := 5
## Com quatro painéis, os textos precisam de mais linhas.
const _NARROW_WIDTH := 330.0
const _NARROW_ROWS := 4
const _MAX_TITLE_SIZE := 25
const _MIN_TITLE_SIZE := 18
## O que a moldura ocupa dos dois lados.
const _SIDE_MARGINS := 40.0

var _story: Story
var _slot: PlayerSlot
var _plan: LevelPlan
## A primeira conta o que o nível traz. Depois vem uma por escolha.
var _page := 0
## Linha escolhida. Depois da última vem a de continuar.
var _cursor := 0
var _first_row := 0

var _content := VBoxContainer.new()
var _banner := PanelContainer.new()
var _banner_label := Label.new()
var _title_label := _create_label(&"InkTitleLabel", _MAX_TITLE_SIZE)
var _count_label := _create_label(&"InkStrongLabel", 19)
var _row_box := VBoxContainer.new()
var _done_row: MenuRow
var _details := MagicDetails.new()
var _figure := HeroFigure.new()


func _init() -> void:
	theme_type_variation = &"CompactPanel"
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	_banner.theme_type_variation = &"BannerPanel"
	_banner_label.theme_type_variation = &"BannerLabel"
	_banner_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner_label.clip_text = true
	_banner_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_banner.add_child(_banner_label)
	_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title_label.clip_text = true
	_count_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_row_box.add_theme_constant_override("separation", 2)
	_row_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_figure.size_flags_vertical = Control.SIZE_EXPAND_FILL


func _ready() -> void:
	add_child(_content)
	_content.add_theme_constant_override("separation", 5)
	_done_row = _ROW_SCENE.instantiate()
	var host := Control.new()
	host.clip_contents = true
	host.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.size_flags_vertical = Control.SIZE_EXPAND_FILL
	for control: Control in [
		_banner, _title_label, _count_label, _figure, host, _row_box, _done_row
	]:
		_content.add_child(control)
	host.add_child(_details)
	_details.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_done_row.custom_minimum_size.y = _ROW_HEIGHT
	_done_row.clicked.connect(_on_row_clicked.bind(-1))


func setup(story: Story, slot: PlayerSlot, width: float) -> void:
	_story = story
	_slot = slot
	custom_minimum_size.x = width
	_banner.self_modulate = slot.get_color()
	_banner_label.text = story.heroes[slot.index].character_name
	if not slot.accepts_keyboard():
		mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED
	_start_level()


func is_finished() -> bool:
	return _plan == null


func execute(command: MenuInput.Command) -> void:
	if is_finished():
		return
	match command:
		MenuInput.Command.UP:
			_select(_cursor - 1)
		MenuInput.Command.DOWN:
			_select(_cursor + 1)
		MenuInput.Command.LEFT:
			_drop()
		MenuInput.Command.RIGHT:
			_pick()
		MenuInput.Command.CONFIRM:
			_confirm()
		MenuInput.Command.BACK:
			if _page > 0:
				_show_page(_page - 1)


func _start_level() -> void:
	_plan = _story.get_hero(_slot.index).plan_level()
	if _plan != null:
		_show_page(0)
		return
	_refresh()
	finished.emit()


## Começa em continuar, com as sugestões marcadas: quem não quer escolher só confirma.
func _show_page(page: int) -> void:
	_page = page
	_first_row = 0
	_cursor = _count_rows()
	_refresh()


func _get_choice() -> Dictionary:
	return {} if _page == 0 else _plan.choices[_page - 1]


func _count_rows() -> int:
	return _plan.talents.size() if _page == 0 else _get_choice().options.size()


## Os atributos, que quase não têm texto, cabem todos.
func _count_visible_rows() -> int:
	if _is_attribute():
		return Attributes.ALL.size()
	return _NARROW_ROWS if custom_minimum_size.x < _NARROW_WIDTH else _VISIBLE_ROWS


func _select(index: int) -> void:
	_cursor = wrapi(index, 0, _count_rows() + 1)
	_refresh()


func _confirm() -> void:
	if _cursor == _count_rows():
		_advance()
	elif _page == 0:
		_select(_count_rows())
	elif _is_picked(_cursor) and not _is_attribute():
		_drop()
	else:
		_pick()


func _pick() -> void:
	if _page == 0 or _cursor == _count_rows():
		return
	var choice := _get_choice()
	var option: String = choice.options[_cursor].id
	# Com uma só escolha, marcar outra troca.
	if choice.count == 1 and option not in choice.picks:
		choice.picks.clear()
	var problem := _plan.pick(choice, option)
	_refresh()
	if not problem.is_empty():
		_warn(problem)


func _drop() -> void:
	if _page > 0 and _cursor < _count_rows():
		_plan.unpick(_get_choice(), _get_choice().options[_cursor].id)
		_refresh()


func _advance() -> void:
	if _page > 0 and _get_choice().picks.size() < _get_choice().count:
		_warn(_plan.find_problem())
		return
	if _page < _plan.choices.size():
		_show_page(_page + 1)
		return
	var problem := _story.grow(_slot.index, _plan)
	if problem.is_empty():
		_start_level()
	else:
		_warn(problem)


func _is_attribute() -> bool:
	return _get_choice().get("kind", "") == TalentSchema.ATTRIBUTE


func _is_picked(index: int) -> bool:
	return _get_choice().options[index].id in _get_choice().picks


func _refresh() -> void:
	MenuSounds.touch()
	for row in _row_box.get_children():
		_row_box.remove_child(row)
		row.queue_free()
	_figure.visible = is_finished()
	_row_box.visible = not is_finished()
	_done_row.visible = not is_finished()
	_details.get_parent().visible = not is_finished()
	_count_label.visible = is_finished() or _page > 0
	_count_label.theme_type_variation = &"InkStrongLabel"
	if is_finished():
		_show_finished()
		return
	var count := _count_rows()
	var limit := _count_visible_rows()
	_first_row = clampi(_first_row, _cursor - limit + 1, maxi(_cursor, 0))
	_first_row = clampi(_first_row, 0, maxi(count - limit, 0))
	for index in range(_first_row, mini(_first_row + limit, count)):
		_add_row(index)
	_done_row.is_selected = _cursor == count
	_done_row.set_title("Continuar" if _page < _plan.choices.size() else "Pronto")
	_show_title("Nível %d" % _plan.level if _page == 0 else str(_get_choice().title))
	if _page > 0:
		_show_count()
	_show_details()


func _show_finished() -> void:
	var sheet := _story.heroes[_slot.index]
	_show_title("Nível %d" % sheet.level)
	_count_label.text = "Esperando os outros"
	_figure.display(sheet)


## Encolhe um título que não caiba no painel.
func _show_title(title: String) -> void:
	var font := _title_label.get_theme_font("font")
	var room := custom_minimum_size.x - _SIDE_MARGINS
	var font_size := _MAX_TITLE_SIZE
	while font_size > _MIN_TITLE_SIZE and font.get_string_size(
		title, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size
	).x > room:
		font_size -= 1
	_title_label.add_theme_font_size_override("font_size", font_size)
	_title_label.text = title


## Uma recusa ocupa o lugar da contagem até o próximo comando.
func _warn(problem: String) -> void:
	MenuSounds.say(MenuSounds.REFUSED)
	_count_label.show()
	_count_label.text = problem
	_count_label.theme_type_variation = &"WarningLabel"


func _show_count() -> void:
	var choice := _get_choice()
	var left: int = choice.count - choice.picks.size()
	if left > 0:
		_count_label.text = "Escolha mais %d" % left
	elif _is_attribute():
		_count_label.text = "Pontos: %d de %d" % [choice.picks.size(), choice.count]
	else:
		_count_label.text = "Marcadas: %d de %d" % [choice.picks.size(), choice.count]


func _add_row(index: int) -> void:
	var row: MenuRow = _ROW_SCENE.instantiate()
	_row_box.add_child(row)
	row.custom_minimum_size.y = _ROW_HEIGHT
	row.is_selected = index == _cursor
	row.clicked.connect(_on_row_clicked.bind(index))
	var is_first := index == _first_row and index > 0
	var is_last := index == _first_row + _count_visible_rows() - 1 and index < _count_rows() - 1
	# Uma linha apagada na ponta diz que há mais depois dela.
	row.is_dim = (is_first or is_last) and index != _cursor
	if _page == 0:
		row.set_icon(load(_plan.talents[index].get_icon_path()))
		row.set_title(_plan.talents[index].name)
		return
	var choice := _get_choice()
	var option: Dictionary = choice.options[index]
	if _is_attribute():
		var value := _story.heroes[_slot.index].get_natural_attribute(option.id)
		var added := _plan.count_picks(choice, option.id)
		row.set_title(option.name)
		row.set_total(str(value + added) if added == 0 else "%d (+%d)" % [value + added, added])
		return
	row.set_title((_MARK if _is_picked(index) else _EMPTY_MARK) % option.name)
	var spell := _find_spell(choice, option.id)
	if spell != null:
		row.set_icon(load(spell.get_icon_path()))


static func _find_spell(choice: Dictionary, option_id: String) -> Spell:
	if choice.kind in [TalentSchema.CANTRIPS, TalentSchema.BOOK, TalentSchema.RACE_CANTRIP]:
		return SpellCatalog.find(option_id)
	return null


func _show_details() -> void:
	if _cursor == _count_rows():
		_show_overview()
		return
	if _page == 0:
		_details.show_text(_plan.talents[_cursor].name, _plan.talents[_cursor].description)
		return
	var option: Dictionary = _get_choice().options[_cursor]
	var spell := _find_spell(_get_choice(), option.id)
	if spell == null:
		_details.show_text(option.name, option.description)
	else:
		_details.show_brief(spell, _story.get_hero(_slot.index).magic)


## O que muda nos números, ou o que já está marcado.
func _show_overview() -> void:
	_details.clear()
	if _page > 0:
		var names := PackedStringArray()
		for option: Dictionary in _get_choice().options:
			var times := _plan.count_picks(_get_choice(), option.id)
			if times > 0:
				names.append(option.name if times == 1 else "%s +%d" % [option.name, times])
		_details.add_title("Suas escolhas", 21)
		_details.add_text(", ".join(names) if not names.is_empty() else "Nenhuma ainda.")
		return
	for line in GrowthTexts.describe(_story.heroes[_slot.index], _plan):
		_details.add_fact(line)
	if not _plan.choices.is_empty():
		var titles := PackedStringArray()
		for choice in _plan.choices:
			titles.append(choice.title)
		_details.add_note("Para escolher: %s" % ", ".join(titles))


func _on_row_clicked(index: int) -> void:
	if index >= 0 and index != _cursor:
		_select(index)
		return
	_cursor = _count_rows() if index < 0 else index
	execute(MenuInput.Command.CONFIRM)


func _create_label(style: StringName, font_size: int) -> Label:
	var label := Label.new()
	label.theme_type_variation = style
	label.add_theme_font_size_override("font_size", font_size)
	return label
