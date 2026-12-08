class_name CheckWindow
extends AdventureWindow
## Janela de um teste pedido pelo Mestre. Cada um rola pelo próprio personagem, e todos acompanham.
##
## Quem decide o resultado é a `CheckSession`. Aqui só se vê: o dado na tela para no número que já
## saiu.

## Por quanto tempo uma etapa nova ignora os botões, para ninguém passar por ela sem querer.
const _GUARD_TIME := 0.4
const _SUCCESS_COLOR := Color("2c6a34")
const _RULE_FONT_SIZE := 28
const _MIN_RULE_FONT_SIZE := 18
const _RULE_WIDTH := 1060.0
const _OUTCOME_FONT_SIZE := 40

## Definição do teste, como na campanha.
var _check: Dictionary
var _session: CheckSession
## Vaga de cada personagem do grupo, na ordem dos cartões.
var _sheets: Dictionary[int, CharacterSheet] = {}
var _heroes: Array[PlayerSlot] = []
## O que é rolado e contra o quê.
var _rule := ""
var _guard := 0.0
var _is_outcome_shown := false
var _cards: Array[CheckCard] = []

@onready var _shade: ColorRect = %Shade
@onready var _title_label: Label = %TitleLabel
@onready var _text_label: Label = %TextLabel
@onready var _rule_label: Label = %RuleLabel
@onready var _help_label: Label = %HelpLabel


func _ready() -> void:
	super()
	_cards.assign(%Cards.get_children())
	for card in _cards:
		card.landed.connect(_on_card_landed)


## Exibe um teste aberto. `heroes` são as vagas de todo o grupo, inclusive de quem só assiste, e
## `sheets`, as fichas desta partida. Sem elas, valem as das vagas.
func open(
	check: Dictionary, session: CheckSession, heroes: Array[PlayerSlot], shows_difficulty: bool,
	sheets: Dictionary[int, CharacterSheet] = {}
) -> void:
	_sheets = sheets
	_check = check
	_session = session
	_heroes = heroes
	_is_outcome_shown = false
	_show_title(_title_label, check.name)
	_text_label.text = check.text
	_rule = CheckTexts.get_rule(
		session.get_test(session.get_candidates()[0]).title, session.is_group,
		session.difficulty, not shows_difficulty
	)
	_rule_label.remove_theme_color_override("font_color")
	_show_rule()
	_lay_out()
	_guard = _GUARD_TIME
	_show_for(_get_leader())
	_shade.modulate.a = 0.0
	create_tween().tween_property(_shade, "modulate:a", 1.0, _GUARD_TIME)


func _process(delta: float) -> void:
	_guard = maxf(_guard - delta, 0.0)


func _gui_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click == null or not click.pressed or click.button_index != MOUSE_BUTTON_LEFT:
		return
	var slot := PlayerRoster.find_commanded_by(InputDevice.KEYBOARD)
	if slot != null and not slot.is_missing_controller():
		_execute_for(slot, MenuInput.Command.CONFIRM)


## O mesmo botão serve a todos: conforme a etapa, ele assume, ajuda, rola, apressa ou fecha.
func _execute_for(slot: PlayerSlot, command: MenuInput.Command) -> void:
	if command != MenuInput.Command.CONFIRM or _guard > 0.0:
		return
	var player := slot.index
	if _is_outcome_shown:
		if _session.is_group or player == _session.leader:
			_close()
	elif _session.lead(player):
		_guard = _GUARD_TIME
		_slot = slot
		_lay_out()
		MenuSounds.touch()
	elif _session.can_roll(player):
		_roll(player)
	elif _session.help(player):
		_lay_out()
		MenuSounds.touch()
	else:
		var card := _find_card(player)
		if card != null and card.is_rolling:
			card.skip()


func _roll(player: int) -> void:
	_find_card(player).play(_session.roll(player))
	_refresh_player()


## Distribui os cartões: um largo para quem rola sozinho, ou um estreito para cada personagem.
func _lay_out() -> void:
	var leader := _get_leader()
	var shown: Array[PlayerSlot] = []
	shown.assign(_heroes if leader == null else [leader])
	for index in _cards.size():
		_cards[index].visible = index < shown.size()
		if index < shown.size():
			_cards[index].set_wide(leader != null)
			var slot := shown[index]
			_cards[index].show_hero(
				slot, _sheets.get(slot.index, slot.sheet), _session.get_test(slot.index),
				leader != null or _session.is_group
			)
	_refresh_player()


