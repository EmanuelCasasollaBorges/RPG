extends TestSuite
## Aproximação, interação e conversa na aventura, só com dispositivos simulados.

const _DEMO_DIRECTORY := "res://campaigns/missing_villager"
const _SAFE_AREA := Rect2(48.0, 28.0, 1184.0, 664.0)


func _exit_tree() -> void:
	NextAdventure.campaign_directory = _DEMO_DIRECTORY
	CampaignFixture.clear()


func test_npcs_come_from_the_campaign() -> void:
	var world := await open_fixture([0], func(files: Dictionary) -> void:
		files["npcs/ana.json"].name = "Nome Inventado"
		files["maps/village.json"].entities.append_array([
			{"kind": "npc", "spot": "notice_board", "npc": "ana", "if": [{"flag": "has_key"}]},
			{
				"kind": "npc", "spot": "forest_guard", "npc": "ana",
				"if": [{"flag": "has_key", "is": false}],
			},
		])
	)
	var npcs := _get_npcs(world)
	check(npcs.size() == 2, "só os presentes: %d" % npcs.size())
	check(npcs[0].get_node("NameLabel").text == "Nome Inventado", "nome exibido")
	var map: GameMap = world.get_node("Map")
	check(npcs[0].global_position == map.get_spot_position("plaza_center"), "no ponto nomeado")
	check(npcs[1].global_position == map.get_spot_position("forest_guard"), "condição verdadeira")


func test_adventure_start_is_published() -> void:
	var types: Array[String] = []
	var observer := func(event: GameEvent) -> void: types.append(event.type)
	GameEvents.published.connect(observer)
	await open_fixture([0])
	GameEvents.published.disconnect(observer)
	var expected: Array[String] = [
		GameEvent.ADVENTURE_STARTED, GameEvent.GROWTH_REQUESTED, GameEvent.NARRATION_REQUESTED,
		GameEvent.MAP_ENTERED, GameEvent.SETTING_CHANGED, GameEvent.SOUNDSCAPE_CHANGED,
		GameEvent.NARRATION_STARTED, GameEvent.LEVEL_GAINED,
	]
	check(types == expected, "eventos: %s" % [types])


func test_invalid_campaign_returns_to_the_menu() -> void:
	expected_error_count += 1
	await open_fixture([0], func(files: Dictionary) -> void: files["campaign.json"].erase("name"))
	await wait_frames(3)
	check(current_screen().scene_file_path == SceneRouter.MAIN_MENU, "voltou ao menu")


func test_prompt_appears_only_when_close() -> void:
	var world := await open_fixture([InputDevice.KEYBOARD, 1])
	var prompts := world.get_node("AdventureUi/InteractionPrompts").get_children()
	var marker: Sprite2D = _get_npcs(world)[0].get_node("TalkMarker")
	check(not prompts[0].visible and not marker.visible, "longe, nada aparece")

	await _approach(world, 0)
	check(prompts[0].visible and marker.visible, "perto, aviso e marcador")
	check(prompts[0].get_node("Label").text == "J1  Enter: Falar com Ana", "texto do teclado")
	check(not prompts[1].visible, "o outro jogador está longe")
	await _approach(world, 1)
	check(prompts[1].get_node("Label").text == "J2  A: Falar com Ana", "texto do controle")

	get_characters(world)[0].global_position += Vector2(0.0, 120.0)
	await wait_physics(3)
	check(not prompts[0].visible and marker.visible, "o marcador espera o último sair")
	get_characters(world)[1].global_position += Vector2(0.0, 120.0)
	await wait_physics(3)
	check(not marker.visible, "todos longe")


func test_player_walks_to_the_npc_and_talks() -> void:
	var world := await open_fixture([InputDevice.KEYBOARD])
	var character := get_characters(world)[0]
	var npc := _get_npcs(world)[0]
	character.global_position = npc.global_position + Vector2(0.0, 100.0)
	set_key(KEY_W, true)
	await wait_physics(90)
	set_key(KEY_W, false)
	await wait_physics(2)
	var distance := character.global_position.distance_to(npc.global_position)
	check(distance > 17.0 and distance < 21.0, "para encostado no NPC (%s)" % distance)
	await press_key(KEY_ENTER)
	check(_get_box(world).visible, "conversa aberta")


