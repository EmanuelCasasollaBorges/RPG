extends TestSuite
## Menus das aventuras: continuar, carregar, duplicar, excluir, reunir o grupo e ver os personagens.

const _KEYBOARD := InputDevice.KEYBOARD


func test_first_time_has_nothing_to_continue() -> void:
	var menu := await _open_menu()
	check(not menu.get_node("%ContinueButton").visible, "sem aventuras, não há o que continuar")
	check(menu.get_node("%NewCampaignButton").has_focus(), "o foco é em uma nova")
	await press(0, JOY_BUTTON_DPAD_DOWN)
	await press(0, JOY_BUTTON_A)
	await wait_frames(3)
	var screen := current_screen() as SavesScreen
	check(screen != null and screen.get_node("%EmptyLabel").visible, "a lista vazia se explica")
	await press(0, JOY_BUTTON_A)
	await press(0, JOY_BUTTON_X)
	await press(0, JOY_BUTTON_Y)
	check(current_screen() == screen, "e nada acontece nela")
	await press(0, JOY_BUTTON_B)
	await wait_frames(3)
	check(current_screen() is MainMenu, "voltar")


func test_continues_the_latest_with_other_controllers() -> void:
	await _save_adventures(1)
	var menu := await _open_menu()
	check(menu.get_node("%ContinueButton").has_focus(), "continuar vem primeiro")
	check("Vila do Carvalho" in menu.get_node("%LatestLabel").text, "com o lugar")
	await press(5, JOY_BUTTON_A)
	await wait_frames(3)
	var screen := current_screen() as GatheringScreen
	check(screen != null, "reúne o grupo")
	check(PlayerRoster.get_occupied_slots().size() == 2, "com todos os heróis")
	check(screen.get_node("%ContinueButton").disabled, "e sem ninguém ainda")
	await press(5, JOY_BUTTON_START)
	check(current_screen() == screen, "não começa sem jogadores")
	await press(5, JOY_BUTTON_A)
	await press(5, JOY_BUTTON_DPAD_RIGHT)
	check(PlayerRoster.find_by_device(5).index == 1, "dá para trocar de herói")
	await press(7, JOY_BUTTON_A)
	check(PlayerRoster.find_by_device(7).index == 0, "o outro fica com o que sobrou")
	await press(7, JOY_BUTTON_DPAD_RIGHT)
	check(PlayerRoster.find_by_device(7).index == 0, "ninguém toma o herói de outro")
	await press(5, JOY_BUTTON_B)
	check(PlayerRoster.get_slots()[1].is_absent, "dá para devolver")
	await press(5, JOY_BUTTON_A)
	await press(7, JOY_BUTTON_START)
	await wait_frames(4)
	var world := current_screen() as World
	check(world != null and get_characters(world).size() == 2, "a aventura continua")
	check(PlayerRoster.find_by_device(5).index == 1, "com os controles novos")


func test_gathering_with_keyboard_and_mouse() -> void:
	await _save_adventures(1)
	await _open_menu()
	await press_key(KEY_ENTER)
	await wait_frames(3)
	var screen := current_screen() as GatheringScreen
	await click(screen.get_node("%Cards").get_child(1))
	check(PlayerRoster.find_by_device(_KEYBOARD).index == 1, "o clique escolhe qualquer herói")
	await click(screen.get_node("%Cards").get_child(0))
	check(PlayerRoster.find_by_device(_KEYBOARD).index == 0, "e troca")
	await press_key(KEY_RIGHT)
	check(PlayerRoster.find_by_device(_KEYBOARD).index == 1, "as setas também")
	await press_key(KEY_ESCAPE)
	check(PlayerRoster.get_present_slots().is_empty(), "Esc devolve")
	await press_key(KEY_ESCAPE)
	await wait_frames(3)
	check(current_screen() is SavesScreen, "e depois volta à lista")
	check(NextAdventure.get_saved() == null, "sem deixar a aventura pendente")


func test_saves_screen_describes_each_adventure() -> void:
	await _save_adventures(2)
	var screen := await _open_saves()
	check(screen._rows.size() == 2, "as duas")
	var text := _read(screen.get_node("%Details"))
	for part: String in ["O sumiço de Téo", "Vila do Carvalho", "1 h 02 min", "Aventura", "Ana",
		"Guerreiro, nível 1", "Bia"]:
		check(part in text, "mostra '%s'" % part)
	check(SaveTexts.get_date(SaveStore.load_latest().saved_at) in text, "e a data")


func test_duplicates_and_deletes_after_asking() -> void:
	await _save_adventures(1)
	var screen := await _open_saves()
	var box: ConfirmBox = screen.get_node("ConfirmBox")
	var original := SaveStore.load_latest().id
	await press(0, JOY_BUTTON_X)
	check(box.visible, "pergunta antes de duplicar")
	await press(0, JOY_BUTTON_DPAD_RIGHT)
	await press(0, JOY_BUTTON_A)
	await wait_frames(2)
	check(SaveStore.load_all().size() == 2 and screen._rows.size() == 2, "duplicada")
	await press(0, JOY_BUTTON_Y)
	check(box.visible, "pergunta antes de excluir")
	await press(0, JOY_BUTTON_A)
	await wait_frames(2)
	check(SaveStore.load_all().size() == 2, "o primeiro botão é desistir")
	check(current_screen() == screen, "e a resposta não vale também para a lista")
	var chosen := screen._adventures[screen._cursor].id
	await press(0, JOY_BUTTON_Y)
	await press(0, JOY_BUTTON_DPAD_RIGHT)
	await press(0, JOY_BUTTON_A)
	await wait_frames(2)
	var left := SaveStore.load_all()
	check(left.size() == 1 and left[0].id != chosen, "exclui só a escolhida")
	check(original in [chosen, left[0].id], "a outra continua")


