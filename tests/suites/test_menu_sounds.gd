extends TestSuite
## Sons dos menus, dos dados e dos avisos, e a tela de volumes.

var _played: Array[String] = []


func _ready() -> void:
	AudioManager.sounds.played.connect(_on_played)


func _exit_tree() -> void:
	NextAdventure.campaign_directory = "res://campaigns/missing_villager"
	CampaignFixture.clear()


func test_each_screen_has_its_music() -> void:
	var screens: Dictionary[Callable, String] = {
		SceneRouter.go_to_main_menu: "menu", SceneRouter.go_to_settings: "menu",
		SceneRouter.go_to_credits: "menu", SceneRouter.go_to_saves: "menu",
		SceneRouter.go_to_characters: "menu", SceneRouter.go_to_lobby: "creation",
	}
	var track := ""
	for open: Callable in screens:
		open.call()
		await wait_frames(3)
		check(AudioManager.music.playlist_id == screens[open], "%s" % current_screen().name)
		if screens[open] == "menu":
			check(track.is_empty() or AudioManager.music.track_id == track, "a faixa não recomeça")
			track = AudioManager.music.track_id


func test_focus_menu_sounds_only_when_something_happens() -> void:
	SceneRouter.go_to_main_menu()
	await wait_frames(3)
	check(_played.is_empty(), "abrir não faz som: %s" % [_played])
	await press_key(KEY_DOWN)
	check(_played == ["menu_move"], "descer: %s" % [_played])
	await wait_frames(10)
	_played.clear()
	await press_key(KEY_DOWN, 2)
	await wait_frames(10)
	_played.clear()
	await press_key(KEY_ENTER)
	await wait_frames(3)
	check(current_screen() is SettingsScreen, "abriu as configurações")
	check(_played == ["menu_confirm"], "confirmar: %s" % [_played])
	await wait_frames(10)
	_played.clear()
	await press_key(KEY_ESCAPE)
	await wait_frames(3)
	check(_played == ["menu_cancel"], "voltar: %s" % [_played])


func test_each_command_makes_at_most_one_sound() -> void:
	var creation := await open_creation([0, 1])
	_played.clear()
	await press(0, JOY_BUTTON_A)
	check(_played == ["menu_confirm"], "criar: %s" % [_played])
	await wait_frames(10)
	_played.clear()
	await press(0, JOY_BUTTON_START)
	check(_played == ["menu_refused"], "sem nome, recusado: %s" % [_played])
	await wait_frames(20)
	# O som anda no tempo do relógio, e não no dos quadros do teste.
	AudioManager.sounds.stop("menu_refused")
	_played.clear()
	await press(1, JOY_BUTTON_LEFT_SHOULDER)
	check(_played.is_empty(), "um botão que não faz nada se cala")
	await press(1, JOY_BUTTON_B)
	check(_played == ["menu_refused"], "o outro não pode voltar: %s" % [_played])
	check(creation != null, "criação aberta")


func test_windows_of_the_adventure() -> void:
	var world := await open_fixture([0, 1])
	var ui: AdventureUi = world.get_node("AdventureUi")
	var inventory: InventoryWindow = ui.get_node("InventoryWindow")
	_played.clear()
	GameEvents.publish(GameEvent.INVENTORY_REQUESTED, {"player": 0})
	await wait_frames(3)
	check(_played == ["window_open"], "abre: %s" % [_played])
	await wait_frames(20)
	_played.clear()
	await press(1, JOY_BUTTON_DPAD_RIGHT)
	check(_played.is_empty(), "quem não comanda não faz som")
	await press(0, JOY_BUTTON_DPAD_RIGHT)
	check(_played == ["menu_move"], "anda: %s" % [_played])
	await wait_frames(10)
	_played.clear()
	await press(0, JOY_BUTTON_RIGHT_SHOULDER)
	check(_played == ["page"], "muda de aba: %s" % [_played])
	await wait_frames(10)
	_played.clear()
	await press(0, JOY_BUTTON_B)
	check(not inventory.visible and _played == ["window_close"], "fecha: %s" % [_played])