func test_each_device_can_interact() -> void:
	for device: int in [InputDevice.KEYBOARD, 3]:
		for key: Key in ([KEY_ENTER, KEY_SPACE] if device == InputDevice.KEYBOARD else [KEY_NONE]):
			PlayerRoster.reset()
			var world := await open_fixture([device])
			await confirm(device, key)
			check(not _get_box(world).visible, "longe, confirmar não faz nada")
			await _approach(world, 0)
			await confirm(device, key)
			check(_get_box(world).visible, "dispositivo %d abre a conversa" % device)


func test_facing_chooses_between_two_npcs() -> void:
	var world := await open_fixture([0], func(files: Dictionary) -> void:
		files["npcs/bia.json"] = files["npcs/ana.json"].duplicate()
		files["npcs/bia.json"].merge({"id": "bia", "name": "Bia"}, true)
		files["maps/village.json"].entities.append(
			{"kind": "npc", "spot": "notice_board", "npc": "bia"}
		)
	)
	var npcs := _get_npcs(world)
	var character := get_characters(world)[0]
	character.global_position = Vector2(1000.0, 700.0)
	npcs[0].global_position = character.global_position + Vector2(-30.0, 0.0)
	npcs[1].global_position = character.global_position + Vector2(30.0, 0.0)
	for side: Array in [[Vector2.LEFT, "Falar com Ana"], [Vector2.RIGHT, "Falar com Bia"]]:
		tilt(0, side[0])
		await wait_physics(4)
		tilt(0, Vector2.ZERO)
		await wait_physics(2)
		check(character.interactor.target.action == side[1], "virado para %s" % side[1])


func test_only_the_responsible_player_answers() -> void:
	var world := await open_fixture([InputDevice.KEYBOARD, 1, 2])
	for index in 3:
		await _approach(world, index)
	await press(1, JOY_BUTTON_A)
	var box := _get_box(world)
	check(box.get_node("%PlayerLabel").text == "J2 responde: Teste", "indica quem responde")
	check(_get_selected(box) == 0, "começa na primeira resposta")

	await press_key(KEY_DOWN)
	await press(2, JOY_BUTTON_DPAD_DOWN)
	check(_get_selected(box) == 0, "os outros não movem a seleção")
	await press_key(KEY_ENTER)
	await press(2, JOY_BUTTON_A)
	await press(7, JOY_BUTTON_A)
	await click(box.get_node("%Options").get_child(1))
	check(_get_text(box) == "Ajuda?", "nem respondem, inclusive com o mouse")

	await press(1, JOY_BUTTON_DPAD_DOWN)
	check(_get_selected(box) == 1, "o responsável move")
	await press(1, JOY_BUTTON_A)
	check(_get_text(box) == "Até logo.", "e responde")
	await press(1, JOY_BUTTON_A)
	check(not box.visible, "e encerra")


func test_player_one_answers_with_any_of_their_devices() -> void:
	var world := await open_fixture([0])
	await _approach(world, 0)
	await press(0, JOY_BUTTON_A)
	var box := _get_box(world)
	await press_key(KEY_S)
	check(_get_selected(box) == 1, "teclado")
	await click(box.get_node("%Options").get_child(1))
	check(_get_text(box) == "Até logo.", "mouse")
	await press(0, JOY_BUTTON_A)
	check(not box.visible, "controle")


func test_party_waits_during_the_conversation() -> void:
	var world := await open_fixture([0, 1])
	await _approach(world, 0)
	await press(0, JOY_BUTTON_A)
	var characters := get_characters(world)
	var origins := characters.map(func(c: PlayerCharacter) -> Vector2: return c.global_position)
	for device: int in [0, 1]:
		tilt(device, Vector2.RIGHT)
	await wait_physics(20)
	for index in 2:
		check(characters[index].global_position == origins[index], "jogador %d parado" % (index + 1))
	check(not world.get_node("AdventureUi/InteractionPrompts").visible, "avisos escondidos")

	tilt(0, Vector2.ZERO)
	await press(0, JOY_BUTTON_DPAD_DOWN)
	await press(0, JOY_BUTTON_A, 2)
	await wait_physics(20)
	check(not _get_box(world).visible, "encerrada, sem reabrir com o mesmo botão")
	check(characters[1].global_position.x > origins[1].x + 10.0, "o grupo volta a andar")


