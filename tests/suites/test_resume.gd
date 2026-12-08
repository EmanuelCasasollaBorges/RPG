extends TestSuite
## Salvar e continuar uma aventura de verdade: momentos, recusas, posições, controles e ausentes.

const _KEYBOARD := InputDevice.KEYBOARD


func test_saves_by_itself_after_arriving() -> void:
	var world := await open_fixture([0, 1])
	await _wait_save(world)
	var adventure := SaveStore.load_latest()
	check(adventure != null and adventure.is_usable(), "gravou ao chegar")
	check(adventure.campaign_id == "test" and adventure.campaign_version == "1.0.0", "a campanha")
	check(adventure.place == "Vila" and adventure.chapter == "Um", "lugar e capítulo")
	check(adventure.state.story.heroes.keys() == ["0", "1"], "os dois heróis")
	check(absi(adventure.saved_at - int(Time.get_unix_time_from_system())) < 120, "a hora")
	var sheets := adventure.create_sheets()
	check(sheets.keys() == [0, 1] and sheets[0].character_name == "Teste", "e as fichas")


func test_continues_in_the_same_state() -> void:
	var world := await open_fixture([0, 1], _add_gold)
	var story: Story = world.get_node("Story")
	story.apply([{"set_flag": "has_key"}, {"start_quest": "rescue"}])
	story.use_object("box", 1, story.heroes[1])
	await _close_windows(world)
	hurt(story.get_hero(1).vitality, 3)
	var characters := get_characters(world)
	characters[0].global_position += Vector2(30, 12)
	characters[1].global_position += Vector2(-24, 8)
	await wait_physics(2)
	check(world.get_node("SaveKeeper").save().is_empty(), "grava a pedido")
	var before := story.save_for_later()
	var places := characters.map(_round_position)
	var id := SaveStore.load_latest().id

	world = await resume_adventure({0: 5, 1: _KEYBOARD})
	story = world.get_node("Story")
	var after := story.save_for_later()
	for field: String in before:
		check(after[field] == before[field], "mesmo %s" % field)
	check(get_characters(world).map(_round_position) == places, "nos mesmos lugares")
	await wait_physics(40)
	await _close_windows(world)
	check(world.get_node("AdventureUi").find_save_problem().is_empty(), "nada do começo se repete")
	check(story.goods.purse.copper == before.goods.purse.copper, "nem o ouro inicial")
	check(story.can_use_object("box") and story.get_rewards() == before.rewards, "nem recompensas")
	world.get_node("SaveKeeper").save()
	check(SaveStore.load_all().size() == 1 and SaveStore.load_latest().id == id, "no mesmo arquivo")


func test_original_characters_are_never_written() -> void:
	var sheet := create_sheet("Ana")
	CharacterStore.save(sheet)
	var path := CharacterStore.directory.path_join(
		DirAccess.get_files_at(CharacterStore.directory)[0]
	)
	var bytes := FileAccess.get_file_as_bytes(path)
	PlayerRoster.claim(0)
	PlayerRoster.choose_sheet(PlayerRoster.get_slots()[0], CharacterStore.load_all()[0])
	PlayerRoster.lock()
	CampaignFixture.load_changed()
	NextAdventure.campaign_directory = CampaignFixture.DIRECTORY
	SceneRouter.go_to_world()
	await wait_frames(3)
	var world := current_screen() as World
	await finish_narrations(world)
	var story: Story = world.get_node("Story")
	story.apply([{"reward": {"text": "", "gold": 1, "experience": 900, "items": []}, "id": "big"}])
	await _close_windows(world)
	story.grow_alone()
	check(world.get_node("SaveKeeper").save().is_empty(), "grava")
	check(SaveStore.load_latest().create_sheets()[0].level == 3, "com o nível novo na aventura")
	check(FileAccess.get_file_as_bytes(path) == bytes, "e o personagem original intacto")
	check(DirAccess.get_files_at(CharacterStore.directory).size() == 1, "sem outros arquivos")


