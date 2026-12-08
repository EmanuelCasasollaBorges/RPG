extends TestSuite
## Cenários, viagens entre mapas, reunião do grupo nas saídas e câmera.

const _DEMO_DIRECTORY := "res://campaigns/missing_villager"
const _MAPS_DIRECTORY := "res://src/world/maps"
const _NPC := {"kind": "npc", "spot": "plaza_center", "npc": "ana"}
const _DOOR := {
	"kind": "door", "look": "house", "spot": "tavern_door", "id": "inn_door", "name": "Taverna",
	"to": {"map": "inn", "entry": "door"}, "effects": [{"set_flag": "has_key"}],
}
const _BOX := {
	"kind": "chest", "spot": "plaza_corner", "id": "box", "name": "Baú", "pages": ["Uma chave."]
}
const _INN := {
	"id": "inn", "name": "Estalagem", "scene": "tavern",
	"entities": [{
		"kind": "exit", "spot": "exit", "id": "inn_exit", "name": "Saída",
		"to": {"map": "village", "entry": "tavern"},
	}],
}
## Passo da busca por caminhos e folga em volta dos obstáculos, em pixels.
const _STEP := 16
const _BODY_RADIUS := 9.0

var _events: Array[GameEvent] = []


func _ready() -> void:
	GameEvents.published.connect(func(event: GameEvent) -> void: _events.append(event))


func _exit_tree() -> void:
	NextAdventure.campaign_directory = _DEMO_DIRECTORY
	CampaignFixture.clear()


## Todo ponto e toda entrada precisam estar no mapa, em chão livre e ao alcance a pé.
func test_every_marker_can_be_reached() -> void:
	for file_name in DirAccess.get_files_at(_MAPS_DIRECTORY):
		if not file_name.ends_with(".tscn"):
			continue
		var map: GameMap = load(_MAPS_DIRECTORY.path_join(file_name)).instantiate()
		add_child(map)
		await wait_physics(2)
		var entries := map.get_node("Entries").get_children()
		var markers := map.get_node("Spots").get_children()
		for entry in entries:
			check(entry.get_child_count() == PlayerRoster.get_slots().size(), "um ponto por jogador")
			markers.append_array(entry.get_children())
		var reached := _walk_from(map, entries[0].get_child(0).global_position)
		for marker: Marker2D in markers:
			var description := "%s: %s/%s" % [file_name, marker.get_parent().name, marker.name]
			check(map.get_bounds().has_point(marker.global_position), "%s no mapa" % description)
			check(_is_free(map, marker.global_position, 1.0), "%s livre" % description)
			check(_is_near_reached(reached, marker.global_position), "%s ao alcance" % description)
		map.free()


## Ninguém pode chegar já pisando em uma saída, nem sair andando do mapa.
func test_maps_are_closed_and_entries_are_away_from_exits() -> void:
	var loader := CampaignLoader.new()
	var campaign := loader.load_from(_DEMO_DIRECTORY)
	for map_id: String in campaign.maps:
		var definition: Dictionary = campaign.maps[map_id]
		var map: GameMap = load(Campaign.get_scene_path(definition.scene)).instantiate()
		add_child(map)
		await wait_physics(2)
		var bounds := map.get_bounds()
		var reached := _walk_from(map, map.get_node("Entries").get_child(0).get_child(0).position)
		check(
			reached.keys().all(func(cell: Vector2i) -> bool: return bounds.has_point(cell * _STEP)),
			"%s é fechado" % map_id
		)
		for entity: Dictionary in definition.entities:
			if entity.kind != "exit":
				continue
			for entry in map.get_node("Entries").get_children():
				for position in map.get_entry_positions(entry.name):
					var distance := position.distance_to(map.get_spot_position(entity.spot))
					check(distance > 60.0, "%s: %s longe de %s" % [map_id, entry.name, entity.id])
		map.free()


func test_demo_maps_are_connected_both_ways() -> void:
	var campaign := CampaignLoader.new().load_from(_DEMO_DIRECTORY)
	var links := {}
	for map_id: String in campaign.maps:
		links[map_id] = campaign.maps[map_id].entities.filter(
			func(entity: Dictionary) -> bool: return entity.get("to") != null
		).map(func(entity: Dictionary) -> String: return entity.to.map)
	for map_id: String in ["tavern", "house", "smithy", "shop", "forest", "cave"]:
		check(campaign.maps.has(map_id), "%s existe" % map_id)
		for target: String in links[map_id]:
			check(map_id in links[target], "%s volta para %s" % [target, map_id])


