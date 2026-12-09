extends TestSuite
## Testes dentro da aventura: do objeto, da conversa e do mestre até a janela, e de volta.

const _GUARD := 30
const _ROLL := 85

const _CHEST := {
	"kind": "chest", "spot": "plaza_corner", "id": "box", "name": "Baú", "pages": ["Uma chave."],
	"locked": {"text": "Trancado.", "check": "tracks"},
}

var _dice := LoadedDice.new()


func _exit_tree() -> void:
	CampaignFixture.clear()


func test_player_picks_a_lock_in_the_map() -> void:
	var world := await _open([0, 1])
	var window := _get_window(world)
	await _use(world, 1, "box")
	check(window.visible, "a janela abre")
	check(get_characters(world)[0].is_frozen, "o grupo para")
	await wait_frames(_GUARD)
	await press(0, JOY_BUTTON_A)
	check(_get_story(world)._session.leader == 0, "quem quiser assume")
	await wait_frames(_GUARD)
	_dice.load_values([17])
	await press(0, JOY_BUTTON_A)
	await wait_frames(_ROLL + _GUARD)
	check(_get_story(world).get_object_state("box") == "closed", "espera a janela fechar")
	await press(0, JOY_BUTTON_A)
	check(not window.visible, "fechou")
	check(_get_story(world).get_object_state("box") == "open", "e o baú abriu")
	var reading: ReadingWindow = world.get_node("AdventureUi/ReadingWindow")
	check(reading.visible and reading._slot.index == 0, "quem abriu já vê o conteúdo")
	await press(0, JOY_BUTTON_A)
	await wait_physics(2)
	check(not get_characters(world)[0].is_frozen, "o grupo volta a andar")


func test_conversation_pauses_for_the_check() -> void:
	var world := await _open([0, 1])
	var box: DialogueBox = world.get_node("AdventureUi/DialogueBox")
	GameEvents.publish(
		GameEvent.DIALOGUE_REQUESTED, {"dialogue": "ana", "npc": "ana", "player": 1}
	)
	await wait_frames(2)
	await press(1, JOY_BUTTON_DPAD_DOWN, 2)
	await press(1, JOY_BUTTON_A)
	var window := _get_window(world)
	check(window.visible and not box.visible, "o teste toma o lugar da conversa")
	await wait_frames(_GUARD)
	check(window._slot.index == 1, "quem conversa rola")
	_dice.load_values([2])
	await press(1, JOY_BUTTON_A)
	await wait_frames(_ROLL + _GUARD)
	# Uma consequência que para o grupo espera a conversa terminar.
	await press(1, JOY_BUTTON_A)
	check(not window.visible and box.visible, "e devolve")
	check(box.get_node("%TextLabel").text == "De jeito nenhum.", "na fala da falha")
	var narration: NarrationWindow = world.get_node("AdventureUi/NarrationWindow")
	check(not narration.visible, "a narração espera")
	await press(1, JOY_BUTTON_A)
	check(not box.visible and narration.visible, "a conversa acaba, e ela entra")


func test_conversation_knows_the_success() -> void:
	var world := await _open([0])
	GameEvents.publish(
		GameEvent.DIALOGUE_REQUESTED, {"dialogue": "ana", "npc": "ana", "player": 0}
	)
	await wait_frames(2)
	await press(0, JOY_BUTTON_DPAD_DOWN, 2)
	await press(0, JOY_BUTTON_A)
	await wait_frames(_GUARD)
	_dice.load_values([18])
	await press(0, JOY_BUTTON_A)
	await wait_frames(_ROLL + _GUARD)
	await press(0, JOY_BUTTON_A)
	var box: DialogueBox = world.get_node("AdventureUi/DialogueBox")
	check(box.visible and box.get_node("%TextLabel").text == "Está bem.", "na fala do sucesso")
	check(_get_story(world).has_flag("saw"), "com as consequências já aplicadas")


func test_pause_and_trip_respect_the_check() -> void:
	var world := await _open([InputDevice.KEYBOARD])
	_get_story(world).request_check("tracks")
	await wait_frames(_GUARD)
	var window := _get_window(world)
	await press_key(KEY_ESCAPE)
	var pause: PauseMenu = world.get_node("PauseMenu")
	check(pause.visible and window.visible, "dá para pausar")
	await press_key(KEY_ESCAPE)
	check(not pause.visible and window.visible, "e voltar ao teste")
	_dice.load_values([20])
	await press_key(KEY_ENTER)
	_get_story(world).apply([{"travel": {"map": "village", "entry": "start"}}])
	await wait_frames(_ROLL + _GUARD)
	check(window.visible, "a viagem espera o resultado")
	await press_key(KEY_ENTER)
	check(not window.visible and world._is_travelling, "e parte depois dele")
	await wait_frames(150)
	check(not world._is_travelling and _get_story(world).has_flag("saw"), "com o efeito aplicado")


func test_requests_at_the_same_time_wait_in_line() -> void:
	var world := await _open([0, 1])
	var story := _get_story(world)
	await _use_together(world, ["box", "mud"])
	check(_get_window(world).visible, "o primeiro abre")
	check(story._session.difficulty == 10, "um de cada vez")
	await wait_frames(_GUARD)
	await press(0, JOY_BUTTON_A)
	await wait_frames(_GUARD)
	_dice.load_values([1])
	await press(0, JOY_BUTTON_A)
	await wait_frames(_ROLL + _GUARD)
	await press(0, JOY_BUTTON_A)
	for _page in 3:
		await wait_frames(_GUARD)
		if not _get_window(world).visible:
			await press(0, JOY_BUTTON_A)
			await press(1, JOY_BUTTON_A)
	check(_get_window(world).visible, "o segundo vem depois")
	check(story._session.difficulty == 5, "é o outro teste")