func test_held_direction_does_not_move_the_selection() -> void:
	var world := await open_fixture([0])
	await _approach(world, 0)
	tilt(0, Vector2.DOWN)
	await press(0, JOY_BUTTON_A)
	var box := _get_box(world)
	check(box.visible, "abriu andando")
	tilt(0, Vector2(0.0, 0.95))
	await wait_frames(60)
	check(_get_selected(box) == 0, "o analógico mantido não conta")
	_send_echo(KEY_S)
	await wait_frames(1)
	check(_get_selected(box) == 0, "nem a tecla mantida")

	tilt(0, Vector2.ZERO)
	await wait_frames(2)
	tilt(0, Vector2.DOWN)
	await wait_frames(2)
	check(_get_selected(box) == 1, "soltar e inclinar de novo move")
	tilt(0, Vector2.ZERO)
	await press_key(KEY_W)
	check(_get_selected(box) == 0, "tecla apertada de novo move")


func test_pause_works_during_the_conversation() -> void:
	var world := await open_fixture([0, 1])
	await _approach(world, 0)
	await press(0, JOY_BUTTON_A)
	var box := _get_box(world)
	var pause: PauseMenu = world.get_node("PauseMenu")
	await press(9, JOY_BUTTON_START)
	check(not pause.visible, "controle sem vaga não pausa")
	await press(1, JOY_BUTTON_START)
	check(pause.visible and get_tree().paused, "qualquer jogador pausa")
	await press(0, JOY_BUTTON_A)
	await wait_frames(2)
	check(not pause.visible and box.visible, "continuar volta à conversa")
	check(_get_text(box) == "Ajuda?", "sem responder com o mesmo botão")
	await press_key(KEY_ESCAPE)
	check(pause.visible, "Esc também pausa")
	await press_key(KEY_ESCAPE)
	check(not pause.visible and box.visible, "e volta")


func test_lost_controller_can_be_replaced_during_the_conversation() -> void:
	var world := await open_fixture([0, 1])
	await _approach(world, 1)
	await press(1, JOY_BUTTON_A)
	var box := _get_box(world)
	Input.joy_connection_changed.emit(1, false)
	await press(0, JOY_BUTTON_A)
	await press_key(KEY_ENTER)
	check(_get_text(box) == "Ajuda?", "o outro jogador não responde no lugar")
	check(box.get_node("%HintLabel").text == "Esperando um controle", "aviso na conversa")

	await press(6, JOY_BUTTON_A)
	check(PlayerRoster.get_slots()[1].device_id == 6, "um controle livre assume")
	check(_get_text(box) == "Ajuda?", "assumir não responde")
	await press(6, JOY_BUTTON_DPAD_DOWN)
	await press(6, JOY_BUTTON_A)
	check(_get_text(box) == "Até logo.", "agora responde")


func test_taking_over_a_character_does_not_interact() -> void:
	var world := await open_fixture([0])
	await _approach(world, 0)
	Input.joy_connection_changed.emit(0, false)
	await press(5, JOY_BUTTON_A)
	check(not _get_box(world).visible, "controle")
	Input.joy_connection_changed.emit(5, false)
	await press_key(KEY_SPACE)
	check(not _get_box(world).visible, "sem controle, não interage")
	await press_key(KEY_ENTER)
	check(not _get_box(world).visible, "teclado")
	await press_key(KEY_ENTER)
	check(_get_box(world).visible, "depois de assumir, interage")