func test_single_player_goes_in_and_out() -> void:
	var world := await _open([0])
	await _enter_inn(world)
	check(_get_map_scene(world) == "tavern", "dentro: %s" % _get_map_scene(world))
	check(_count(GameEvent.MAP_ENTERED) == 1, "uma chegada")
	check(_find(GameEvent.MAP_ENTERED) == {"map": "inn", "entry": "door"}, "lugar certo")
	check(_is_at_entry(world, "door"), "na entrada pedida")
	check(not _get_party(world).is_frozen, "livre para andar")
	var title: Control = world.get_node("AdventureUi/PlaceTitle")
	check(title.get_node("Label").text == "Estalagem", "nome do lugar")
	check(absf(title.get_global_rect().get_center().x - 640.0) < 1.0, "centralizado")
	title.announce("W".repeat(CampaignSchema.MAX_NAME_LENGTH))
	await wait_frames(2)
	var rect := title.get_global_rect()
	check(rect.position.x >= 420.0 and rect.end.x < 892.0, "um nome longo cabe no meio: %s" % rect)

	# Pisar na saída basta, sem apertar nada.
	tilt(0, Vector2.DOWN)
	await wait_physics(60)
	tilt(0, Vector2.ZERO)
	await _wait_trip(world)
	check(_get_map_scene(world) == "village", "fora: %s" % _get_map_scene(world))
	check(_is_at_entry(world, "tavern"), "em frente à porta por onde entrou")


func test_group_gathers_before_leaving() -> void:
	for count: int in [2, 3, 4]:
		var devices: Array[int] = [InputDevice.KEYBOARD, 1, 2, 3]
		var world := await _open(devices.slice(0, count))
		var door: Vector2 = world.get_node("Map").get_spot_position("tavern_door")
		var notice: Control = world.get_node("AdventureUi/WaitingNotice")
		await _approach(world, 0, door)
		await press_key(KEY_ENTER)
		await wait_physics(4)
		check(_get_map_scene(world) == "village", "%d: espera o grupo" % count)
		check(notice.visible, "%d: aviso" % count)
		var text: String = notice.get_node("Label").text
		for index in range(1, count):
			check(text.contains("J%d" % (index + 1)), "%d: falta J%d" % [count, index + 1])
		check(not text.contains("J1"), "%d: quem chamou já está lá" % count)
		for index in range(1, count):
			check(not _is_travelling(world), "%d: faltava J%d" % [count, index + 1])
			await _approach(world, index, door)
		await _wait_trip(world)
		check(_get_map_scene(world) == "tavern", "%d: todos entram" % count)
		check(_is_at_entry(world, "door"), "%d: cada um no seu lugar" % count)
		check(not notice.visible, "%d: aviso some" % count)
		await _close_adventure()


func test_leaving_the_door_cancels_the_call() -> void:
	var world := await _open([0, 1])
	var door: Vector2 = world.get_node("Map").get_spot_position("tavern_door")
	var notice: Control = world.get_node("AdventureUi/WaitingNotice")
	await _approach(world, 0, door)
	await press(0, JOY_BUTTON_A)
	await wait_physics(3)
	check(notice.visible, "chamou")
	get_characters(world)[0].global_position = door + Vector2(0.0, 200.0)
	await wait_physics(3)
	check(not notice.visible, "desistiu")
	await _approach(world, 1, door)
	await wait_physics(10)
	check(not _is_travelling(world), "chegar depois não leva ninguém")


func test_missing_controller_does_not_hold_the_group() -> void:
	var world := await _open([0, 1])
	var door: Vector2 = world.get_node("Map").get_spot_position("tavern_door")
	await _approach(world, 0, door)
	await press(0, JOY_BUTTON_A)
	await wait_physics(3)
	check(not _is_travelling(world), "espera J2")
	Input.joy_connection_changed.emit(1, false)
	await wait_frames(2)
	if world.get_node("PauseMenu").visible:
		await press(0, JOY_BUTTON_B)
	await _wait_trip(world)
	check(_get_map_scene(world) == "tavern", "segue sem esperar por quem não pode andar")
	check(_is_at_entry(world, "door"), "e leva o personagem junto")


