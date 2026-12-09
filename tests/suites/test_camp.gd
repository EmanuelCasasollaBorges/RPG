extends TestSuite
## Acampamento e hospedagem na aventura, só com os botões: cenário, janelas, salvamento e o que vem
## depois deles.

const _MEALS := 8

var _world: World
var _story: Story
var _ui: AdventureUi


func _exit_tree() -> void:
	CampaignFixture.clear()


func test_group_gathers_by_the_fire() -> void:
	await _open([0, 1])
	await _camp()
	var site: CampSite = _world.get_node("CampKeeper").get_child(0)
	check(not _world.get_node("Map").visible and not _world.get_node("Party").visible, "o mapa some")
	check(site.get_node("Tents").get_child_count() == 2, "uma barraca para cada um")
	var seats := site.get_node("Seats").get_children().map(
		func(seat: Node) -> int: return seat.get_child_count()
	)
	check(seats == [1, 1, 0, 0], "e dois sentados: %s" % [seats])
	check(_story.setting == CampaignSchema.CAMP_SETTING, "com a música do acampamento")
	var camera: PartyCamera = _world.get_node("PartyCamera")
	var area := camera.get_canvas_transform() * site.get_area()
	check(CampWindow.FREE_AREA.grow(2.0).encloses(area), "ao lado da janela: %s" % area)

	await _choose("leave")
	await _wait_arrival()
	check(_ui._window == null and not _world.get_node("CampKeeper").is_open(), "levanta acampamento")
	check(_world.get_node("Map").visible and not _world.get_node("Party").is_frozen, "e segue viagem")
	check(_story.setting == "road", "com a música do mapa")


func test_four_tents_fit_the_screen() -> void:
	await _open([0, 1, 2, 3])
	await _camp()
	var site: CampSite = _world.get_node("CampKeeper").get_child(0)
	var area := (_world.get_node("PartyCamera") as PartyCamera).get_canvas_transform() * site.get_area()
	check(CampWindow.FREE_AREA.grow(2.0).encloses(area), "as quatro à vista: %s" % area)


## Cada um com o próprio aparelho, no mesmo quadro, e um deles no teclado.
func test_short_rest_by_buttons() -> void:
	await _open([InputDevice.KEYBOARD, 0], ["warrior", "mage"])
	var warrior := _story.get_hero(0)
	var mage := _story.get_hero(1)
	hurt(warrior.vitality, 2)
	mage.magic.spend_slot(1)
	await _camp()
	await _choose(Hero.SHORT_REST)
	var window: RestWindow = _ui.get_node("RestWindow")
	check(window.visible and not _ui.get_node("CampWindow").visible, "o descanso toma a tela")
	check(_ui.find_save_problem().begins_with("Terminem o descanso"), "sem salvar no meio")
	await _wait_guard()
	await confirm(InputDevice.KEYBOARD)
	check(_story.resting.session.step == RestSession.Step.CONFIRM, "um não basta")
	await confirm(0)
	check(_story.resting.session.step == RestSession.Step.RECOVER, "com os dois, começa")
	await confirm(InputDevice.KEYBOARD)
	check(warrior.get_hit_dice_left() == 1, "o botão de aceitar não rola sem querer")
	await _wait_guard()
	check(window._panels[1]._rows[window._panels[1]._cursor].kind == "slot", "sem feridas, vai ao que importa")

	await confirm(InputDevice.KEYBOARD)
	check(warrior.vitality.hit_points > 2 and warrior.get_hit_dice_left() == 0, "o dado do guerreiro")
	check(mage.get_hit_dice_left() == 1, "não é o da maga")
	await wait_frames(60)
	await press_key(KEY_DOWN)
	await confirm(InputDevice.KEYBOARD)
	check(_story.resting.session.is_finished(0), "um está pronto")
	check(_story.resting.session.step == RestSession.Step.RECOVER, "e espera a outra")
	await confirm(0)
	check(_story.resting.session.count_picks(1, 1) == 0, "confirmar também tira o espaço")
	await confirm(0)
	await press(0, JOY_BUTTON_DPAD_DOWN)
	await confirm(0)
	check(_story.resting.session.step == RestSession.Step.DONE, "acabou")
	check(mage.magic.get_spent_slots(1) == 0, "com o espaço de volta")
	await _wait_guard()
	await confirm(InputDevice.KEYBOARD)
	check(_ui._window == _ui.get_node("CampWindow"), "de volta ao fogo")
	check(_story.resting.session == null and _story.resting.get_short_rests_left() == 1, "e gasto")


