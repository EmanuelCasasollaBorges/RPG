extends TestSuite
## Janela de um teste: quem comanda cada etapa, o que aparece e se tudo cabe na tela.

const _WINDOW_SCENE := preload("res://src/ui/adventure/check_window.tscn")
const _SAFE_AREA := Rect2(48, 28, 1184, 664)
## Tempo para a janela voltar a aceitar botões e para os dados pararem, em quadros.
const _GUARD := 30
const _ROLL := 85

var _dice := LoadedDice.new()
var _window: CheckWindow
var _session: CheckSession
var _close_count := 0


func test_player_rolls_for_their_own_hero() -> void:
	_dice.load_values([14])
	await _open(2)
	_session.lead(0)
	await _reopen()
	check(_get_text("%RuleLabel") == "Destreza · Dificuldade 10, fácil", _get_text("%RuleLabel"))
	await press(1, JOY_BUTTON_A)
	check(_session.helper == 1, "o mesmo botão, do outro, ajuda")
	await press(0, JOY_BUTTON_A)
	check(_session.get_result(0) != null, "quem lidera rola")
	check(_get_text("%RuleLabel").begins_with("Destreza"), "o resultado só aparece no fim")
	await wait_frames(_ROLL)
	check(_get_text("%RuleLabel") == "Sucesso!", "sucesso")
	check(_get_text("%TextLabel") == "Deu certo.", "e o que aconteceu")
	var card := _get_card(0)
	check(card.get_node("%TotalLabel").text == "14 + 0 = 14", card.get_node("%TotalLabel").text)
	check(card.get_node("%DetailLabel").text == "Destreza +0\nVantagem: ajuda de B", "a conta")
	await wait_frames(_GUARD)
	await press(1, JOY_BUTTON_A)
	check(_close_count == 0, "o outro não fecha")
	await press(0, JOY_BUTTON_A)
	check(_close_count == 1 and not _window.visible, "quem rolou, sim")
	await _finish()


func test_anyone_may_volunteer() -> void:
	_dice.load_values([4])
	await _open(3)
	check(_get_text("%HelpLabel") == "Quem vai tentar?", "a janela pergunta")
	check(_get_card(1).get_node("%StateLabel").text == "A: eu tento", "cada um vê o seu botão")
	await _press_together([2, 0, 1])
	check(_session.leader == 2 and _session.helper == CheckSession.NOBODY, "só um toque vale")
	check(_session.get_results().is_empty(), "e ele não rola sem querer")
	await wait_frames(_GUARD)
	await press(2, JOY_BUTTON_A)
	await wait_frames(_ROLL)
	check(_get_text("%RuleLabel") == "Falha", "falha")
	check(_get_text("%TextLabel") == "Deu errado.", "e o que aconteceu")
	await _finish()


func test_group_rolls_together() -> void:
	_dice.load_values([15, 2, 12, 3])
	await _open(4, true)
	await _press_together([0, 1, 2])
	check(_session.get_results().size() == 3, "todos no mesmo instante")
	await wait_frames(_ROLL)
	check(not _get_text("%RuleLabel").begins_with("S"), "falta um")
	check(_get_card(0).get_node("%StateLabel").text == "Passou", "quem já rolou vê o seu")
	check(_get_card(1).get_node("%StateLabel").text == "Não passou", "quem falhou, também")
	await press(3, JOY_BUTTON_A)
	await wait_frames(5)
	await press(3, JOY_BUTTON_A)
	await wait_frames(2)
	check(_get_text("%RuleLabel") == "Sucesso!", "dois de quatro, e dá para apressar o dado")
	await press(1, JOY_BUTTON_A)
	check(_close_count == 0, "não fecha no meio de um toque")
	await wait_frames(_GUARD)
	await press(1, JOY_BUTTON_A)
	check(_close_count == 1, "qualquer um fecha")
	await _finish()


func test_group_does_not_wait_for_a_missing_controller() -> void:
	_dice.load_values([15, 2])
	await _open(2, true)
	Input.joy_connection_changed.emit(1, false)
	await wait_frames(_GUARD)
	check(_session.get_results().is_empty(), "espera os outros")
	await press(0, JOY_BUTTON_A)
	await wait_frames(_ROLL)
	check(_session.get_results().size() == 2, "depois, rola por quem está sem controle")
	check(_get_text("%RuleLabel") == "Sucesso!", "um de dois")
	await _finish()


func test_lone_roller_is_waited_for() -> void:
	await _open(2)
	await press(1, JOY_BUTTON_A)
	Input.joy_connection_changed.emit(1, false)
	await wait_frames(_GUARD)
	check(_get_text("%HintLabel") == "Esperando um controle", "a janela explica")
	await press(0, JOY_BUTTON_A)
	check(_session.get_result(1) == null, "ninguém rola por outro")
	await press(5, JOY_BUTTON_A)
	await wait_frames(2)
	await press(5, JOY_BUTTON_A)
	check(_session.get_result(1) != null, "um controle assume a vaga e rola")
	await _finish()


func test_keyboard_and_mouse_belong_to_player_one() -> void:
	_dice.load_values([11])
	await _open(1, false, true, [InputDevice.KEYBOARD])
	_session.lead(0)
	await _reopen()
	check(_get_text("%HintLabel") == "Enter: rolar o dado", _get_text("%HintLabel"))
	await click(_window)
	check(_session.get_result(0) != null, "o clique rola")
	await wait_frames(_ROLL + _GUARD)
	await press_key(KEY_ENTER)
	check(_close_count == 1, "Enter fecha")
	await _finish()