## Dois jogadores usam duas saídas no mesmo quadro, e a história também pede uma viagem.
func test_only_the_first_trip_happens() -> void:
	var world := await _open([0, 1])
	var map: GameMap = world.get_node("Map")
	var door := map.get_spot_position("tavern_door")
	for index in 2:
		await _approach(world, index, door)
	for device in 2:
		var event := InputEventJoypadButton.new()
		event.device = device
		event.button_index = JOY_BUTTON_A
		event.pressed = true
		Input.parse_input_event(event)
	await wait_physics(3)
	check(_is_travelling(world), "viagem começou")
	for entry: String in ["start", "house", "start"]:
		GameEvents.publish(GameEvent.TRAVEL_REQUESTED, {"map": "village", "entry": entry})
	GameEvents.publish(GameEvent.EXIT_REQUESTED, {"object": "inn_door", "player": 1})
	await _wait_trip(world)
	await wait_physics(60)
	check(_count(GameEvent.MAP_ENTERED) == 1, "chegadas: %d" % _count(GameEvent.MAP_ENTERED))
	check(_get_map_scene(world) == "tavern", "vale o primeiro pedido")
	check(world.find_children("Map*", "GameMap", false, false).size() == 1, "um só mapa")


func test_story_can_move_the_group() -> void:
	var world := await _open([0, 1, 2, 3])
	var story: Story = world.get_node("Story")
	story.apply([{"travel": {"map": "inn", "entry": "door"}}])
	await _wait_trip(world)
	check(_get_map_scene(world) == "tavern" and _is_at_entry(world, "door"), "sem reunir ninguém")

	# Com uma janela aberta, a viagem espera a leitura.
	GameEvents.publish(GameEvent.READING_REQUESTED, {
		"title": "Aviso", "pages": ["Um.", "Dois."], "kind": "sign", "player": 2
	})
	story.apply([{"travel": {"map": "village", "entry": "start"}}])
	await wait_physics(40)
	check(_get_map_scene(world) == "tavern", "espera a janela fechar")
	await press(2, JOY_BUTTON_A, 2)
	await _wait_trip(world)
	check(_get_map_scene(world) == "village" and _is_at_entry(world, "start"), "depois viaja")


func test_state_survives_the_trip() -> void:
	var world := await _open([0, 1])
	var story: Story = world.get_node("Story")
	var party := _get_party(world)
	var characters := get_characters(world)
	story.use_object("box", 0, null)
	await press(0, JOY_BUTTON_A)
	story.apply([{"start_quest": "rescue"}, {"journal": "Anotado."}])
	await _enter_inn(world)
	check(story.get_object_state("box") == "open", "o objeto de outro mapa é lembrado")
	check(story.get_quest_state("rescue") == "active", "missão")
	check("Anotado." in story.get_journal(), "diário")
	check(get_characters(world) == characters and _get_party(world) == party, "mesmos personagens")
	story.apply([{"travel": {"map": "village", "entry": "start"}}])
	await _wait_trip(world)
	var box: MapObject = world.get_node("Objects").get_children().filter(
		func(object: MapObject) -> bool: return object.get_id() == "box"
	)[0]
	var look: ObjectLook = box.find_children("*", "ObjectLook", false, false)[0]
	check(look.get_node("Sprite").animation == "open", "e continua aberto na volta")


func test_locked_passages_refuse_the_group() -> void:
	var world := await _open([0], func(files: Dictionary) -> void:
		files["maps/inn.json"].entities[0].locked = {"text": "A porta emperrou."}
	)
	await _enter_inn(world)
	var exit: Vector2 = world.get_node("Map").get_spot_position("exit")
	get_characters(world)[0].global_position = exit
	await wait_physics(4)
	var window: ReadingWindow = world.get_node("AdventureUi/ReadingWindow")
	check(window.visible, "explica")
	check(window.get_node("%TextLabel").text == "A porta emperrou.", "com o texto da campanha")
	await press(0, JOY_BUTTON_A)
	await wait_physics(60)
	check(_get_map_scene(world) == "tavern" and not window.visible, "sem insistir")