func test_anyone_may_give_up() -> void:
	await _open([0, 1])
	hurt(_story.get_hero(0).vitality, 1)
	await _camp()
	var before := _story.clock.now
	await _choose(Hero.LONG_REST)
	await _wait_guard()
	await confirm(0)
	await press(1, JOY_BUTTON_B)
	check(_ui._window == _ui.get_node("CampWindow"), "o segundo desiste pelos dois")
	check(_story.clock.now == before and _story.goods.count_food() == _MEALS, "sem gastar nada")
	check(_story.get_hero(0).vitality.hit_points == 1 and _story.resting.session == null, "nem curar")


## Todos aceitam no mesmo quadro: o descanso acontece uma vez só.
func test_long_rest_with_everyone_at_once() -> void:
	await _open([0, 1, 2, 3])
	for player in 4:
		hurt(_story.get_hero(player).vitality, 1)
	await _camp()
	await _choose(Hero.LONG_REST)
	await _wait_guard()
	for is_pressed: bool in [true, false, true, false]:
		for device in 4:
			var event := InputEventJoypadButton.new()
			event.device = device
			event.button_index = JOY_BUTTON_A
			event.pressed = is_pressed
			Input.parse_input_event(event)
		await wait_frames(1)
	check(_story.goods.count_food() == _MEALS - 4, "uma refeição para cada um")
	await _sleep()
	check(_story.resting.session.step == RestSession.Step.DONE, "a noite passa")
	for player in 4:
		var vitality := _story.get_hero(player).vitality
		check(vitality.hit_points == vitality.max_hit_points, "inteiros")
	await _wait_guard()
	await confirm(2)
	check(_ui._window == _ui.get_node("CampWindow"), "qualquer um segue")
	await _choose(Hero.LONG_REST)
	check(_ui._window == _ui.get_node("CampWindow"), "sem outra noite no mesmo dia")
	var text: String = _ui.get_node("CampWindow").get_node("%TextLabel").text
	check(text == _story.resting.find_problem(Hero.LONG_REST), "e a janela diz por quê: %s" % text)


## Quem perde o controle no meio da hora não prende quem ficou.
func test_lost_controller_does_not_hold_the_group() -> void:
	await _open([0, 1])
	for player in 2:
		hurt(_story.get_hero(player).vitality, 1)
	await _camp()
	await _choose(Hero.SHORT_REST)
	await _wait_guard()
	await confirm(0)
	await confirm(1)
	await _wait_guard()
	Input.joy_connection_changed.emit(1, false)
	await wait_frames(1)
	await press(0, JOY_BUTTON_DPAD_DOWN)
	await confirm(0)
	check(_story.resting.session.step == RestSession.Step.DONE, "o descanso acaba")


func test_absent_hero_rests_with_the_group() -> void:
	await _open([0, 1])
	hurt(_story.get_hero(1).vitality, 1)
	(_world.get_node("SaveKeeper") as SaveKeeper).save()
	_world = await resume_adventure({0: 0})
	_bind()
	await _wait_arrival()
	await _camp()
	var site: CampSite = _world.get_node("CampKeeper").get_child(0)
	check(site.get_node("Seats/Seat2").get_child_count() == 1, "quem faltou também se senta")
	await _choose(Hero.LONG_REST)
	await _wait_guard()
	await confirm(0)
	await _sleep()
	var vitality := _story.get_hero(1).vitality
	check(vitality.hit_points == vitality.max_hit_points, "e acorda bem")


