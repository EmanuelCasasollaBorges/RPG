extends TestSuite


func test_single_player_can_play() -> void:
	var world := await open_adventure([2])
	var character := get_characters(world)[0]
	var origin := character.global_position
	tilt(2, Vector2.DOWN)
	await wait_physics(20)
	check(character.global_position.y > origin.y + 10.0, "jogador único se move")


func test_each_controller_moves_only_its_character() -> void:
	await _check_independent_movement(DEVICES)


func test_keyboard_and_controllers_play_together() -> void:
	await _check_independent_movement([InputDevice.KEYBOARD, 1, 2, 3])


func test_keyboard_also_moves_player_one_with_a_controller() -> void:
	var world := await open_adventure([0, 1])
	var characters := get_characters(world)
	var origins := characters.map(func(c: PlayerCharacter) -> Vector2: return c.global_position)
	set_key(KEY_S, true)
	await wait_physics(20)
	check(characters[0].global_position.y > origins[0].y + 10.0, "jogador 1 se move")
	check(characters[1].global_position == origins[1], "jogador 2 fica parado")


func test_obstacles_block_movement() -> void:
	var world := await open_adventure([0])
	var character := get_characters(world)[0]
	var bounds: Rect2 = world.get_node("Map").get_bounds()
	var obstacles: TileMapLayer = world.get_node("Map/Obstacles")

	# Da estrada até a muralha oeste.
	character.global_position = Vector2(200.0, 640.0)
	tilt(0, Vector2.LEFT)
	await wait_physics(180)
	var wall_edge := bounds.position.x + obstacles.tile_set.tile_size.x
	check(character.global_position.x > wall_edge, "não atravessa a muralha")
	check(character.global_position.x < wall_edge + 12.0, "chega até a muralha")

	# Encostado na muralha, ainda desliza ao longo dela.
	var origin := character.global_position
	tilt(0, Vector2(-1.0, 1.0).normalized())
	await wait_physics(30)
	check(character.global_position.y > origin.y + 30.0, "desliza pela muralha")


func test_water_blocks_and_bridge_allows_crossing() -> void:
	var world := await open_adventure([0])
	var character := get_characters(world)[0]
	var river_east_edge := 50.0 * 32.0

	character.global_position = Vector2(41.5, 22.5) * 32.0
	tilt(0, Vector2.RIGHT)
	await wait_physics(240)
	check(character.global_position.x < river_east_edge, "a água bloqueia")

	character.global_position = Vector2(40.0, 20.0) * 32.0
	await wait_physics(240)
	check(character.global_position.x > river_east_edge, "a ponte permite atravessar")


func test_camera_always_shows_the_whole_party() -> void:
	var world := await open_adventure(DEVICES)
	var party: Party = world.get_node("Party")
	var camera: PartyCamera = world.get_node("PartyCamera")
	var bounds: Rect2 = world.get_node("Map").get_bounds()
	var initial_zoom := camera.zoom.x
	var widest := Vector2.ZERO

	# Cada par puxa para um lado; depois todos seguem juntos até um canto do mapa.
	var phases: Array[Array] = [
		[Vector2.LEFT, Vector2.LEFT, Vector2.RIGHT, Vector2.RIGHT],
		[Vector2.UP, Vector2.DOWN, Vector2.UP, Vector2.DOWN],
		[Vector2(-1, -1), Vector2(-1, -1), Vector2(-1, -1), Vector2(-1, -1)],
	]
	for phase in phases:
		for device in DEVICES:
			tilt(device, phase[device].normalized())
		for _tick in 600:
			await get_tree().physics_frame
			widest = widest.max(party.get_area().size)
			var view := Rect2(Vector2.ZERO, camera.get_viewport_rect().size / camera.zoom)
			view.position = camera.get_screen_center_position() - view.size / 2.0
			if not view.encloses(party.get_area()) or not bounds.grow(1.0).encloses(view):
				check(false, "grupo %s fora da tela %s" % [party.get_area(), view])
				return

	check(widest.x > 1000.0, "o grupo chegou a se espalhar (%s)" % widest)
	check(widest.x <= party.max_spread.x + 1.0, "distância máxima em x")
	check(widest.y <= party.max_spread.y + 1.0, "distância máxima em y")
	check(initial_zoom > camera.min_zoom, "a câmera aproxima com o grupo reunido")


func test_controller_lost_during_adventure_can_be_replaced() -> void:
	var world := await open_adventure([0, 1])
	var character := get_characters(world)[1]
	var notice: PanelContainer = world.get_node("ControllerNotice/Panel")
	check(not notice.visible, "sem aviso no início")

	tilt(1, Vector2.DOWN)
	await wait_physics(5)
	Input.joy_connection_changed.emit(1, false)
	await wait_physics(2)
	var origin := character.global_position
	await wait_physics(10)
	check(notice.visible, "aviso exibido")
	check(character.global_position == origin, "personagem para")

	await press(7, JOY_BUTTON_A)
	tilt(7, Vector2.DOWN)
	await wait_physics(10)
	check(not notice.visible, "aviso removido")
	check(character.global_position.y > origin.y, "outro controle assume o personagem")
	tilt(7, Vector2.ZERO)


func test_player_one_can_continue_on_the_keyboard() -> void:
	var world := await open_adventure([0])
	var notice: PanelContainer = world.get_node("ControllerNotice/Panel")
	Input.joy_connection_changed.emit(0, false)
	check(notice.visible, "aviso exibido")
	await press_key(KEY_ENTER)
	check(not notice.visible, "Enter assume o jogador 1")


## Cada dispositivo pede uma direção, e cada personagem deve seguir só a sua.
func _check_independent_movement(devices: Array[int]) -> void:
	var world := await open_adventure(devices)
	var characters := get_characters(world)
	var directions: Array[Vector2] = [Vector2.LEFT, Vector2.DOWN, Vector2.ZERO, Vector2.RIGHT]
	var origins := characters.map(func(c: PlayerCharacter) -> Vector2: return c.global_position)

	for index in devices.size():
		if devices[index] == InputDevice.KEYBOARD:
			set_key(KEY_A, true)
		else:
			tilt(devices[index], directions[index])
	await wait_physics(30)

	for index in characters.size():
		var moved: Vector2 = characters[index].global_position - origins[index]
		var is_expected := moved.normalized().is_equal_approx(directions[index])
		check(is_expected, "jogador %d: deslocamento %s" % [index + 1, moved])