func test_playstation_buttons_are_named() -> void:
	await _open(2)
	for index in 2:
		var expected := InputDevice.get_button_name(index, MenuInput.Command.CONFIRM)
		var state: String = _get_card(index).get_node("%StateLabel").text
		check(state.begins_with(expected + ":"), state)
	await _finish()


func test_secret_difficulty_is_never_shown() -> void:
	_dice.load_values([12])
	await _open(1, false, false)
	_session.lead(0)
	await _reopen(false)
	check(_get_text("%RuleLabel") == "Destreza · Dificuldade secreta", _get_text("%RuleLabel"))
	await press(0, JOY_BUTTON_A)
	await wait_frames(_ROLL)
	var labels := _window.find_children("*", "Label", true, false)
	check(not labels.any(func(label: Label) -> bool: return "10" in label.text), "nem no fim")
	check(_get_text("%RuleLabel") == "Sucesso!", "mas o resultado aparece")
	await _finish()


## O pior caso: textos no limite, nomes longos, vantagem, desvantagem e Sorte.
func test_everything_fits_the_screen() -> void:
	for count: int in [1, 2, 3, 4]:
		for is_group: bool in [false, true]:
			_dice.load_values([1, 2, 3])
			await _open(count, is_group, true, DEVICES.slice(0, count), true)
			_check_fit("%d, escolha" % count)
			if not is_group:
				await press(0, JOY_BUTTON_A)
				await wait_frames(_GUARD)
				await press(1 if count > 1 else 5, JOY_BUTTON_A)
				_check_fit("%d, pronto" % count)
			for device in (count if is_group else 1):
				await press(device, JOY_BUTTON_A)
			await wait_frames(_ROLL)
			check(_get_text("%RuleLabel") == "Falha", "terminou")
			_check_fit("%d, resultado" % count)
			await _finish()


func _check_fit(moment: String) -> void:
	var rect := _window.get_global_rect()
	var ribbon: Control = _window.get_node("Overlay/Ribbons")
	rect = rect.merge(ribbon.get_global_rect())
	# A moldura pode passar um pouco da margem de segurança; os textos, não.
	check(_SAFE_AREA.grow(8).encloses(rect), "%s: %s" % [moment, rect])
	for label: Label in _window.find_children("*", "Label", true, false):
		if not label.is_visible_in_tree() or label.text.is_empty():
			continue
		check(_SAFE_AREA.encloses(label.get_global_rect()), "%s: '%s'" % [moment, label.text])
		check(
			label.get_visible_line_count() == label.get_line_count(),
			"%s: '%s' está cortado" % [moment, label.text]
		)
		check(label.get_theme_font_size("font_size") >= 18, "%s: '%s'" % [moment, label.text])


func _open(
	count: int, is_group := false, shows_difficulty := true, devices := DEVICES, is_worst := false
) -> void:
	PlayerRoster.reset()
	var tests: Dictionary[int, D20Test] = {}
	for player in count:
		PlayerRoster.claim(devices[player])
		var sheet := create_sheet_as("mage", "human", {Attributes.DEXTERITY: 9})
		sheet.character_name = "ABCD"[player]
		if is_worst:
			sheet = create_sheet_as("cleric", "halfling")
			sheet.character_name = "Wanderwilliams"
			sheet.choose_skill(Skills.HISTORY)
		sheet.id = str(player)
		PlayerRoster.choose_sheet(PlayerRoster.get_slots()[player], sheet)
		tests[player] = D20Test.for_ability(sheet, Attributes.DEXTERITY)
		if is_worst:
			tests[player] = D20Test.for_ability(sheet, Attributes.INTELLIGENCE, Skills.HISTORY)
			tests[player].add_advantage("Conhece a história da vila")
			if player % 2 == 1:
				tests[player].add_disadvantage("A fumaça arde os olhos")
	PlayerRoster.lock()
	_session = CheckSession.new(
		"teste", DiceRoller.new(_dice), tests, tests.keys(), 30 if is_worst else 10
	)
	_session.is_group = is_group
	_session.allows_help = true
	_close_count = 0
	_window = _WINDOW_SCENE.instantiate()
	add_child(_window)
	_window.closed.connect(func() -> void: _close_count += 1)
	await _reopen(shows_difficulty, "Palavra ".repeat(25) if is_worst else "")


func _reopen(shows_difficulty := true, long_text := "") -> void:
	_window.open({
		"name": "Um teste com um nome bem grande" if long_text else "Teste",
		"text": long_text if long_text else "O que fazer?",
		"success_text": "Deu certo.",
		"failure_text": long_text if long_text else "Deu errado.",
	}, _session, PlayerRoster.get_occupied_slots(), shows_difficulty)
	await wait_frames(_GUARD)


func _finish() -> void:
	_window.queue_free()
	await wait_frames(1)


func _press_together(devices: Array[int]) -> void:
	for is_pressed: bool in [true, false]:
		for device in devices:
			var event := InputEventJoypadButton.new()
			event.device = device
			event.button_index = JOY_BUTTON_A
			event.pressed = is_pressed
			Input.parse_input_event(event)
		await wait_frames(1)


func _get_card(index: int) -> CheckCard:
	return _window.get_node("%Cards").get_child(index)


func _get_text(path: String) -> String:
	return _window.get_node(path).text