func test_journal_lists_the_checks() -> void:
	var world := await _open([0, 1])
	var story := _get_story(world)
	var journal: JournalWindow = world.get_node("AdventureUi/JournalWindow")
	await press(0, JOY_BUTTON_Y)
	await press(0, JOY_BUTTON_DPAD_RIGHT, 6)
	check(journal._tab == JournalWindow.Tab.GUIDE, "depois da última aba, nada")
	await press(0, JOY_BUTTON_DPAD_LEFT, 2)
	check(journal._tab == JournalWindow.Tab.CHECKS, "terceira aba")
	check(journal.get_node("%EmptyLabel").text == "Ninguém rolou os dados ainda.", "vazia")
	await press(0, JOY_BUTTON_A)
	for value: int in [4, 16]:
		_resolve(story, "secret", value)
	_resolve(story, "tracks", 9)
	await finish_narrations(world)
	await press(0, JOY_BUTTON_Y)
	await press(0, JOY_BUTTON_DPAD_RIGHT, 2)
	var texts := journal.get_node("%Notes").get_children().map(
		func(label: Label) -> String: return label.text
	)
	check(texts == [
		"Rastros: falha\nInteligência (Investigação) · Dificuldade 10, fácil\nTeste: 9 − 1 = 8",
		"Segredo: sucesso\nSabedoria · Dificuldade secreta\nTeste: 16 − 1 = 15",
		"Segredo: falha\nSabedoria · Dificuldade secreta\nTeste: 4 − 1 = 3",
	], "do mais novo para o mais antigo: %s" % [texts])


func test_long_history_is_split_in_pages() -> void:
	var world := await _open([0])
	var story := _get_story(world)
	for _time in 12:
		_resolve(story, "secret", 3)
	await press(0, JOY_BUTTON_Y)
	await press(0, JOY_BUTTON_DPAD_RIGHT, 2)
	var journal: JournalWindow = world.get_node("AdventureUi/JournalWindow")
	var box: Control = journal.get_node("%Notes")
	check(journal._pages[JournalWindow.Tab.CHECKS].size() > 1, "várias páginas")
	for _page: int in journal._pages[JournalWindow.Tab.CHECKS].size():
		await wait_frames(1)
		var height := box.get_combined_minimum_size().y
		check(height <= box.custom_minimum_size.y, "cabe: %s" % height)
		await press(0, JOY_BUTTON_DPAD_DOWN)


func _open(devices: Array[int]) -> World:
	var world := await open_fixture(devices, _change)
	_get_story(world).dice.source = _dice
	return world


func _change(files: Dictionary) -> void:
	files["maps/village.json"].entities = [
		{"kind": "npc", "spot": "plaza_center", "npc": "ana"}, _CHEST,
		{
			"kind": "clue", "spot": "forest_gate", "id": "mud", "name": "Lama",
			"pages": ["Marcas."], "check": "easy",
		},
	]
	files["encounters/wolves.json"] = null
	files["narrations/all.json"] = [{
		"id": "lost", "text": "O tempo passa.", "wait": true, "repeat": true,
		"when": {"event": "check_resolved", "check": "ask", "passed": false},
	}]
	var tracks := {
		"id": "tracks", "name": "Rastros", "text": "Há marcas.", "skill": "investigation",
		"difficulty": 10, "success_text": "Sim.", "failure_text": "Não.",
		"on_success": [{"set_flag": "saw"}],
	}
	files["checks/all.json"] = [
		tracks,
		tracks.merged({"id": "easy", "name": "Lama", "difficulty": 5}, true),
		tracks.merged({"id": "ask", "name": "Insistência", "who": "actor"}, true),
		{
			"id": "secret", "name": "Segredo", "text": "Algo.", "attribute": "wisdom",
			"difficulty": 12, "success_text": "Sim.", "failure_text": "Não.", "retry": "always",
			"show_difficulty": false, "when": {"event": "quest_failed"},
		},
	]
	var dialogue: Dictionary = files["dialogues/ana.json"]
	dialogue.nodes[0].options.append({
		"text": "Insistir.", "check": {"id": "ask", "success": "yes", "failure": "no"}
	})
	dialogue.nodes.append_array([
		{"id": "yes", "text": "Está bem."}, {"id": "no", "text": "De jeito nenhum."}
	])


## Resolve um teste sem passar pela tela.
func _resolve(story: Story, check_id: String, value: int) -> void:
	story._requested_checks[check_id] = true
	var session := story.open_check({"check": check_id, "object": "", "player": 0})
	session.lead(0)
	_dice.load_values([value])
	session.roll(0)
	story.close_check()


func _get_story(world: World) -> Story:
	return world.get_node("Story")


func _get_window(world: World) -> CheckWindow:
	return world.get_node("AdventureUi/CheckWindow")


func _use(world: World, index: int, object_id: String) -> void:
	await _approach(world, index, object_id)
	await press(PlayerRoster.get_slots()[index].device_id, JOY_BUTTON_A)


## Cada jogador usa um objeto, no mesmo instante.
func _use_together(world: World, object_ids: Array[String]) -> void:
	for index in object_ids.size():
		await _approach(world, index, object_ids[index])
	for is_pressed: bool in [true, false]:
		for index in object_ids.size():
			var event := InputEventJoypadButton.new()
			event.device = index
			event.button_index = JOY_BUTTON_A
			event.pressed = is_pressed
			Input.parse_input_event(event)
		await wait_frames(1)


func _approach(world: World, index: int, object_id: String) -> void:
	for object: MapObject in world.get_node("Objects").get_children():
		if object.get_id() == object_id:
			var center: Vector2 = object.get_node("Interactable").global_position
			get_characters(world)[index].global_position = center + Vector2.DOWN * 32.0
	await wait_physics(4)