func test_dice_announce_the_extremes() -> void:
	var die := DieView.new()
	add_child(die)
	await wait_frames(1)
	die.roll_to(7)
	check(_played.has("dice"), "rolar pela mesa")
	_played.clear()
	die.roll_time = 0.5
	die.roll_to(7)
	check(_played == ["die_quick"], "na luta, um toque")
	_played.clear()
	DieView.play_fate(7)
	check(_played.is_empty(), "um 7 não é nada")
	DieView.play_fate(20)
	check(_played == ["die_critical"], "20")
	AudioManager.sounds.stop("die_critical")
	DieView.play_fate(1)
	check(_played == ["die_critical", "die_fumble"], "1")
	die.free()


func test_volumes_change_with_keys_and_controllers() -> void:
	SceneRouter.go_to_settings()
	await wait_frames(3)
	await press_key(KEY_DOWN)
	await press_key(KEY_ENTER)
	var menu: SoundMenu = current_screen().get_node("SoundMenu")
	check(menu.visible, "o botão Som abre os volumes")
	await press_key(KEY_LEFT, 2)
	check(AudioManager.get_volume(AudioSettings.MASTER) == 90, "geral a 90")
	var bus := AudioServer.get_bus_index("Master")
	check(is_equal_approx(AudioServer.get_bus_volume_linear(bus), 0.81), "já se ouve")
	await press(0, JOY_BUTTON_DPAD_DOWN)
	await press(0, JOY_BUTTON_DPAD_RIGHT)
	check(AudioManager.get_volume(AudioSettings.MUSIC) == 85, "a música, com um controle")
	check(AudioSettings.load_volumes()[AudioSettings.MUSIC] == 85, "gravado na hora")
	set_key(KEY_LEFT, true)
	await wait_frames(120)
	set_key(KEY_LEFT, false)
	await wait_frames(2)
	var held := AudioManager.get_volume(AudioSettings.MUSIC)
	check(held < 40, "manter apertado repete: %d" % held)
	await wait_frames(30)
	check(AudioManager.get_volume(AudioSettings.MUSIC) == held, "e soltar para")
	await click(menu.get_node("%MuteButton"))
	check(AudioManager.is_muted() and AudioServer.is_bus_mute(bus), "silêncio")
	check(AudioSettings.load_muted(), "gravado")
	await click(menu.get_node("%RestoreButton"))
	check(not AudioManager.is_muted(), "os padrões ligam o som")
	check(AudioManager.get_volume(AudioSettings.MUSIC) == 80, "e voltam aos volumes do jogo")
	await press(0, JOY_BUTTON_B)
	check(not menu.visible and current_screen() is SettingsScreen, "voltar fecha só os volumes")


func test_volumes_open_from_the_pause() -> void:
	var world := await open_fixture([0])
	var pause: PauseMenu = world.get_node("PauseMenu")
	await press(0, JOY_BUTTON_START)
	check(pause.visible, "pausado")
	await click(pause.get_node("%SoundButton"))
	var menu: SoundMenu = pause.get_node("SoundMenu")
	check(menu.visible, "os volumes abrem na pausa")
	check(menu.get_node("%TrackLabel").text.begins_with("Tocando agora: "), "diz a música")
	await press(0, JOY_BUTTON_DPAD_LEFT)
	check(AudioManager.get_volume(AudioSettings.MASTER) == 95, "com o controle")
	await press(0, JOY_BUTTON_START)
	check(pause.visible and menu.visible, "Start não fecha a pausa por baixo")
	await press(0, JOY_BUTTON_B)
	check(pause.visible and not menu.visible, "volta para a pausa")
	await press(0, JOY_BUTTON_B)
	check(not pause.visible and not get_tree().paused, "e para o jogo")


func test_volume_bar_follows_the_mouse() -> void:
	SceneRouter.go_to_settings()
	await wait_frames(3)
	var menu: SoundMenu = current_screen().get_node("SoundMenu")
	menu.open()
	await wait_frames(2)
	var row: VolumeRow = menu.get_node("%Rows").get_child(2)
	var bar := row.get_bar()
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.button_mask = MOUSE_BUTTON_MASK_LEFT
	event.pressed = true
	event.position = row.get_global_rect().position + bar.position + Vector2(bar.size.x * 0.3, 4.0)
	event.global_position = event.position
	get_viewport().push_input(event, true)
	await wait_frames(1)
	check(AudioManager.get_volume(AudioSettings.EFFECTS) == 30, "um clique na barra")
	menu.close()


## Os pássaros e o vento cantam quando querem, e não são sons de menu.
func _on_played(id: String) -> void:
	if AudioLibrary.find_sound(id).channel != AudioSettings.AMBIENCE:
		_played.append(id)