## Escreve a regra em uma só linha, menor se ela for comprida.
func _show_rule() -> void:
	var font := _rule_label.get_theme_font("font")
	var font_size := _RULE_FONT_SIZE
	while font_size > _MIN_RULE_FONT_SIZE and font.get_string_size(
		_rule, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size
	).x > _RULE_WIDTH:
		font_size -= 1
	_rule_label.text = _rule
	_rule_label.add_theme_font_size_override("font_size", font_size)


func _get_leader() -> PlayerSlot:
	for slot in _heroes:
		if slot.index == _session.leader:
			return slot
	return null


## Cartão do jogador, ou `null` se ele só assiste.
func _find_card(player: int) -> CheckCard:
	if _session.leader != CheckSession.NOBODY:
		return _cards[0] if player == _session.leader else null
	for index in _heroes.size():
		if _heroes[index].index == player:
			return _cards[index]
	return null


func _refresh_player() -> void:
	if _session == null:
		return
	super()
	_help_label.text = _get_help_text()
	if _session.leader == CheckSession.NOBODY:
		for index in _heroes.size():
			_cards[index].show_state(_get_state(_heroes[index]))
	else:
		_cards[0].show_state("")
	_roll_for_absent()


func _get_hint(confirm: String) -> String:
	if _is_outcome_shown:
		return "%s: continuar" % confirm
	if _session.leader == CheckSession.NOBODY:
		return ""
	return "%s: rolar o dado" % confirm if _session.can_roll(_session.leader) else ""


## O que cada um pode fazer, com o botão do próprio controle.
func _get_state(slot: PlayerSlot) -> String:
	var result := _session.get_result(slot.index)
	if result != null:
		if _find_card(slot.index).is_rolling:
			return ""
		return "Passou" if result.is_success else "Não passou"
	if _session.get_test(slot.index) == null:
		return "Não sabe como tentar"
	if slot.index not in _session.get_candidates():
		return "Já tentou"
	if slot.is_missing_controller():
		return "Sem controle"
	var button := InputDevice.get_button_name(slot.device_id, MenuInput.Command.CONFIRM)
	return "%s: %s" % [button, "rolar" if _session.is_group else "eu tento"]


## Quem pode ajudar agora, e como.
func _get_help_text() -> String:
	if _is_outcome_shown:
		return _rule
	if _session.is_group:
		return "O grupo passa se ao menos metade passar."
	if _session.leader == CheckSession.NOBODY:
		return "Quem vai tentar?"
	var names := PackedStringArray()
	for slot in _heroes:
		if _session.can_help(slot.index) and not slot.is_missing_controller():
			names.append("%s (%s)" % [
				slot.sheet.character_name,
				InputDevice.get_button_name(slot.device_id, MenuInput.Command.CONFIRM),
			])
	return "" if names.is_empty() else "Pode ajudar: %s" % ", ".join(names)


## Em um teste em grupo, quem está sem controle não prende os outros: depois que todos rolaram, o
## dado dele rola sozinho.
func _roll_for_absent() -> void:
	if not _session.is_group or _is_outcome_shown:
		return
	var absent: Array[int] = []
	for slot in _heroes:
		if not _session.can_roll(slot.index):
			continue
		if not slot.is_missing_controller():
			return
		absent.append(slot.index)
	for player in absent:
		_find_card(player).play(_session.roll(player))


func _on_card_landed() -> void:
	var is_rolling := _cards.any(func(card: CheckCard) -> bool: return card.is_rolling)
	if _session.is_resolved() and not is_rolling:
		_show_outcome()
	_refresh_player()


func _show_outcome() -> void:
	_is_outcome_shown = true
	_guard = _GUARD_TIME
	var is_success := _session.is_success()
	AudioManager.play("check_passed" if is_success else "check_failed")
	_rule_label.text = "Sucesso!" if is_success else "Falha"
	_rule_label.add_theme_font_size_override("font_size", _OUTCOME_FONT_SIZE)
	if is_success:
		_rule_label.add_theme_color_override("font_color", _SUCCESS_COLOR)
	_text_label.text = _check.success_text if is_success else _check.failure_text