func test_longest_content_fits_the_screen() -> void:
	var words := "palavras compridas "
	var world := await open_fixture([InputDevice.KEYBOARD, 1, 2, 3], func(files: Dictionary) -> void:
		files["npcs/ana.json"].name = words.repeat(3).left(CampaignSchema.MAX_NAME_LENGTH - 1)
		var node: Dictionary = files["dialogues/ana.json"].nodes[0]
		node.text = words.repeat(30).left(CampaignSchema.MAX_TEXT_LENGTH - 1)
		while node.options.size() < CampaignSchema.MAX_OPTIONS:
			node.options.append({})
		for option: Dictionary in node.options:
			option.text = words.repeat(9).left(CampaignSchema.MAX_OPTION_LENGTH - 1)
	)
	for slot in PlayerRoster.get_slots():
		slot.sheet.character_name = "W".repeat(CharacterSheet.MAX_NAME_LENGTH)
		await _approach(world, slot.index)
	await wait_frames(3)
	var prompts: Control = world.get_node("AdventureUi/InteractionPrompts")
	check(_SAFE_AREA.encloses(prompts.get_global_rect()), "avisos: %s" % prompts.get_global_rect())
	check(prompts.get_children().all(func(p: Control) -> bool: return p.visible), "quatro avisos")

	await press(3, JOY_BUTTON_A)
	await _skip_pages(3, _get_box(world))
	await wait_frames(3)
	var box := _get_box(world)
	check(_SAFE_AREA.encloses(box.get_global_rect()), "conversa: %s" % box.get_global_rect())
	check(box.get_node("%Options").get_child_count() == CampaignSchema.MAX_OPTIONS, "respostas")
	for label: Label in box.find_children("*", "Label", true, false):
		check(label.get_theme_font_size("font_size") >= 18, "%s legível na TV" % label.name)
		check(label.get_visible_line_count() == label.get_line_count(), "%s inteiro" % label.name)
		check(not label.clip_text, "%s sem corte" % label.name)

	# A janela encolhe de novo em uma fala curta, respondida com "Não.".
	var tall := box.size.y
	await press(3, JOY_BUTTON_DPAD_DOWN)
	await press(3, JOY_BUTTON_A)
	await wait_frames(3)
	check(box.size.y < tall / 1.5, "fala curta: %s de %s" % [box.size.y, tall])
	check(is_equal_approx(box.get_global_rect().end.y, _SAFE_AREA.end.y), "encostada na base")


func test_long_speech_is_split_into_pages() -> void:
	var speech := "".join(range(80).map(func(number: int) -> String: return "p%d " % number))
	var world := await open_fixture([InputDevice.KEYBOARD, 1], func(files: Dictionary) -> void:
		files["dialogues/ana.json"].nodes[0].text = speech + "\n\nFim?"
	)
	for device: int in [InputDevice.KEYBOARD, 1]:
		var index := maxi(device, 0)
		await _approach(world, index)
		await confirm(device, KEY_ENTER)
		var box := _get_box(world)
		var text_label: Label = box.get_node("%TextLabel")
		var options := box.get_node("%Options")
		var read := ""
		var page_count := 0
		while box.visible and page_count < 10:
			await wait_frames(2)
			page_count += 1
			read += text_label.text + " "
			check(text_label.get_line_count() <= 3, "até três linhas por página")
			if options.get_child_count() > 1:
				break
			check(box.get_node("%PageLabel").text.begins_with("Página %d de" % page_count), "número")
			await confirm(device, KEY_ENTER)
		check(page_count > 1, "mais de uma página")
		check(read.split(" ", false).size() == 81, "nenhuma palavra cortada: %s" % read)
		check(read.contains("p79") and read.contains("Fim?"), "até o fim")
		check(options.get_child_count() == 2, "respostas na última página")
		if device == InputDevice.KEYBOARD:
			await press_key(KEY_DOWN)
		else:
			await press(device, JOY_BUTTON_DPAD_DOWN)
		await confirm(device, KEY_ENTER)
		check(_get_text(box) == "Até logo.", "responde depois de ler")
		check(box.get_node("%PageLabel").text.is_empty(), "fala curta, sem número de página")
		await confirm(device, KEY_ENTER)


func test_pages_end_with_a_sentence() -> void:
	var sentence := "Esta frase tem um tamanho comum para uma conversa na vila. "
	var world := await open_fixture([0], func(files: Dictionary) -> void:
		files["dialogues/ana.json"].nodes[0].text = sentence.repeat(6)
	)
	await _approach(world, 0)
	await press(0, JOY_BUTTON_A)
	var box := _get_box(world)
	check(box.get_node("%PageLabel").text == "Página 1 de 2", "duas páginas")
	check(_get_text(box).ends_with("vila."), "não divide a frase: %s" % _get_text(box))
	await press(0, JOY_BUTTON_A)
	check(_get_text(box).begins_with("Esta frase"), "a próxima começa em outra frase")


