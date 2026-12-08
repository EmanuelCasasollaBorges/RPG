extends TestSuite

const KEYBOARD := InputDevice.KEYBOARD


func test_full_flow_using_only_the_keyboard() -> void:
	SceneRouter.go_to_main_menu()
	await wait_frames(3)
	await press_key(KEY_ENTER)
	await wait_frames(3)
	await press_key(KEY_ENTER, 2)
	await wait_frames(3)
	check(current_screen() is CharacterCreation, "menu, sala e personagens")

	await press_key(KEY_ENTER)
	await type_text("Wanda")
	await press_key(KEY_ENTER)
	await press_key(KEY_S)
	await press_key(KEY_ENTER)
	await press_key(KEY_DOWN)
	await press_key(KEY_ENTER)
	await press_key(KEY_D)
	await press_key(KEY_ENTER)
	# Na compra, tira de um atributo e põe em outro.
	await press_key(KEY_RIGHT)
	await press_key(KEY_DOWN, 4)
	await press_key(KEY_LEFT)
	await press_key(KEY_UP, 3)
	await press_key(KEY_RIGHT)
	await press_key(KEY_DOWN, 4)
	await press_key(KEY_RIGHT)
	await press_key(KEY_ENTER)
	await press_key(KEY_ENTER)
	await press_key(KEY_DOWN, 3)
	await press_key(KEY_ENTER, 3)

	var sheet := PlayerRoster.get_slots()[0].sheet
	check(sheet != null, "personagem pronto")
	if sheet == null:
		return
	check(sheet.character_name == "Wanda", "nome com letras de WASD: %s" % sheet.character_name)
	check(sheet.get_summary() == "Elfo Mago", "raça e classe: %s" % sheet.get_summary())
	check(sheet.appearance.get_choice(CharacterAppearance.SKIN) == 1, "aparência")
	check(sheet.get_base_attribute(Attributes.INTELLIGENCE) == 14, "tirou de Inteligência")
	check(sheet.get_base_attribute(Attributes.STRENGTH) == 13, "pôs em Força")
	check(sheet.get_base_attribute(Attributes.WISDOM) == 11, "e em Sabedoria")
	check(
		sheet.get_skills() == [Skills.ARCANA, Skills.INVESTIGATION, Skills.PERCEPTION],
		"duas da classe e a da raça: %s" % [sheet.get_skills()]
	)
	check(CharacterStore.load_all().size() == 1, "personagem salvo")

	await press_key(KEY_ENTER)
	await wait_frames(3)
	check(current_screen() is World, "aventura iniciada")
	var character := get_characters(current_screen())[0]
	check(character.slot.sheet == sheet, "com o personagem criado")


func test_four_controllers_create_at_the_same_time() -> void:
	SceneRouter.go_to_main_menu()
	await wait_frames(3)
	await press(0, JOY_BUTTON_A)
	await wait_frames(3)
	for device in DEVICES:
		await press(device, JOY_BUTTON_A)
	await press(3, JOY_BUTTON_START)
	await wait_frames(3)

	# Cada passo é dado pelos quatro antes do seguinte, para misturar os comandos.
	for device in DEVICES:
		await press(device, JOY_BUTTON_A)
	for device in DEVICES:
		await press(device, JOY_BUTTON_DPAD_RIGHT, device)
		await press(device, JOY_BUTTON_A, 2)
		await press(device, JOY_BUTTON_START)
	for device in DEVICES:
		await press(device, JOY_BUTTON_DPAD_DOWN, device)
		await press(device, JOY_BUTTON_A)
	for device in DEVICES:
		await press(device, JOY_BUTTON_DPAD_UP, device)
		await press(device, JOY_BUTTON_A, 2)
	# O conjunto padrão já vem distribuído. Cada um escolhe tantas perícias quanto a classe dá.
	for device in DEVICES:
		await press(device, JOY_BUTTON_A)
	for choice in 4:
		for device in DEVICES:
			if choice < [2, 2, 4, 2][device]:
				await press(device, JOY_BUTTON_A)
				await press(device, JOY_BUTTON_DPAD_DOWN)
	for device in DEVICES:
		await press(device, JOY_BUTTON_A, 2)

	var summaries := PlayerRoster.get_slots().map(
		func(slot: PlayerSlot) -> String:
			return "%s %s" % [slot.sheet.character_name, slot.sheet.get_summary()] if slot.sheet else ""
	)
	var expected := [
		"Aa Humano Guerreiro", "Bb Elfo Clérigo", "Cc Anão Ladino", "Dd Halfling Mago"
	]
	check(summaries == expected, "personagens: %s" % [summaries])
	check(CharacterStore.load_all().size() == 4, "quatro personagens salvos")

	await press(1, JOY_BUTTON_START)
	await wait_frames(3)
	check(current_screen() is World, "aventura iniciada")