func test_explains_why_it_cannot_save() -> void:
	var world := await open_fixture([0])
	await _wait_save(world)
	var keeper: SaveKeeper = world.get_node("SaveKeeper")
	var story: Story = world.get_node("Story")
	var bytes := _read_save()
	GameEvents.publish(GameEvent.DIALOGUE_REQUESTED, {"dialogue": "ana", "npc": "ana", "player": 0})
	await wait_frames(2)
	check("conversa" in keeper.save(), "no meio de uma conversa")
	story.apply([{"set_flag": "has_key"}])
	GameEvents.publish(GameEvent.SAVE_REQUESTED)
	await wait_frames(80)
	check(_read_save() == bytes, "nem sozinho")
	await _close_windows(world)
	await _wait_save(world)
	check(_read_save() != bytes, "e grava assim que ela acaba")
	GameEvents.publish(GameEvent.JOURNAL_REQUESTED)
	await wait_frames(2)
	check("janela" in keeper.save(), "com uma janela aberta")


func test_pause_menu_saves() -> void:
	var world := await open_fixture([0])
	await _wait_save(world)
	var menu: PauseMenu = world.get_node("PauseMenu")
	var label: Label = menu.get_node("%SaveLabel")
	var story: Story = world.get_node("Story")
	story.apply([{"set_flag": "has_key"}])
	await press(0, JOY_BUTTON_START)
	check(menu.visible and "minuto" in label.text, "diz há quanto tempo salvou: %s" % label.text)
	menu.get_node("%SaveButton").pressed.emit()
	check(label.text == "Aventura salva.", "avisa")
	check(SaveStore.load_latest().state.story.flags.has("has_key"), "e salva mesmo em pausa")
	story.apply([{"clear_flag": "has_key"}])
	check(menu.get_node("%MainMenuButton").text == "Salvar e sair", "sair também salva")
	menu.get_node("%MainMenuButton").pressed.emit()
	await wait_frames(3)
	check(current_screen() is MainMenu, "volta ao menu")
	check(not SaveStore.load_latest().state.story.flags.has("has_key"), "com tudo gravado")


func test_leaving_without_saving_asks_first() -> void:
	var world := await open_fixture([0])
	await _wait_save(world)
	var bytes := _read_save()
	var menu: PauseMenu = world.get_node("PauseMenu")
	var box: ConfirmBox = menu.get_node("ConfirmBox")
	GameEvents.publish(GameEvent.DIALOGUE_REQUESTED, {"dialogue": "ana", "npc": "ana", "player": 0})
	await wait_frames(2)
	await press(0, JOY_BUTTON_START)
	check("conversa" in menu.get_node("%SaveLabel").text, "explica por que não salva")
	menu.get_node("%MainMenuButton").pressed.emit()
	await wait_frames(1)
	check(box.visible and current_screen() == world, "pergunta antes")
	await press(0, JOY_BUTTON_B)
	check(not box.visible and menu.visible and current_screen() == world, "dá para desistir")
	menu.get_node("%MainMenuButton").pressed.emit()
	await wait_frames(1)
	box.get_node("%YesButton").pressed.emit()
	await wait_frames(3)
	check(current_screen() is MainMenu and not get_tree().paused, "ou sair")
	check(_read_save() == bytes, "com o salvamento anterior intacto")


func test_disk_problem_keeps_the_previous_save() -> void:
	var world := await open_fixture([0])
	await _wait_save(world)
	var bytes := _read_save()
	var directory := SaveStore.directory
	# Um arquivo no lugar da pasta impede qualquer gravação.
	var blocker := FileAccess.open("user://tests/blocker", FileAccess.WRITE)
	blocker.close()
	SaveStore.directory = "user://tests/blocker"
	expected_error_count += 1
	var problem: String = world.get_node("SaveKeeper").save()
	SaveStore.directory = directory
	DirAccess.remove_absolute("user://tests/blocker")
	check("disco" in problem, "avisa: %s" % problem)
	check(world.get_node("AdventureUi/SaveNotice").visible, "na tela")
	check(_read_save() == bytes, "sem estragar o anterior")


