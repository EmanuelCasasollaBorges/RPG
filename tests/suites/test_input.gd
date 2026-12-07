extends TestSuite


func test_deadzone_ignores_slack_and_keeps_full_range() -> void:
	check(Gamepad.apply_deadzone(Vector2(0.1, 0.1)) == Vector2.ZERO, "folga do analógico ignorada")
	check(Gamepad.apply_deadzone(Vector2.RIGHT).is_equal_approx(Vector2.RIGHT), "alcance total")
	check(Gamepad.apply_deadzone(Vector2.ONE).length() <= 1.001, "diagonal não é mais rápida")


func test_keyboard_reads_wasd_and_arrows() -> void:
	var directions: Dictionary[Key, Vector2] = {
		KEY_W: Vector2.UP, KEY_A: Vector2.LEFT, KEY_S: Vector2.DOWN, KEY_D: Vector2.RIGHT,
		KEY_UP: Vector2.UP, KEY_LEFT: Vector2.LEFT,
		KEY_DOWN: Vector2.DOWN, KEY_RIGHT: Vector2.RIGHT,
	}
	for key in directions:
		set_key(key, true)
		await wait_frames(1)
		var key_name := OS.get_keycode_string(key)
		check(Keyboard.get_move_vector() == directions[key], "tecla %s" % key_name)
		set_key(key, false)
		await wait_frames(1)

	set_key(KEY_W, true)
	set_key(KEY_RIGHT, true)
	await wait_frames(1)
	check(is_equal_approx(Keyboard.get_move_vector().length(), 1.0), "diagonal normalizada")


func test_menu_input_identifies_each_device() -> void:
	var issued := await _record(func() -> void:
		await press(0, JOY_BUTTON_A)
		await press(3, JOY_BUTTON_DPAD_LEFT)
		await press_key(KEY_S)
		await press_key(KEY_ESCAPE)
	)
	var expected := [
		[0, MenuInput.Command.CONFIRM],
		[3, MenuInput.Command.LEFT],
		[InputDevice.KEYBOARD, MenuInput.Command.DOWN],
		[InputDevice.KEYBOARD, MenuInput.Command.BACK],
	]
	check(issued == expected, "comandos recebidos: %s" % [issued])


func test_menu_input_repeats_only_while_held() -> void:
	var counts: Array[int] = []
	var issued := await _record(func() -> void:
		tilt(1, Vector2.DOWN)
		await wait_frames(60)
		tilt(1, Vector2.ZERO)
		await wait_frames(2)
	)
	counts.append(issued.size())
	check(counts[0] >= 5 and counts[0] <= 9, "repetições em 1 segundo: %d" % counts[0])

	issued = await _record(func() -> void: await wait_frames(60))
	check(issued.is_empty(), "nada após soltar")


func test_menu_input_ignores_stick_wobble() -> void:
	var issued := await _record(func() -> void:
		for strength: float in [0.9, 0.6, 0.75, 0.6, 0.9]:
			tilt(0, Vector2.RIGHT * strength)
			await wait_frames(1)
	)
	check(issued.size() == 1, "oscilação conta uma vez: %d" % issued.size())


func test_typing_keeps_letters_out_of_commands() -> void:
	var issued := await _record(func() -> void:
		await type_text("wasd")
		await press_key(KEY_SPACE)
		await press_key(KEY_ENTER)
	, true)
	check(issued == [[InputDevice.KEYBOARD, MenuInput.Command.START]], "só Enter: %s" % [issued])


## Executa a ação e retorna os comandos emitidos, como `[dispositivo, comando]`.
func _record(action: Callable, is_typing := false) -> Array:
	var issued := []
	var menu_input := MenuInput.new()
	menu_input.is_typing = is_typing
	menu_input.command_issued.connect(
		func(device: int, command: MenuInput.Command) -> void: issued.append([device, command])
	)
	add_child(menu_input)
	await action.call()
	menu_input.free()
	return issued