func test_player_one_can_create_with_the_mouse() -> void:
	var screen := await open_creation([KEYBOARD, 0])
	var panel := _get_panels(screen)[0]
	var advance: Button = panel.get_node("%AdvanceButton")
	await click(advance)
	await click(_find_button(panel, "B"))
	await click(_find_button(panel, "I"))
	await click(_find_button(panel, "A"))
	await click(advance)
	await click(_get_rows(panel)[2])
	await click(advance)
	await click(_get_rows(panel)[3])
	await click(advance)
	await click(_get_rows(panel)[0].get_node("%IncreaseButton"))
	await click(advance)
	await click(_get_rows(panel)[1].get_node("%IncreaseButton"))
	await click(advance)
	await click(_get_rows(panel)[1])
	await click(_get_rows(panel)[2])
	await click(_get_rows(panel)[2])
	await click(_get_rows(panel)[4])
	await click(advance)
	await click(advance)
	var sheet := PlayerRoster.get_slots()[0].sheet
	check(sheet != null, "personagem criado só com cliques")
	if sheet != null:
		check(sheet.character_name == "Bia", "nome: %s" % sheet.character_name)
		check(sheet.get_summary() == "Anão Clérigo", "raça e classe: %s" % sheet.get_summary())
		check(sheet.has_standard_set(), "conjunto padrão")
		check(
			sheet.get_skills() == [Skills.INSIGHT, Skills.RELIGION],
			"clicar de novo desmarca: %s" % [sheet.get_skills()]
		)

	var other_panel := _get_panels(screen)[1]
	await click(other_panel.get_node("%AdvanceButton"))
	check(other_panel.is_at_first_step(), "o mouse não mexe no painel do jogador 2")


func test_saved_character_can_be_selected_by_one_player() -> void:
	CharacterStore.save(create_sheet("Ana"))
	CharacterStore.save(create_sheet("Bia"))
	var screen := await open_creation([0, 1])
	await press(0, JOY_BUTTON_DPAD_DOWN)
	await press(1, JOY_BUTTON_DPAD_DOWN)
	await press(0, JOY_BUTTON_A)
	await press(1, JOY_BUTTON_A)
	var slots := PlayerRoster.get_slots()
	check(slots[0].sheet != null and slots[0].sheet.character_name == "Ana", "J1 fica com Ana")
	check(slots[1].sheet == null, "J2 não pode repetir Ana")

	await press(1, JOY_BUTTON_DPAD_DOWN)
	await press(1, JOY_BUTTON_A)
	check(slots[1].sheet != null and slots[1].sheet.character_name == "Bia", "J2 fica com Bia")
	check(not screen.get_node("%StartButton").disabled, "todos prontos")

	await press(0, JOY_BUTTON_B)
	check(slots[0].sheet == null, "J1 pode trocar")
	await press(1, JOY_BUTTON_A)
	await wait_frames(3)
	check(current_screen() is CharacterCreation, "não inicia com J1 escolhendo")
	check(CharacterStore.load_all().size() == 2, "selecionar não cria cópias")


func test_players_can_choose_in_the_same_frame() -> void:
	for character_name: String in ["Ana", "Bia", "Caio", "Davi"]:
		CharacterStore.save(create_sheet(character_name))
	for player_count: int in [2, 3, 4]:
		PlayerRoster.reset()
		var devices := DEVICES.slice(0, player_count)
		await open_creation(devices)
		for device in devices:
			await press(device, JOY_BUTTON_DPAD_DOWN, device + 1)
		await _press_together(devices, JOY_BUTTON_A)
		check(PlayerRoster.is_everyone_ready(), "%d jogadores prontos juntos" % player_count)
		await _press_together(devices, JOY_BUTTON_START)
		await wait_frames(3)
		check(current_screen() is World, "%d jogadores iniciam juntos" % player_count)