func test_unusable_adventures_explain_themselves() -> void:
	await _save_adventures(1)
	var adventure := SaveStore.load_latest()
	adventure.campaign_id = "gone"
	adventure.state.story.campaign = "gone"
	adventure.campaign_name = "Outra"
	SaveStore.write(adventure)
	var file := FileAccess.open(SaveStore.directory.path_join("1-bad.save"), FileAccess.WRITE)
	file.store_string("lixo")
	file.close()
	var screen := await _open_saves()
	await press(0, JOY_BUTTON_A)
	await wait_frames(3)
	check(current_screen() == screen, "não abre")
	check("não está instalada" in screen.get_node("%MessageLabel").text, "diz que falta a campanha")
	await press(0, JOY_BUTTON_DPAD_DOWN)
	check("danificados" in _read(screen.get_node("%Details")), "e que o arquivo está danificado")
	await press(0, JOY_BUTTON_A)
	await press(0, JOY_BUTTON_X)
	check(not screen.get_node("ConfirmBox").visible, "não dá para duplicar um danificado")
	check(SaveStore.load_all().size() == 2, "nada some")


func test_characters_screen_lists_and_creates() -> void:
	CharacterStore.save(create_sheet("Ana"))
	await _save_adventures(1)
	SceneRouter.go_to_characters()
	await wait_frames(3)
	var screen := current_screen() as CharactersScreen
	check(screen._rows.size() == 1 and "Ana" in _read(screen.get_node("%Details")), "a salva")
	check("nenhuma aventura" in _read(screen.get_node("%Details")), "fora das aventuras")
	await press(3, JOY_BUTTON_X)
	await wait_frames(3)
	var creation := current_screen() as CharacterCreation
	check(creation != null and creation._panels.size() == 1, "cria com quem pediu")
	check(PlayerRoster.find_by_device(3) != null, "no controle dele")
	await press(3, JOY_BUTTON_DPAD_DOWN)
	await press(3, JOY_BUTTON_A)
	await press(3, JOY_BUTTON_A)
	await wait_frames(3)
	check(current_screen() is CharactersScreen, "ao terminar, volta à lista, e não à aventura")
	await press(3, JOY_BUTTON_B)
	await wait_frames(3)
	check(current_screen() is MainMenu and not CharacterCreation.is_workshop, "e ao menu")


func test_chooses_between_installed_campaigns() -> void:
	CampaignFixture.load_changed()
	var installed := CampaignLibrary.list().size()
	CampaignLibrary.directories.append("user://tests")
	var menu := await _open_menu()
	menu.get_node("%NewCampaignButton").pressed.emit()
	await wait_frames(3)
	var screen := current_screen() as CampaignsScreen
	CampaignLibrary.directories.pop_back()
	check(screen != null and screen._rows.size() == installed + 1, "com várias, pergunta")
	if screen == null:
		return
	var fixture_id: String = CampaignFixture.create_files()["campaign.json"].id
	var selected := await focus_campaign(screen, 0, fixture_id)
	if not selected:
		return
	check("Campanha dos testes." in _read(screen.get_node("%Details")), "descreve")
	CampaignFixture.write("quests/rescue.json", "{")
	await press(0, JOY_BUTTON_A)
	await wait_frames(3)
	check("erros" in screen.get_node("%MessageLabel").text, "uma com erros não abre")
	CampaignFixture.load_changed()
	await press(0, JOY_BUTTON_A)
	await wait_frames(3)
	check(current_screen() is Lobby, "e segue para a sala")
	check(NextAdventure.campaign_directory == CampaignFixture.DIRECTORY, "com a escolhida")
	NextAdventure.campaign_directory = NextAdventure.DEFAULT_DIRECTORY


## Grava aventuras iguais, de Ana e Bia, no começo da campanha do jogo.
func _save_adventures(count: int) -> void:
	NextAdventure.begin(NextAdventure.DEFAULT_DIRECTORY)
	var story := Story.new()
	story.campaign = CampaignLoader.new().load_from(NextAdventure.DEFAULT_DIRECTORY)
	story.current_map = story.campaign.start.map
	for player in 2:
		story.heroes[player] = create_hero_sheet(["warrior", "cleric"][player])
		story.heroes[player].apply_standard_set()
		story.heroes[player].character_name = ["Ana", "Bia"][player]
		story.heroes[player].id = "hero%d" % player
	for index in count:
		var adventure := SavedAdventure.new()
		adventure.saved_at = 1_796_700_000 + index * 1000
		adventure.played = 3720
		adventure.campaign_id = story.campaign.id
		adventure.campaign_version = story.campaign.version
		adventure.campaign_name = story.campaign.name
		adventure.place = story.campaign.maps[story.current_map].name
		adventure.chapter = story.get_chapter().name
		adventure.state = {
			"story": story.save_for_later(),
			"party": {
				"entry": story.campaign.start.entry,
				"positions": {"0": {"x": 600, "y": 400}, "1": {"x": 640, "y": 400}},
			},
			"master": {},
		}
		check(SaveStore.write(adventure) == OK, "grava")
	story.free()


func _open_menu() -> MainMenu:
	SceneRouter.go_to_main_menu()
	await wait_frames(3)
	return current_screen() as MainMenu


func _open_saves() -> SavesScreen:
	SceneRouter.go_to_saves()
	await wait_frames(3)
	return current_screen() as SavesScreen


func _read(root: Node) -> String:
	var text := ""
	for label: Label in root.find_children("*", "Label", true, false):
		text += label.text + "\n"
	return text
