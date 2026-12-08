extends TestSuite


func test_lobby_joins_with_enter_and_leaves_with_escape() -> void:
	await _open_lobby_from_menu()
	await press_key(KEY_ENTER)
	var slot := PlayerRoster.find_by_device(InputDevice.KEYBOARD)
	check(slot != null and slot.index == 0, "Enter ocupa a vaga 1")
	await press_key(KEY_ESCAPE)
	check(PlayerRoster.get_occupied_slots().is_empty(), "Esc libera a vaga")
	check(current_screen() is Lobby, "e continua na sala")
	await press_key(KEY_ESCAPE)
	await wait_frames(2)
	check(current_screen() is MainMenu, "Esc sem vaga volta ao menu")


func test_lobby_joins_with_mouse() -> void:
	var lobby := await _open_lobby_from_menu()
	var cards: Array[Node] = lobby.get_node("%Cards").get_children()
	await click(cards[2])
	check(PlayerRoster.get_occupied_slots().is_empty(), "o mouse não ocupa a vaga 3")
	await click(lobby.get_node("%ContinueButton"))
	check(current_screen() is Lobby, "sem jogadores não continua")
	await click(cards[0])
	check(PlayerRoster.find_by_device(InputDevice.KEYBOARD) != null, "clique ocupa a vaga 1")
	await click(lobby.get_node("%ContinueButton"))
	await wait_frames(2)
	check(current_screen() is CharacterCreation, "clique em Continuar avança")


func test_lobby_frees_slot_when_controller_disconnects() -> void:
	await _open_lobby_from_menu()
	await press(0, JOY_BUTTON_A)
	check(PlayerRoster.get_occupied_slots().size() == 1, "jogador entrou")
	Input.joy_connection_changed.emit(0, false)
	check(PlayerRoster.get_occupied_slots().is_empty(), "vaga liberada")


func test_lobby_only_continues_with_a_joined_player() -> void:
	await _open_lobby_from_menu()
	await press(0, JOY_BUTTON_START)
	check(current_screen() is Lobby, "sem vaga não continua")
	await press(0, JOY_BUTTON_B)
	await wait_frames(2)
	check(current_screen() is MainMenu, "sem vaga, sair volta ao menu")


func test_fullscreen_choice_is_saved() -> void:
	SceneRouter.go_to_main_menu()
	await wait_frames(3)
	check(not DisplaySettings.load_fullscreen_preference(), "desligada por padrão")
	await press_key(KEY_DOWN)
	await press_key(KEY_ENTER)
	check(DisplaySettings.load_fullscreen_preference(), "ligada pelo menu e gravada")
	DisplaySettings.set_fullscreen(false)
	check(not DisplaySettings.load_fullscreen_preference(), "desligada e gravada")


func test_escape_pauses_and_resumes() -> void:
	var world := await open_adventure([InputDevice.KEYBOARD])
	var character := get_characters(world)[0]
	var menu: PauseMenu = world.get_node("PauseMenu")
	check(not menu.visible, "a aventura começa sem pausa")

	await press_key(KEY_ESCAPE)
	check(menu.visible and get_tree().paused, "Esc pausa")
	var origin := character.global_position
	set_key(KEY_D, true)
	await wait_physics(20)
	check(character.global_position == origin, "nada se move na pausa")

	await press_key(KEY_ESCAPE)
	check(not menu.visible and not get_tree().paused, "Esc retoma")
	await wait_physics(20)
	check(character.global_position.x > origin.x, "o movimento volta")


func test_pause_works_with_a_players_controller() -> void:
	var world := await open_adventure([2])
	var menu: PauseMenu = world.get_node("PauseMenu")
	await press(1, JOY_BUTTON_START)
	check(not menu.visible, "controle sem jogador não pausa")
	await press(2, JOY_BUTTON_START)
	check(menu.visible, "Start de um jogador pausa")
	await press(2, JOY_BUTTON_A)
	check(not menu.visible, "Continuar retoma")


func test_pause_returns_to_main_menu() -> void:
	await open_adventure([0])
	await press_key(KEY_ESCAPE)
	# Depois de continuar, tela cheia e dificuldade.
	await press_key(KEY_DOWN, 3)
	await press_key(KEY_ENTER)
	await wait_frames(3)
	check(current_screen() is MainMenu, "menu principal aberto")
	check(not get_tree().paused, "sem pausa no menu")
	check(PlayerRoster.get_occupied_slots().is_empty(), "nova campanha começa sem jogadores")


func _open_lobby_from_menu() -> Lobby:
	SceneRouter.go_to_main_menu()
	await wait_frames(3)
	await press_key(KEY_ENTER)
	await wait_frames(3)
	return current_screen() as Lobby