func test_nothing_opens_or_pauses_the_trip() -> void:
	var world := await _open([0])
	var story: Story = world.get_node("Story")
	story.apply([{"travel": {"map": "inn", "entry": "door"}}])
	GameEvents.publish(GameEvent.READING_REQUESTED, {
		"title": "Aviso", "pages": ["Texto."], "kind": "sign", "player": 0
	})
	GameEvents.publish(GameEvent.DIALOGUE_REQUESTED, {
		"dialogue": "ana", "npc": "ana", "player": 0
	})
	var ui: AdventureUi = world.get_node("AdventureUi")
	await wait_physics(10)
	check(not ui.has_window() and _get_party(world).is_frozen, "nada abre no meio")
	tilt(0, Vector2.UP)
	await _wait_trip(world)
	tilt(0, Vector2.ZERO)
	check(ui.has_window(), "a leitura esperou a chegada")
	check(not ui.get_node("DialogueBox").visible, "a conversa, não")
	check(_is_at_entry(world, "door"), "ninguém anda durante a viagem")


func test_camera_fits_every_map() -> void:
	NextAdventure.campaign_directory = _DEMO_DIRECTORY
	var world := await open_adventure([0, 1, 2, 3])
	var story: Story = world.get_node("Story")
	var camera: PartyCamera = world.get_node("PartyCamera")
	for map_id: String in story.campaign.maps:
		var scene: String = story.campaign.maps[map_id].scene
		var map: GameMap = load(Campaign.get_scene_path(scene)).instantiate()
		var entry: String = map.get_node("Entries").get_child(0).name
		map.free()
		story.apply([{"travel": {"map": map_id, "entry": entry}}])
		await _wait_trip(world)
		var bounds: Rect2 = world.get_node("Map").get_bounds()
		for corner: Vector2 in [bounds.position, bounds.end, bounds.get_center()]:
			for index in 4:
				get_characters(world)[index].global_position = corner
			await wait_physics(90)
			var view := _get_view(camera)
			for axis: int in [0, 1]:
				if bounds.size[axis] <= view.size[axis]:
					var offset := absf(view.get_center()[axis] - bounds.get_center()[axis])
					check(offset < 2.0, "%s: centrado no eixo %d" % [map_id, axis])
				else:
					check(
						view.position[axis] >= bounds.position[axis] - 1.0
						and view.end[axis] <= bounds.end[axis] + 1.0,
						"%s: sem sair do mapa no eixo %d" % [map_id, axis]
					)
			check(view.grow(1.0).has_point(corner), "%s: grupo na tela" % map_id)


func test_characters_carry_light_only_in_the_dark() -> void:
	NextAdventure.campaign_directory = _DEMO_DIRECTORY
	var world := await open_adventure([0, 1])
	var story: Story = world.get_node("Story")
	var places: Array[Array] = [
		["village", "start"], ["cave", "mouth"], ["tavern", "door"], ["cave", "mouth"]
	]
	for place in places:
		story.apply([{"travel": {"map": place[0], "entry": place[1]}}])
		await _wait_trip(world)
		for character in get_characters(world):
			var torch := character.get_node_or_null("Torch")
			var is_lit: bool = torch != null and torch.visible and torch.energy > 0.0
			check(is_lit == (place[0] == "cave"), "%s: luz %s" % [place[0], is_lit])


func test_exit_mistakes_are_reported() -> void:
	var cases: Array[Array] = [
		[{"to": {"map": "moon", "entry": "door"}}, "não existe 'moon' em maps"],
		[{"to": {"map": "village", "entry": "roof"}}, "não tem a entrada 'roof'"],
		[{"to": null}, "to"],
	]
	for case in cases:
		CampaignFixture.load_changed(_add_inn)
		var files := CampaignFixture.create_files()
		_add_inn(files)
		files["maps/inn.json"].entities[0].merge(case[0], true)
		CampaignFixture.save(files)
		var loader := CampaignLoader.new()
		check(loader.load_from(CampaignFixture.DIRECTORY) == null, "recusada: %s" % [case[0]])
		check("\n".join(loader.problems).contains(case[1]), "%s: %s" % [case[0], loader.problems])