func test_demo_conversations_follow_the_story() -> void:
	NextAdventure.campaign_directory = _DEMO_DIRECTORY
	var world := await open_adventure([InputDevice.KEYBOARD, 1])
	var box := _get_box(world)
	var story: Story = world.get_node("Story")
	story.heroes[1].character_class = CharacterCatalog.find_class("mage")
	check(_get_npcs(world).size() == 2, "Helena e Ivo")

	# Antes da missão, Ivo não ajuda.
	await _talk(world, 0, "Guarda Ivo")
	check(box.get_node("%Options").get_child_count() == 1, "só encerrar")
	await press_key(KEY_ENTER)
	check(not box.visible, "encerrou")

	# Helena explica e entrega a missão.
	await _talk(world, 0, "Prefeita Helena")
	var request := _get_text(box)
	await press_key(KEY_DOWN)
	await press_key(KEY_ENTER, 2)
	check(_get_text(box) == request, "a pergunta volta ao pedido")
	await press_key(KEY_ENTER, 2)
	check(not box.visible, "aceitou")
	check(story.get_quest_state("missing_teo") == QuestLog.ACTIVE, "missão ativa")
	await _talk(world, 1, "Prefeita Helena")
	check(_get_text(box) != request, "Helena agora pergunta por notícias")
	check(box.get_node("%Options").get_child_count() == 2, "sem o mapa, não há o que contar")
	await press(1, JOY_BUTTON_DPAD_DOWN)
	await press(1, JOY_BUTTON_A)
	check(not box.visible, "ainda sem notícias")

	# Ivo oferece uma resposta a mais ao guerreiro.
	await _talk(world, 1, "Guarda Ivo")
	check(box.get_node("%Options").get_child_count() == 2, "mago: convencer ou insistir")
	await press(1, JOY_BUTTON_DPAD_DOWN)
	while box.visible:
		await press(1, JOY_BUTTON_A)
	check(story.is_objective_done("missing_teo", "ask_guard"), "objetivo concluído")
	await _talk(world, 0, "Guarda Ivo")
	check(_get_text(box).begins_with("Já contei"), "Ivo lembra da conversa")


func _get_npcs(world: World) -> Array[Npc]:
	var npcs: Array[Npc] = []
	npcs.assign(world.get_node("Entities").get_children())
	return npcs


func _get_box(world: World) -> DialogueBox:
	return world.get_node("AdventureUi/DialogueBox")


func _get_text(box: DialogueBox) -> String:
	return box.get_node("%TextLabel").text


func _get_selected(box: DialogueBox) -> int:
	var rows := box.get_node("%Options").get_children()
	return rows.find_custom(func(row: MenuRow) -> bool: return row.is_selected)


## Coloca o jogador perto de um NPC, cada um de um lado.
func _approach(world: World, index: int, npc: Npc = null) -> void:
	if npc == null:
		npc = _get_npcs(world)[0]
	var side := Vector2.DOWN.rotated(index * PI / 2.0)
	get_characters(world)[index].global_position = npc.global_position + side * 28.0
	await wait_physics(4)


## Avança até a página com as respostas.
func _skip_pages(device: int, box: DialogueBox) -> void:
	for _page in 10:
		if box.get_node("%Options").get_child_count() > 1:
			return
		await confirm(device, KEY_ENTER)


## Leva o jogador até o NPC com o nome e abre a conversa.
func _talk(world: World, index: int, npc_name: String) -> void:
	for npc in _get_npcs(world):
		if npc.get_node("NameLabel").text == npc_name:
			for character in get_characters(world):
				character.global_position = npc.global_position + Vector2(0.0, 100.0)
			await _approach(world, index, npc)
	await confirm(PlayerRoster.get_slots()[index].device_id, KEY_ENTER)
	check(_get_box(world).visible, "conversa com %s" % npc_name)


## Repetição que o sistema envia enquanto a tecla é mantida.
func _send_echo(key: Key) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = key
	event.keycode = key
	event.pressed = true
	event.echo = true
	Input.parse_input_event(event)