## As outras janelas abrem por cima, e o acampamento volta depois delas.
func test_other_windows_open_over_the_camp() -> void:
	await _open([0, 1])
	await _camp()
	var camp: CampWindow = _ui.get_node("CampWindow")
	for action: Array in [["journal", "JournalWindow"], ["bags", "InventoryWindow"], ["magic", "GrimoireWindow"]]:
		await _choose(action[0])
		check(_ui._window == _ui.get_node(action[1]) and not camp.visible, "%s abre" % action[0])
		check(not _ui.find_save_problem().is_empty(), "e não salva com ela")
		await wait_frames(20)
		await press(0, JOY_BUTTON_B)
		check(_ui._window == camp and camp.visible, "%s fecha" % action[0])
	await _choose("talk")
	check(camp._is_talking and camp._options.size() == 2, "o assunto e voltar")
	await _wait_guard()
	await confirm(1)
	var reading: ReadingWindow = _ui.get_node("ReadingWindow")
	check(_ui._window == reading and reading._slot.index == 1, "quem escolhe lê")
	await wait_frames(20)
	await confirm(1)
	await wait_frames(20)
	check(_ui._window == camp and _story.has_flag("heard"), "com consequência")


## Uma conversa aberta no acampamento pode pedir um teste. Tudo volta na ordem.
func test_windows_come_back_in_order() -> void:
	await _open([0], [], func(files: Dictionary) -> void:
		files["checks/ask.json"] = {
			"id": "ask", "name": "Pedido", "text": "Ela pensa.", "skill": "persuasion", "difficulty": 10,
			"who": "actor", "success_text": "Sim.", "failure_text": "Não.",
		}
		files["dialogues/ana.json"].nodes[0].options.insert(0, {
			"text": "Insistir.", "check": {"id": "ask", "success": "bye", "failure": "bye"},
		})
	)
	await _camp()
	var camp: CampWindow = _ui.get_node("CampWindow")
	GameEvents.publish(GameEvent.DIALOGUE_REQUESTED, {"dialogue": "ana", "npc": "ana", "player": 0})
	await wait_frames(2)
	var dialogue: DialogueBox = _ui.get_node("DialogueBox")
	check(_ui._window == dialogue and _ui._suspended == [camp], "a conversa, por cima")
	for _press in 12:
		if _ui._window == _ui.get_node("CheckWindow"):
			break
		await confirm(0)
		await wait_frames(10)
	check(_ui._suspended == [camp, dialogue], "o teste, por cima das duas")
	for _press in 12:
		if _ui._window == dialogue:
			break
		await wait_frames(30)
		await confirm(0)
	check(_ui._window == dialogue and dialogue.visible, "primeiro volta a conversa")
	for _press in 12:
		if _ui._window == camp:
			break
		await wait_frames(10)
		await confirm(0)
	check(_ui._window == camp and camp.visible and _ui._suspended.is_empty(), "e depois o fogo")


func test_waiting_for_the_night() -> void:
	await _open([0], [], func(files: Dictionary) -> void: files["campaign.json"].clock = {"start": 15})
	await _camp()
	var light: MapLight = _world.get_node("CampKeeper").get_child(0).get_node("Light")
	var day := light.color
	await _choose("wait")
	check(_story.clock.get_period() == Clock.DUSK and light.color == day, "a hora muda")
	await wait_frames(110)
	check(light.color != day, "e a luz vai atrás")
	await _choose("wait")
	await wait_frames(110)
	check(light.is_dark(), "até a noite")
	await _choose("leave")
	await _wait_arrival()
	check((_world.get_node("Map") as GameMap).is_dark(), "que também caiu sobre o mapa")
	check(get_characters(_world)[0].has_node("Torch"), "com uma luz em cada herói")


func test_saving_by_the_fire() -> void:
	await _open([0, 1])
	var spot := get_characters(_world)[0].global_position
	await _camp()
	check(_world.find_save_problem().is_empty(), "o acampamento é um bom momento")
	await _choose("save")
	check(_ui.get_node("CampWindow").get_node("%TextLabel").text == "Aventura salva.", "e avisa")
	var notice: Control = _ui.get_node("SaveNotice")
	check(
		notice.visible and CampWindow.FREE_AREA.encloses(notice.get_global_rect()),
		"o aviso fica ao lado da janela: %s" % notice.get_global_rect()
	)
	_story.apply([{"set_flag": "later"}])
	_world = await resume_adventure({0: 0, 1: 1})
	_bind()
	await _wait_arrival()
	check(not _story.has_flag("later") and _ui._window == null, "continua no mapa")
	check(not _story.resting.is_camping() and _story.setting == "road", "fora do acampamento")
	check(get_characters(_world)[0].global_position.distance_to(spot) < 2.0, "ao lado do fogo")