## Acrescenta uma estalagem à campanha de teste, com porta na vila e saída por dentro.
func _add_inn(files: Dictionary) -> void:
	files["maps/village.json"].entities = [_NPC, _BOX, _DOOR].map(
		func(entity: Dictionary) -> Dictionary: return entity.duplicate(true)
	)
	files["maps/inn.json"] = _INN.duplicate(true)
	files["encounters/wolves.json"] = null
	files["narrations/all.json"] = null


func _open(devices: Array[int], change := Callable()) -> World:
	var world := await open_fixture(devices, func(files: Dictionary) -> void:
		_add_inn(files)
		if change.is_valid():
			change.call(files)
	)
	_events.clear()
	return world


## Fecha a aventura no meio de um teste, para abrir outra.
func _close_adventure() -> void:
	SceneRouter.go_to_main_menu()
	await wait_frames(3)
	PlayerRoster.reset()


func _enter_inn(world: World) -> void:
	var door: Vector2 = world.get_node("Map").get_spot_position("tavern_door")
	for index in get_characters(world).size():
		await _approach(world, index, door)
	await press(0, JOY_BUTTON_A)
	await _wait_trip(world)


## Põe o jogador em frente à porta, lado a lado com os outros.
func _approach(world: World, index: int, door: Vector2) -> void:
	get_characters(world)[index].global_position = door + Vector2(index * 20.0 - 30.0, 18.0)
	await wait_physics(4)


## A tela clareando na abertura da aventura não conta: ninguém precisa esperar por ela.
func _is_travelling(world: World) -> bool:
	return world.get_node("AdventureUi").is_on_hold


func _wait_trip(world: World) -> void:
	for _tick in 12:
		await get_tree().physics_frame
	for _tick in 200:
		if not _is_travelling(world):
			break
		await get_tree().physics_frame
	await wait_physics(3)


func _get_party(world: World) -> Party:
	return world.get_node("Party")


func _get_map_scene(world: World) -> String:
	return world.get_node("Map").scene_file_path.get_file().get_basename()


func _is_at_entry(world: World, entry: String) -> bool:
	var positions: Array[Vector2] = world.get_node("Map").get_entry_positions(entry)
	return get_characters(world).all(func(character: PlayerCharacter) -> bool:
		return character.global_position.distance_to(positions[character.slot.index]) < 6.0
	)


func _get_view(camera: PartyCamera) -> Rect2:
	var size := camera.get_viewport_rect().size / camera.zoom
	return Rect2(camera.global_position - size / 2.0, size)


func _count(type: String) -> int:
	return _events.filter(func(event: GameEvent) -> bool: return event.type == type).size()


func _find(type: String) -> Dictionary:
	for event in _events:
		if event.type == type:
			return event.data
	return {}


func _is_free(map: GameMap, position: Vector2, radius: float) -> bool:
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = CircleShape2D.new()
	query.shape.radius = radius
	query.transform.origin = position
	query.collision_mask = 1
	return map.get_world_2d().direct_space_state.intersect_shape(query, 1).is_empty()


## Todas as casas de uma grade de `_STEP` pixels aonde um personagem chega andando.
func _walk_from(map: GameMap, start: Vector2) -> Dictionary[Vector2i, bool]:
	var limits := map.get_bounds().grow(_STEP * 4.0)
	var first := Vector2i((start / _STEP).round())
	var reached: Dictionary[Vector2i, bool] = {first: true}
	var pending: Array[Vector2i] = [first]
	while not pending.is_empty():
		var cell: Vector2i = pending.pop_back()
		for side: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var next := cell + side
			var position := Vector2(next * _STEP)
			if reached.has(next) or not limits.has_point(position):
				continue
			if _is_free(map, position, _BODY_RADIUS):
				reached[next] = true
				pending.append(next)
	return reached


## Um objeto pode ficar encostado em uma parede: basta chegar perto o bastante para usá-lo.
func _is_near_reached(reached: Dictionary[Vector2i, bool], position: Vector2) -> bool:
	return reached.keys().any(func(cell: Vector2i) -> bool:
		return position.distance_to(cell * _STEP) < 36.0
	)