## Quem já estava em uma área ao salvar não chega a ela de novo.
func test_regions_are_not_entered_twice() -> void:
	var world := await open_fixture([0], func(files: Dictionary) -> void:
		files["maps/village.json"].entities.append({
			"kind": "region", "id": "plaza", "spot": "plaza_corner", "radius": 60,
		})
	)
	var arrivals: Array[GameEvent] = []
	var listener := func(event: GameEvent) -> void:
		if event.type == GameEvent.REGION_ENTERED:
			arrivals.append(event)
	GameEvents.published.connect(listener)
	get_characters(world)[0].global_position = world.get_node("Map").get_spot_position("plaza_corner")
	await wait_physics(4)
	check(arrivals.size() == 1, "chega uma vez")
	world.get_node("SaveKeeper").save()
	world = await resume_adventure({0: 0})
	await wait_physics(60)
	check(arrivals.size() == 1, "carregar não conta")
	get_characters(world)[0].global_position += Vector2(200, 0)
	await wait_physics(4)
	get_characters(world)[0].global_position -= Vector2(200, 0)
	await wait_physics(4)
	check(arrivals.size() == 2, "mas voltar depois, sim")
	GameEvents.published.disconnect(listener)


func test_changed_campaign_returns_to_the_entry() -> void:
	var world := await open_fixture([0])
	var start := get_characters(world)[0].global_position
	get_characters(world)[0].global_position += Vector2(40, 20)
	await wait_physics(2)
	world.get_node("SaveKeeper").save()
	CampaignFixture.load_changed(func(files: Dictionary) -> void:
		files["campaign.json"].version = "1.1.0"
	)
	world = await resume_adventure({0: 0})
	check(get_characters(world)[0].global_position.distance_to(start) < 2.0, "o chão pode ter mudado")


func test_incompatible_campaign_is_refused() -> void:
	var world := await open_fixture([0])
	world.get_node("Story").apply([{"start_quest": "rescue"}])
	await _close_windows(world)
	world.get_node("SaveKeeper").save()
	var bytes := _read_save()
	var adventure := SaveStore.load_latest()
	adventure.state.story.told["gone"] = true
	NextAdventure.resume(adventure, CampaignFixture.DIRECTORY)
	expected_error_count += 1
	SceneRouter.go_to_world()
	await wait_frames(4)
	check(current_screen() is MainMenu, "volta ao menu")
	check(_read_save() == bytes, "sem tocar no arquivo")


func test_master_remembers_what_was_waiting() -> void:
	var world := await open_fixture([0], func(files: Dictionary) -> void:
		files["narrations/all.json"] = [
			{
				"id": "second", "when": {"event": "flag_changed", "flag": "has_key"},
				"after": ["first"], "text": "Segunda.",
			},
			{"id": "first", "when": {"event": "object_used", "object": "box"}, "text": "Primeira."},
		]
	)
	var story: Story = world.get_node("Story")
	story.apply([{"set_flag": "has_key"}])
	check(not story.has_told("second"), "espera a primeira")
	world.get_node("SaveKeeper").save()
	world = await resume_adventure({0: 0})
	story = world.get_node("Story")
	story.use_object("box", 0, story.heroes[0])
	check(story.has_told("first") and story.has_told("second"), "e continua a esperar depois de abrir")