func test_same_hero_chosen_in_the_same_frame_goes_to_one_player() -> void:
	CharacterStore.save(create_sheet("Ana"))
	for player_count: int in [2, 3, 4]:
		PlayerRoster.reset()
		var devices := DEVICES.slice(0, player_count)
		var screen := await open_creation(devices)
		await _press_together(devices, JOY_BUTTON_DPAD_DOWN)
		await _press_together(devices, JOY_BUTTON_A)
		var panels := _get_panels(screen)
		for slot in PlayerRoster.get_occupied_slots():
			var message: String = panels[slot.index].get_node("%MessageLabel").text
			check((slot.sheet != null) == (slot.index == 0), "só o primeiro fica com Ana")
			check(message.is_empty() == (slot.index == 0), "os demais são avisados")


func test_new_heroes_can_be_saved_in_the_same_frame() -> void:
	for player_count: int in [2, 3, 4]:
		PlayerRoster.reset()
		var devices := DEVICES.slice(0, player_count)
		var screen := await open_creation(devices)
		var saved_before := CharacterStore.load_all().size()
		for panel in _get_panels(screen):
			panel._draft = create_sheet("Gêmeo")
			panel._open(CreationPanel.Step.REVIEW)
		await _press_together(devices, JOY_BUTTON_A)
		check(PlayerRoster.is_everyone_ready(), "%d jogadores prontos juntos" % player_count)
		var saved_count := CharacterStore.load_all().size() - saved_before
		check(saved_count == player_count, "um arquivo para cada: %d" % saved_count)


func test_incomplete_steps_do_not_advance() -> void:
	var screen := await open_creation([0])
	var panel := _get_panels(screen)[0]
	var title: Label = panel.get_node("%TitleLabel")
	await press(0, JOY_BUTTON_A)
	await press(0, JOY_BUTTON_START)
	check(title.text == "Nome", "sem nome não avança")
	check(not panel.get_node("%MessageLabel").text.is_empty(), "e explica o motivo")

	await press(0, JOY_BUTTON_A)
	await press(0, JOY_BUTTON_START)
	await press(0, JOY_BUTTON_A, 3)
	check(title.text == "Atributos", "chega aos atributos")
	await press(0, JOY_BUTTON_DPAD_RIGHT)
	await press(0, JOY_BUTTON_DPAD_DOWN)
	await press(0, JOY_BUTTON_DPAD_LEFT)
	await press(0, JOY_BUTTON_A)
	check(title.text == "Atributos", "com pontos sobrando não avança")
	await press(0, JOY_BUTTON_DPAD_RIGHT)
	await press(0, JOY_BUTTON_A)
	check(title.text == "Perícias", "com todos os pontos, sim")
	await press(0, JOY_BUTTON_START)
	check(title.text == "Perícias", "sem perícias não avança")
	check(
		panel.get_node("%MessageLabel").text == "Faltam escolher 2 perícias.",
		"e diz quantas faltam"
	)


func test_attribute_values_are_always_legal() -> void:
	var screen := await open_creation([0])
	var panel := _get_panels(screen)[0]
	panel._draft.character_class = CharacterCatalog.find_class("rogue")
	panel._open(CreationPanel.Step.ATTRIBUTES)
	var draft := panel._draft
	check(draft.has_standard_set(), "já começa completo")
	check(draft.get_base_attribute(Attributes.DEXTERITY) == 15, "o maior no atributo da classe")
	check(draft.get_base_attribute(Attributes.CHARISMA) == 14, "e o segundo no outro")
	check(draft.get_base_attribute(Attributes.CONSTITUTION) == 13, "depois, Constituição")
	seed(3)
	for _step in 300:
		var commands: Array[MenuInput.Command] = [
			MenuInput.Command.UP, MenuInput.Command.DOWN, MenuInput.Command.LEFT,
			MenuInput.Command.RIGHT,
		]
		panel.handle_command(commands.pick_random())
		var is_legal := Attributes.ALL.all(func(attribute: String) -> bool:
			return Attributes.is_valid_value(draft.get_base_attribute(attribute))
		)
		if not is_legal or draft.get_points_left() < 0:
			check(false, "valores fora das regras")
			return
		if panel._view._is_standard and not draft.has_standard_set():
			check(false, "o conjunto padrão foi desfeito")
			return