func test_saves_by_itself_after_the_rest() -> void:
	await _open([0])
	var vitality := _story.get_hero(0).vitality
	hurt(vitality, 1)
	await _camp()
	await wait_frames(60)
	check(_read_saved_points() == 1, "salva junto ao fogo, sem ninguém pedir")
	await _choose(Hero.LONG_REST)
	await _wait_guard()
	await confirm(0)
	await _sleep()
	await wait_frames(60)
	check(_read_saved_points() == 1, "com a janela do descanso, espera")
	await confirm(0)
	await wait_frames(60)
	check(_read_saved_points() == vitality.max_hit_points, "e depois salva o grupo descansado")


func _read_saved_points() -> int:
	var saved := SaveStore.load_one(_world.get_node("SaveKeeper")._id)
	return 0 if saved == null else int(saved.state.story.heroes["0"].vitality.hit_points)


## Acordado no meio da noite, o grupo volta ao mapa para a luta e pode tentar dormir de novo.
func test_raid_interrupts_the_night() -> void:
	await _open([0, 1], [], func(files: Dictionary) -> void:
		files["campaign.json"].clock = {"start": 20, "pace": 0}
		files["camps/den.json"].nights = [{
			"id": "raid", "text": "Passos.", "interrupts": true, "effects": [{"start_encounter": "wolves"}]
		}]
	)
	hurt(_story.get_hero(0).vitality, 1)
	await _camp()
	await _choose(Hero.LONG_REST)
	await _wait_guard()
	await confirm(0)
	await confirm(1)
	await _sleep()
	check(_ui.get_node("RestWindow").get_node("%NightBox").visible, "alguém conta o que houve")
	var speech: Speech = _ui.get_node("RestWindow")._speech
	check(speech != null and speech.text == "Passos.", "com a voz do mestre")
	check(_story.get_hero(0).vitality.hit_points == 1 and _story.goods.count_food() == _MEALS, "nada feito")
	await _wait_guard()
	await confirm(1)
	check(_ui._window == null and not _story.resting.is_camping(), "fora da cama")
	check(speech.state == Speech.State.ENDED, "e a voz não fica para trás")
	var encounters: EncounterKeeper = _world.get_node("EncounterKeeper")
	for _frame in 300:
		await wait_frames(1)
		if encounters.is_fighting:
			break
	check(encounters.is_fighting and not _world.get_node("CampKeeper").is_open(), "para a luta")
	check(_world.get_node("Map").visible and _story.setting == CampaignSchema.BATTLE_SETTING, "no mapa")


## A recusa aparece no mapa, sem mudar de cena.
func test_closed_camp_says_why() -> void:
	await _open([0], [], func(files: Dictionary) -> void:
		files["camps/den.json"]["if"] = [{"flag": "has_key"}]
		files["camps/den.json"].closed_text = "Molhado demais."
	)
	_story.use_object("pit", 0, _story.heroes[0])
	await wait_frames(3)
	var reading: ReadingWindow = _ui.get_node("ReadingWindow")
	check(_ui._window == reading, "um aviso")
	check(not _world.get_node("CampKeeper").is_open(), "e nada de acampamento")


func test_inn_charges_once() -> void:
	await _open([0, 1])
	_story.goods.purse.add(500 - _story.goods.purse.copper)
	hurt(_story.get_hero(0).vitality, 1)
	GameEvents.publish(GameEvent.INN_REQUESTED, {"inn": "ana_inn", "player": 0})
	await wait_frames(2)
	var window: CampWindow = _ui.get_node("CampWindow")
	check(_ui._window == window and _story.resting.is_at_inn(), "a janela da hospedagem")
	check(_world.get_node("Map").visible and _world.get_node("Party").is_frozen, "sobre o mapa")
	check(window._options[1].title == "Passar a noite (2 PO)", window._options[1].title)
	await _choose(Hero.LONG_REST)
	await _wait_guard()
	check(_story.goods.purse.copper == 500, "ninguém paga antes de aceitar")
	await confirm(0)
	await confirm(1)
	await confirm(0)
	await confirm(1)
	await _sleep()
	check(_story.goods.purse.copper == 300, "uma conta só: %d" % _story.goods.purse.copper)
	await _wait_guard()
	await confirm(0)
	await _choose(Hero.LONG_REST)
	await confirm(0)
	check(_story.goods.purse.copper == 300 and _ui._window == window, "nem outra no mesmo dia")
	await _choose("leave")
	check(_ui._window == null and _story.resting.get_place().is_empty(), "de volta à aventura")
	check(not _world.get_node("Party").is_frozen, "com o grupo livre")
	check(not _world.get_node("PartyCamera").free_area.has_area(), "e a câmera inteira")