func test_absent_hero_follows_the_group() -> void:
	var world := await open_fixture([0, 1, 2])
	world.get_node("SaveKeeper").save()
	world = await resume_adventure({1: 7})
	await finish_narrations(world)
	var party: Party = world.get_node("Party")
	check(party.get_characters().size() == 3, "ninguém sai do grupo")
	check(PlayerRoster.get_present_slots().size() == 1, "só uma pessoa veio")
	check(not world.get_node("ControllerNotice/%Panel").visible, "e ninguém é cobrado")
	var leader := party.get_characters()[1]
	var start := leader.global_position
	tilt(7, Vector2.RIGHT)
	await wait_physics(90)
	tilt(7, Vector2.ZERO)
	await wait_physics(60)
	check(leader.global_position.distance_to(start) > 100.0, "quem veio anda")
	for index: int in [0, 2]:
		var distance := party.get_characters()[index].global_position.distance_to(leader.global_position)
		check(distance < 130.0, "o ausente vai junto: %d" % distance)
	check(PlayerRoster.claim(3), "quem chega tarde assume um herói")
	check(not PlayerRoster.get_slots()[0].is_absent, "o primeiro livre")
	var late := party.get_characters()[0]
	start = late.global_position
	tilt(3, Vector2.LEFT)
	await wait_physics(30)
	tilt(3, Vector2.ZERO)
	check(late.global_position.x < start.x - 20.0, "e passa a comandá-lo")


func test_keyboard_goes_with_any_hero() -> void:
	var world := await open_fixture([0, 1])
	world.get_node("SaveKeeper").save()
	world = await resume_adventure({1: _KEYBOARD, 0: 4})
	check(PlayerRoster.find_commanded_by(_KEYBOARD).index == 1, "o teclado é de quem o escolheu")
	check(not PlayerRoster.get_slots()[0].accepts_keyboard(), "e não mais do jogador 1")
	world = await resume_adventure({1: 4})
	check(PlayerRoster.find_commanded_by(_KEYBOARD).index == 1, "sem dono, segue o primeiro que veio")


func test_absent_hero_waits_to_grow() -> void:
	var world := await open_fixture([0, 1])
	world.get_node("SaveKeeper").save()
	world = await resume_adventure({0: 0})
	GrowthWindow.is_automatic = false
	await finish_narrations(world)
	var story: Story = world.get_node("Story")
	var window: GrowthWindow = world.get_node("AdventureUi/GrowthWindow")
	story.grow_alone()
	for player: int in [0, 1]:
		check(story.get_hero(player).get_next_level() == 0, "os dois em dia")
	story.apply([{"reward": {"text": "", "gold": 0, "experience": 300, "items": []}, "id": "xp"}])
	await wait_frames(2)
	check(window.visible, "quem veio escolhe")
	story.grow(0, story.get_hero(0).plan_level())
	window._close()
	await wait_frames(2)
	check(not window.visible and story.get_hero(1).get_next_level() == 2, "quem não veio espera")
	check(world.find_save_problem().is_empty(), "sem prender o grupo")
	PlayerRoster.claim(6)
	await wait_frames(2)
	check(window.visible, "e escolhe quando chega")
	GrowthWindow.is_automatic = true


func _add_gold(files: Dictionary) -> void:
	files["campaign.json"].gold = 10


func _round_position(character: PlayerCharacter) -> Vector2:
	return character.global_position.round()


func _read_save() -> PackedByteArray:
	return FileAccess.get_file_as_bytes(
		SaveStore.directory.path_join(SaveStore.load_latest().id + ".save")
	)


## Espera o salvamento automático que estiver a caminho.
func _wait_save(world: World) -> void:
	for _frame in 400:
		if not world.get_node("SaveKeeper")._is_pending:
			return
		await wait_frames(1)
	check(false, "não gravou sozinho")


## Passa tudo o que estiver aberto, sempre na primeira opção.
func _close_windows(world: World) -> void:
	var ui: AdventureUi = world.get_node("AdventureUi")
	for _try in 60:
		await wait_frames(30)
		if not ui.has_window():
			return
		for slot in PlayerRoster.get_present_slots():
			await confirm(slot.device_id)
	check(false, "janelas sem fim")
