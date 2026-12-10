class_name TestSuite
extends Node
## Base das suítes: verificação e simulação de controles, teclado e mouse por eventos.

const DEVICES: Array[int] = [0, 1, 2, 3]

var failure_count := 0
## Erros que os testes da suíte causam de propósito. Qualquer outro reprova a execução.
var expected_error_count := 0
## Classes do grupo, na ordem das vagas. As que faltarem são guerreiros.
var party_classes: Array[String] = []


func check(condition: bool, description: String) -> void:
	if not condition:
		failure_count += 1
		printerr("    FALHOU: ", description)


## Fere até sobrar `left` de vida.
func hurt(vitality: Vitality, left: int) -> void:
	vitality.take([Damage.new(vitality.hit_points - left, Damage.PSYCHIC)])


## Aperta e solta um botão de controle, `times` vezes.
func press(device: int, button: JoyButton, times := 1) -> void:
	for _time in times:
		for is_pressed: bool in [true, false]:
			var event := InputEventJoypadButton.new()
			event.device = device
			event.button_index = button
			event.pressed = is_pressed
			Input.parse_input_event(event)
			await wait_frames(1)


func tilt(device: int, direction: Vector2) -> void:
	for axis: JoyAxis in [JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y]:
		var event := InputEventJoypadMotion.new()
		event.device = device
		event.axis = axis
		event.axis_value = direction.x if axis == JOY_AXIS_LEFT_X else direction.y
		Input.parse_input_event(event)


func set_key(key: Key, is_pressed: bool, unicode := 0) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = key
	event.keycode = key
	event.unicode = unicode if is_pressed else 0
	event.pressed = is_pressed
	Input.parse_input_event(event)


## Aperta e solta uma tecla, `times` vezes.
func press_key(key: Key, times := 1, unicode := 0) -> void:
	for _time in times:
		set_key(key, true, unicode)
		await wait_frames(1)
		set_key(key, false)
		await wait_frames(1)


func type_text(text: String) -> void:
	for character in text:
		var key := OS.find_keycode_from_string(character.to_upper())
		await press_key(key, 1, character.unicode_at(0))


func click(control: Control) -> void:
	# Calculada antes, porque o clique pode remover o controle da tela.
	var position := control.get_global_rect().get_center()
	for is_pressed: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = is_pressed
		event.position = position
		event.global_position = position
		# Direto na viewport, porque sem janela não há conversão de coordenadas.
		get_viewport().push_input(event, true)
		await wait_frames(1)


func release_inputs() -> void:
	for device in DEVICES:
		tilt(device, Vector2.ZERO)
	for key: Key in [KEY_W, KEY_A, KEY_S, KEY_D, KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT]:
		set_key(key, false)
	get_tree().paused = false
	await wait_frames(2)


func wait_frames(count: int) -> void:
	for _frame in count:
		await get_tree().process_frame


func wait_physics(count: int) -> void:
	for _tick in count:
		await get_tree().physics_frame


func current_screen() -> Node:
	return get_tree().current_scene


## Ficha completa, pronta para salvar ou jogar.
func create_sheet(character_name: String) -> CharacterSheet:
	var sheet := CharacterSheet.new()
	sheet.character_name = character_name
	for attribute in [Attributes.STRENGTH, Attributes.DEXTERITY, Attributes.CONSTITUTION]:
		while sheet.raise_attribute(attribute):
			pass
	choose_skills(sheet)
	return sheet


## Ficha sem nome nem perícias, com os valores iniciais dados e os outros no mínimo. Só para
## conferir contas: os pontos podem sobrar.
func create_sheet_as(class_id: String, race_id: String, values := {}) -> CharacterSheet:
	var sheet := CharacterSheet.new()
	sheet.character_class = CharacterCatalog.find_class(class_id)
	sheet.race = CharacterCatalog.find_race(race_id)
	for attribute: String in values:
		while sheet.get_base_attribute(attribute) < values[attribute]:
			if not sheet.raise_attribute(attribute):
				check(false, "valores que a compra de pontos não permite: %s" % [values])
				return sheet
	return sheet


## Ficha humana com 16 no atributo mais importante da classe e 14 em Destreza e Constituição.
func create_hero_sheet(class_id: String, race_id := "human") -> CharacterSheet:
	var main: Dictionary[String, String] = {
		"mage": Attributes.INTELLIGENCE, "cleric": Attributes.WISDOM,
		"warrior": Attributes.STRENGTH, "rogue": Attributes.DEXTERITY,
	}
	var values := {Attributes.CONSTITUTION: 13, Attributes.DEXTERITY: 13}
	values[main[class_id]] = 15
	var sheet := create_sheet_as(class_id, race_id, values)
	choose_skills(sheet)
	return sheet


## Escolhe as primeiras perícias da classe que ainda couberem.
func choose_skills(sheet: CharacterSheet) -> void:
	for skill in sheet.get_skill_choices():
		sheet.choose_skill(skill)