## Um herói salvo antes das perícias ganha as dele, e o arquivo antigo continua como estava.
func test_old_hero_chooses_skills_once() -> void:
	var path := _save_old_hero("Velho", "mage", "elf")
	var original := FileAccess.get_file_as_bytes(path)
	var screen := await open_creation([0, 1])
	var panel := _get_panels(screen)[0]
	await press(0, JOY_BUTTON_DPAD_DOWN)
	await press(0, JOY_BUTTON_A)
	check(panel.get_node("%TitleLabel").text == "Perícias", "vai direto às perícias")
	await press(0, JOY_BUTTON_B)
	check(panel.is_at_first_step(), "pode desistir")
	check(DirAccess.get_files_at(CharacterStore.directory).size() == 1, "sem gravar nada")

	await press(0, JOY_BUTTON_A, 2)
	await press(0, JOY_BUTTON_DPAD_DOWN)
	await press(0, JOY_BUTTON_A, 3)
	var sheet := PlayerRoster.get_slots()[0].sheet
	check(sheet != null and sheet.character_name == "Velho", "pronto para jogar")
	check(FileAccess.get_file_as_bytes(path) == original, "o arquivo antigo não muda")
	check(DirAccess.get_files_at(CharacterStore.directory).size() == 2, "e ganha uma cópia nova")
	var loaded := CharacterStore.load_all()
	check(loaded.size() == 1 and loaded[0].get_skills_left() == 0, "na lista, aparece só a nova")

	await press(0, JOY_BUTTON_B)
	await press(0, JOY_BUTTON_A)
	check(PlayerRoster.get_slots()[0].sheet != null, "da próxima vez, entra direto")
	check(panel._draft.character_name.is_empty(), "o rascunho de um herói novo continua à parte")


func test_old_hero_updated_by_two_players_goes_to_one() -> void:
	_save_old_hero("Velho", "warrior", "human")
	var screen := await open_creation([0, 1])
	await _press_together([0, 1], JOY_BUTTON_DPAD_DOWN)
	await _press_together([0, 1], JOY_BUTTON_A)
	await _press_together([0, 1], JOY_BUTTON_A)
	await _press_together([0, 1], JOY_BUTTON_DPAD_DOWN)
	await _press_together([0, 1], JOY_BUTTON_A)
	await _press_together([0, 1], JOY_BUTTON_A)
	await _press_together([0, 1], JOY_BUTTON_A)
	var slots := PlayerRoster.get_slots()
	check(slots[0].sheet != null and slots[1].sheet == null, "só o primeiro fica com ele")
	var message: String = _get_panels(screen)[1].get_node("%MessageLabel").text
	check(message == "Outro jogador já escolheu.", "o outro é avisado")
	check(CharacterStore.load_all().size() == 1, "e nada é duplicado")


func test_going_back_keeps_the_draft() -> void:
	var screen := await open_creation([0])
	var panel := _get_panels(screen)[0]
	await press(0, JOY_BUTTON_A, 2)
	await press(0, JOY_BUTTON_START)
	await press(0, JOY_BUTTON_DPAD_DOWN)
	await press(0, JOY_BUTTON_B, 2)
	check(panel.is_at_first_step(), "voltou à primeira etapa")
	await press(0, JOY_BUTTON_A)
	check(panel.get_node("%NameLabel").text == "A", "nome mantido")
	check(panel.get_node("%SummaryLabel").text == "Elfo Guerreiro", "raça mantida")


func test_leaving_does_not_discard_other_players_work() -> void:
	await open_creation([0, 1])
	await press(1, JOY_BUTTON_A)
	await press(0, JOY_BUTTON_B)
	await wait_frames(3)
	check(current_screen() is CharacterCreation, "J2 está criando, então ninguém sai")
	await press(1, JOY_BUTTON_B)
	await press(0, JOY_BUTTON_B)
	await wait_frames(3)
	check(current_screen() is Lobby, "sem nada em andamento, volta à sala")
	check(PlayerRoster.get_occupied_slots().size() == 2, "e os jogadores continuam nela")


func test_controller_can_be_replaced_during_creation() -> void:
	var screen := await open_creation([0, 1])
	await press(1, JOY_BUTTON_A, 2)
	Input.joy_connection_changed.emit(1, false)
	await wait_frames(1)
	check(screen.get_node("ControllerNotice/Panel").visible, "aviso exibido")
	await press(6, JOY_BUTTON_A)
	check(PlayerRoster.find_by_device(6).index == 1, "outro controle assume")
	var panel := _get_panels(screen)[1]
	check(panel.get_node("%NameLabel").text == "A", "o rascunho é mantido")