func test_inn_without_money() -> void:
	await _open([0, 1])
	_story.goods.purse.add(150 - _story.goods.purse.copper)
	hurt(_story.get_hero(0).vitality, 1)
	GameEvents.publish(GameEvent.INN_REQUESTED, {"inn": "ana_inn", "player": 0})
	await wait_frames(2)
	await _choose(Hero.LONG_REST)
	check(_ui._window == _ui.get_node("CampWindow"), "não aceita fiado")
	check(_story.goods.purse.copper == 150, "nem fica com o que havia")


func test_mouse_commands_the_camp() -> void:
	await _open([InputDevice.KEYBOARD])
	await _camp()
	var window: CampWindow = _ui.get_node("CampWindow")
	await _wait_guard()
	var index := window._options.find_custom(
		func(option: Dictionary) -> bool: return option.id == "journal"
	)
	await click(window.get_node("%Rows").get_child(index))
	check(window._cursor == index, "um clique escolhe")
	await click(window.get_node("%Rows").get_child(index))
	check(_ui._window == _ui.get_node("JournalWindow"), "outro abre")


## Abre a aventura de teste com um acampamento, uma hospedagem e comida.
func _open(devices: Array[int], classes: Array[String] = [], change := Callable()) -> void:
	party_classes = classes
	_world = await open_fixture(devices, func(files: Dictionary) -> void:
		files["maps/village.json"].entities.append({
			"kind": "campfire", "spot": "notice_board", "id": "pit", "name": "Fogueira"
		})
		files["camps/den.json"] = {
			"id": "den", "name": "Toca", "object": "pit",
			"talks": [{
				"id": "stars", "name": "Estrelas", "pages": ["{hero} aponta."],
				"effects": [{"set_flag": "heard"}],
			}],
		}
		files["inns/ana.json"] = {"id": "ana_inn", "name": "Casa da Ana", "price": 100}
		files["dialogues/ana.json"].nodes[1].effects = [{"open_inn": "ana_inn"}]
		if change.is_valid():
			change.call(files)
	)
	party_classes = []
	_bind()
	for player in _story.heroes:
		var bag := _story.goods.get_bag(player)
		bag.remove("rations", bag.count("rations"))
	_story.goods.get_bag(0).add("rations", _MEALS)
	_story.use_object("pit", 0, _story.heroes[0])
	await wait_frames(2)


func _bind() -> void:
	_story = _world.get_node("Story")
	_ui = _world.get_node("AdventureUi")


## Usa a fogueira já acesa e espera a janela.
func _camp() -> void:
	_story.use_object("pit", 0, _story.heroes[0])
	for _frame in 300:
		await wait_frames(1)
		if _ui._window is CampWindow:
			break
	check(_ui._window is CampWindow and _world.get_node("CampKeeper").is_open(), "o grupo acampa")


func _wait_arrival() -> void:
	for _frame in 300:
		await wait_frames(1)
		if not _world._is_travelling:
			break
	await wait_frames(2)


func _wait_guard() -> void:
	await wait_frames(30)


func _sleep() -> void:
	var window: RestWindow = _ui.get_node("RestWindow")
	for _frame in 400:
		await wait_frames(1)
		if not window._is_sleeping:
			break


## Vai até a ação e a confirma, com quem joga primeiro.
func _choose(action: String) -> void:
	var window: CampWindow = _ui.get_node("CampWindow")
	var device := PlayerRoster.get_present_slots()[0].device_id
	await _wait_guard()
	for _row in window._options.size():
		if window._options[window._cursor].id == action:
			break
		if device == InputDevice.KEYBOARD:
			await press_key(KEY_DOWN)
		else:
			await press(device, JOY_BUTTON_DPAD_DOWN)
	check(window._options[window._cursor].id == action, "há a ação %s" % action)
	await confirm(device)
	await wait_frames(2)