## Abre a sala com os dispositivos já nas vagas e segue para a tela de personagens.
func open_creation(devices: Array[int]) -> CharacterCreation:
	for device in devices:
		PlayerRoster.claim(device)
	PlayerRoster.lock()
	SceneRouter.go_to_character_creation()
	await wait_frames(3)
	return current_screen() as CharacterCreation


## Abre a aventura com o grupo livre para andar, depois das narrações de abertura.
func open_adventure(devices: Array[int]) -> World:
	var world := await start_adventure(devices)
	if world != null:
		await finish_narrations(world)
	return world


## Abre a aventura diretamente, com um personagem pronto por dispositivo.
func start_adventure(devices: Array[int]) -> World:
	# Só o teste da confirmação compartilhada a liga: os outros conversam como um jogador só.
	DialogueBox.shares_pages = false
	for device in devices:
		PlayerRoster.claim(device)
	for slot in PlayerRoster.get_occupied_slots():
		var sheet := create_sheet("Teste")
		if slot.index < party_classes.size():
			sheet = create_hero_sheet(party_classes[slot.index])
			sheet.character_name = "Teste"
		sheet.id = str(slot.index)
		PlayerRoster.choose_sheet(slot, sheet)
	PlayerRoster.lock()
	SceneRouter.go_to_world()
	await wait_frames(3)
	return current_screen() as World


## Fecha a aventura, como quem sai do jogo, e continua a gravada por último. `devices` são os dos
## jogadores que vieram, pela vaga do herói de cada um.
func resume_adventure(devices: Dictionary[int, int]) -> World:
	if current_screen() != null:
		get_tree().unload_current_scene()
		await wait_frames(1)
	var adventure := SaveStore.load_latest()
	if adventure == null:
		check(false, "não há aventura gravada")
		return null
	NextAdventure.resume(adventure, NextAdventure.campaign_directory)
	PlayerRoster.seat(adventure.create_sheets())
	for player in devices:
		PlayerRoster.claim(devices[player])
		for _step in PlayerSlot.COLORS.size():
			if PlayerRoster.find_by_device(devices[player]).index != player:
				PlayerRoster.change_seat(devices[player], 1)
	PlayerRoster.lock()
	SceneRouter.go_to_world()
	await wait_frames(3)
	return current_screen() as World


## Espera a viagem em curso e passa as narrações e cenas que param o grupo, até ele ficar livre.
func finish_narrations(world: World) -> void:
	var ui: AdventureUi = world.get_node("AdventureUi")
	var windows: Array[AdventureWindow] = [
		ui.get_node("NarrationWindow"), ui.get_node("CinematicWindow"), ui.get_node("EndingWindow"),
	]
	var device := PlayerRoster.get_occupied_slots()[0].device_id
	for _frame in 1200:
		if windows.any(func(window: AdventureWindow) -> bool: return window.visible):
			await confirm(device)
		elif not ui.is_on_hold:
			break
		await wait_frames(1)
	await wait_physics(2)


## Abre a aventura com a campanha de teste, antes alterada por `change`.
func open_fixture(devices: Array[int], change := Callable()) -> World:
	CampaignFixture.load_changed(change)
	NextAdventure.campaign_directory = CampaignFixture.DIRECTORY
	return await open_adventure(devices)


## Confirma com o dispositivo. No teclado, `key` é a tecla usada.
func confirm(device: int, key := KEY_ENTER) -> void:
	if device == InputDevice.KEYBOARD:
		await press_key(key)
	else:
		await press(device, JOY_BUTTON_A)


## Confirma Nova campanha no menu e percorre a lista pelo identificador instalado.
func begin_campaign_from_menu(device: int, campaign_id := "missing_villager") -> void:
	await confirm(device)
	await wait_frames(3)
	var screen := current_screen() as CampaignsScreen
	if screen != null and await focus_campaign(screen, device, campaign_id):
		await confirm(device)
		await wait_frames(3)


func focus_campaign(screen: CampaignsScreen, device: int, campaign_id: String) -> bool:
	var rows := screen._campaigns
	var index := rows.find_custom(func(campaign: Dictionary) -> bool: return campaign.id == campaign_id)
	check(index >= 0, "campanha instalada: %s" % campaign_id)
	if index < 0:
		return false
	var steps := index - screen._cursor
	if steps != 0:
		if device == InputDevice.KEYBOARD:
			await press_key(KEY_DOWN if steps > 0 else KEY_UP, absi(steps))
		else:
			await press(device, JOY_BUTTON_DPAD_DOWN if steps > 0 else JOY_BUTTON_DPAD_UP, absi(steps))
	return true


func get_characters(world: World) -> Array[PlayerCharacter]:
	var party: Party = world.get_node("Party")
	return party.get_characters()