## Grava um herói no formato antigo, como o jogo fazia até a versão 0.2.0, e retorna o caminho.
func _save_old_hero(character_name: String, class_id: String, race_id: String) -> String:
	var path := CharacterStore.directory.path_join("1700000000-0000abcd.json")
	FileAccess.open(path, FileAccess.WRITE).store_string(JSON.stringify({
		"version": 1, "id": "1700000000-0000abcd", "name": character_name, "race": race_id,
		"class": class_id,
		"appearance": {"skin": 3, "hair_style": 0, "hair_color": 1, "beard": 0, "outfit_color": 0},
		"attributes": {
			"strength": 12, "dexterity": 10, "constitution": 10, "intelligence": 14, "wisdom": 15,
			"charisma": 11,
		},
	}, "\t"))
	return path


## Em telas cheias de texto, uma frase maior pode não caber. Confere todas as etapas, com
## todas as opções, nos painéis mais estreitos e nos mais largos.
func test_every_step_fits_its_panel() -> void:
	for index in 12:
		CharacterStore.save(create_sheet("Nome comprido"))
	var all_devices: Array[int] = [KEYBOARD, 1, 2, 3]
	for player_count in [1, 2, 3, 4]:
		PlayerRoster.reset()
		var screen := await open_creation(all_devices.slice(0, player_count))
		var safe_area := Rect2(48.0, 28.0, 1280.0 - 96.0, 720.0 - 56.0)
		for panel in _get_panels(screen):
			# O caso com mais perícias: ladino, com as quatro maiores, e elfo.
			panel._draft.race = CharacterCatalog.find_race("elf")
			panel._draft.character_class = CharacterCatalog.find_class("rogue")
			for skill: String in [
				Skills.SLEIGHT_OF_HAND, Skills.INVESTIGATION, Skills.INTIMIDATION, Skills.STEALTH
			]:
				panel._draft.choose_skill(skill)
			for step: CreationPanel.Step in CreationPanel.Step.values():
				if step == CreationPanel.Step.READY:
					continue
				panel._open(step)
				if step == CreationPanel.Step.ATTRIBUTES:
					panel.handle_command(MenuInput.Command.RIGHT)
				var option_count := maxi(_get_rows(panel).size(), 1)
				for _option in option_count:
					panel.handle_command(MenuInput.Command.DOWN)
					if step == CreationPanel.Step.ATTRIBUTES:
						for _point in 5:
							panel.handle_command(MenuInput.Command.RIGHT)
					await _check_step_size(panel, player_count)
			# O resumo também lista o equipamento, que é de cada classe.
			for character_class in CharacterCatalog.CLASSES:
				panel._draft.character_class = character_class
				choose_skills(panel._draft)
				panel._open(CreationPanel.Step.REVIEW)
				await _check_step_size(panel, player_count)
			check(
				safe_area.grow(0.5).encloses(panel.get_global_rect()),
				"%d jogadores: painel fora da margem %s" % [player_count, panel.get_global_rect()]
			)


func _check_step_size(panel: CreationPanel, player_count: int) -> void:
	await wait_frames(2)
	var needed: Vector2 = panel._view.get_combined_minimum_size()
	var available: Vector2 = panel._step_host.size
	if needed.x > available.x or needed.y > available.y:
		check(false, "%d jogadores, %s: precisa de %s e tem %s" % [
			player_count, panel._view.get_title(), needed, available
		])


## Aperta e solta o botão em todos os controles no mesmo quadro.
func _press_together(devices: Array[int], button: JoyButton) -> void:
	for is_pressed: bool in [true, false]:
		for device in devices:
			var event := InputEventJoypadButton.new()
			event.device = device
			event.button_index = button
			event.pressed = is_pressed
			Input.parse_input_event(event)
		await wait_frames(1)


func _get_panels(screen: CharacterCreation) -> Array[CreationPanel]:
	var panels: Array[CreationPanel] = []
	panels.assign(screen.get_node("%Panels").get_children())
	return panels


func _get_rows(panel: CreationPanel) -> Array[MenuRow]:
	var rows: Array[MenuRow] = []
	rows.assign(panel.get_node("%StepHost").find_children("*", "MenuRow", true, false))
	return rows


func _find_button(panel: CreationPanel, text: String) -> Button:
	for button: Button in panel.find_children("*", "Button", true, false):
		if button.text == text:
			return button
	return null
