extends TestSuite
## O mestre: regras de narração, o que a mesa permite, regiões, presença e as telas de narração.

const _SAFE_AREA := Rect2(48, 28, 1184, 664)


## Mestre de teste, no lugar do que segue regras. Anota o que vê e pede o que `reply` mandar.
class FakeMaster:
	extends GameMaster

	var seen: Array[String] = []
	var reply := Callable()

	func observe(event: GameEvent) -> void:
		seen.append(event.type)
		if reply.is_valid():
			reply.call(event, desk)


var _story: Story
var _desk: MasterDesk
var _master: GameMaster
var _events: Array[GameEvent] = []


func _ready() -> void:
	GameEvents.published.connect(func(event: GameEvent) -> void: _events.append(event))


func test_unique_narration_is_told_once() -> void:
	_begin([
		_narrate("once", {"event": "flag_changed", "flag": "a"}),
		_narrate("again", {"event": "flag_changed", "flag": "a"}, {"repeat": true}),
	])
	for value: bool in [true, false, true]:
		_story.apply([{"set_flag": "a"} if value else {"clear_flag": "a"}])
	check(_get_told() == ["once", "again", "again", "again"], "contadas: %s" % [_get_told()])
	check(not _desk.tell("once"), "nem a pedido do mestre")


func test_narration_waits_for_its_conditions() -> void:
	_begin([_narrate("late", {"event": "flag_changed"}, {"if": [{"flag": "b"}]})])
	_story.apply([{"set_flag": "a"}])
	check(_get_told().is_empty(), "condição falsa")
	check(not _desk.tell("late"), "a mesa também confere")
	_story.apply([{"set_flag": "b"}])
	check(_get_told() == ["late"], "condição verdadeira")


func test_narrations_keep_the_written_order() -> void:
	_begin([
		_narrate("third", {"event": "flag_changed", "flag": "a"}, {"after": ["second"]}),
		_narrate("second", {"event": "flag_changed", "flag": "b"}, {"after": ["first"]}),
		_narrate("first", {"event": "flag_changed", "flag": "c"}),
	])
	_story.apply([{"set_flag": "a"}, {"set_flag": "b"}])
	check(_get_told().is_empty(), "esperam as anteriores")
	check(not _desk.tell("third"), "nem a pedido do mestre")
	_story.apply([{"set_flag": "c"}])
	check(_get_told() == ["first", "second", "third"], "em ordem: %s" % [_get_told()])


func test_narration_changes_the_story_once() -> void:
	_begin([
		_narrate("found", {"event": "object_used", "object": "box"}, {
			"record": true, "effects": [{"start_quest": "rescue"}, {"mood": "tense"}],
		}),
		{
			"id": "silent", "when": {"event": "quest_started"},
			"effects": [{"set_object": "gate", "to": "open"}],
		},
	])
	_story.use_object("box", 0, null)
	_story.use_object("box", 1, null)
	check(_story.get_journal() == ["Texto de found."], "anotada uma vez")
	check(_story.get_quest_state("rescue") == QuestLog.ACTIVE, "missão liberada")
	check(_story.mood == "tense", "clima mudado")
	check(_story.get_object_state("gate") == "open", "objeto mudado por regra sem texto")
	check(_get_told() == ["found"], "sem texto, nada é exibido")


func test_encounter_is_requested_once() -> void:
	var when := {"event": "flag_changed", "flag": "a"}
	_begin([], func(files: Dictionary) -> void:
		files["encounters/wolves.json"].merge({"when": when, "if": [{"flag": "b"}]}, true)
	)
	GameEvents.publish(GameEvent.MAP_ENTERED, {"map": "village", "entry": "start"})
	_story.apply([{"set_flag": "a"}])
	check(_count(GameEvent.ENCOUNTER_REQUESTED) == 0, "condição falsa")
	_story.apply([{"set_flag": "b"}])
	for _time in 2:
		_story.apply([{"clear_flag": "a"}, {"set_flag": "a"}])
	check(_count(GameEvent.ENCOUNTER_REQUESTED) == 1, "um pedido só")
	check(_find(GameEvent.ENCOUNTER_REQUESTED) == {
		"encounter": "wolves", "map": "village", "spot": "forest_gate"
	}, "com o lugar")
	check(not _desk.request_encounter("wolves"), "nem a pedido do mestre")


func test_desk_refuses_what_is_not_up_to_the_master() -> void:
	_begin([])
	var refused: Dictionary[String, Variant] = {
		"não cabe ao mestre": [
			{"reward": {"gold": 100}, "id": "gift"}, {"decide": "fate", "as": "mercy"},
			{"complete_objective": "look", "of": "rescue"}, {"fail_quest": "rescue"},
		],
		"não existe": [
			{"start_quest": "moon"}, {"set_object": "moon", "to": "open"},
			{"travel": {"map": "moon", "entry": "start"}},
		],
		"cria a marca": [{"set_flag": "moon"}],
		"mestre": [{"explode": "village"}, {"journal": ""}, "texto", {"mood": "hungry"}],
	}
	for reason in refused:
		for effect: Variant in refused[reason]:
			_events.clear()
			var problems := _desk.act([{"journal": "Antes."}, effect])
			check(not problems.is_empty(), "%s: recusado" % [effect])
			check(reason in "\n".join(problems), "%s: %s" % [effect, problems])
			check(_events.is_empty(), "%s: nada acontece" % [effect])
	check(_story.get_journal().is_empty(), "nem o que estava certo no mesmo pedido")
	check(not _desk.tell("moon") and not _desk.request_encounter("moon"), "identificador falso")


func test_desk_applies_valid_requests() -> void:
	_begin([])
	var problems := _desk.act([
		{"narrate": "Venta."}, {"journal": "Ventou."}, {"start_quest": "rescue"},
		{"set_object": "gate", "to": "open"}, {"mood": "mysterious"},
	])
	check(problems.is_empty(), "aceito: %s" % [problems])
	check(_find(GameEvent.NARRATION_REQUESTED) == {
		"narration": "", "title": "", "text": "Venta.", "wait": false,
		"voice": NarrationSchema.DEFAULT_VOICE,
	}, "com os valores padrão")
	check(_story.get_quest_state("rescue") == QuestLog.ACTIVE, "missão")
	check(_story.get_object_state("gate") == "open", "objeto")


func test_snapshot_is_a_plain_copy() -> void:
	_begin([_narrate("found", {"event": "object_used"}, {"record": true})])
	GameEvents.publish(GameEvent.MAP_ENTERED, {"map": "village", "entry": "start"})
	_story.use_object("box", 0, null)
	_story.apply([{"decide": "fate", "as": "mercy"}, {"start_quest": "rescue"}])
	var snapshot := _desk.get_snapshot()
	check(PlainData.is_plain(snapshot), "só dados simples")
	check(snapshot.map == "village" and snapshot.mood == "calm", "lugar e clima")
	check(snapshot.flags == ["has_key"] and snapshot.decisions == {"fate": "mercy"}, "marcas")
	check(snapshot.quests.rescue.state == "active", "missões: %s" % snapshot.quests)
	check(snapshot.objects.box == "open" and snapshot.narrations == ["found"], "objetos e narrações")
	snapshot.flags.clear()
	snapshot.decisions.clear()
	snapshot.journal.clear()
	snapshot.quests.rescue.state = "failed"
	check(_desk.get_snapshot().flags == ["has_key"], "mexer na cópia não muda o jogo")
	check(_story.get_decision("fate") == "mercy" and _story.get_journal().size() == 1, "idem")
	check(_desk.campaign.narrations.is_read_only(), "e a campanha é somente leitura")


## Outro mestre usa o mesmo contrato, inclusive respondendo bem depois do evento.
func test_another_master_can_take_over() -> void:
	var master := FakeMaster.new()
	_begin([_narrate("rule", {"event": "object_used"})], Callable(), master)
	master.reply = func(event: GameEvent, desk: MasterDesk) -> void:
		if event.type == GameEvent.OBJECT_USED:
			await get_tree().create_timer(0.2).timeout
			desk.act([{"narrate": "Pensei e digo: cuidado."}])
	_story.use_object("box", 0, null)
	check(GameEvent.OBJECT_USED in master.seen, "vê os eventos")
	check(_count(GameEvent.NARRATION_REQUESTED) == 0, "a regra da campanha não se aplica sozinha")
	await wait_frames(20)
	check(_find(GameEvent.NARRATION_REQUESTED).get("text") == "Pensei e digo: cuidado.", "respondeu")


func test_mistakes_are_reported() -> void:
	var when := {"event": "flag_changed"}
	var cases: Array[Array] = [
		[{"id": "x", "when": when}, "precisa de 'text' ou de 'effects'"],
		[_narrate("x", when, {"repeat": true, "record": true}), "com 'repeat'"],
		[_narrate("x", when, {"repeat": true, "effects": [{"mood": "sad"}]}), "com 'repeat'"],
		[_narrate("x", {"event": "narration_ended"}, {"repeat": true}), "outra narração"],
		[_narrate("x", when, {"after": ["moon"]}), "não existe 'moon' em narrations"],
		[_narrate("x", when, {"after": ["x"]}), "depende da própria narração"],
		[_narrate("x", when, {"effects": [{"mood": "hungry"}]}), "mood: deve ser"],
		[_narrate("x", {"event": "region_entered", "region": "box"}), "não existe a região 'box'"],
		[_narrate("x", {"event": "mood_changed", "mood": "hungry"}), "não existe o clima 'hungry'"],
		[_narrate("x", {"event": "narration_ended", "narration": "y"}), "não existe 'y'"],
		[_narrate("x", {"event": "encounter_requested"}), "deve ser um fato"],
	]
	for case in cases:
		CampaignFixture.save(_create_files([case[0]]))
		var loader := CampaignLoader.new()
		check(loader.load_from(CampaignFixture.DIRECTORY) == null, "recusada: %s" % case[1])
		check(case[1] in "\n".join(loader.problems), "%s: %s" % [case[1], loader.problems])


func test_region_tells_when_the_group_arrives() -> void:
	var world := await _open([0, 1], [
		_narrate("woods", {"event": "region_entered", "region": "path"}, {"wait": true}),
	])
	var characters := get_characters(world)
	var spot := _get_spot(world, "forest_path")
	var origin := characters[0].global_position
	characters[1].global_position = spot
	await wait_physics(4)
	characters[0].global_position = spot + Vector2(20, 0)
	await wait_physics(4)
	check(_count(GameEvent.REGION_ENTERED) == 1, "só a chegada do primeiro conta")
	check(_find(GameEvent.REGION_ENTERED) == {
		"region": "path", "map": "village", "player": 1
	}, "diz quem chegou")
	check(_get_window(world).visible, "o mestre narra")
	await finish_narrations(world)
	for character in characters:
		character.global_position = origin
	await wait_physics(4)
	characters[0].global_position = spot
	await wait_physics(4)
	check(_count(GameEvent.REGION_ENTERED) == 2, "voltar conta de novo")
	check(not _get_window(world).visible, "mas a narração é única")


func test_narration_window_stops_the_group() -> void:
	var world := await _open([0, 1, 2, 3], [
		_narrate("long", {"event": "flag_changed"}, {"wait": true, "text": _get_long_text()}),
	])
	_events.clear()
	_story.apply([{"set_flag": "a"}])
	await wait_frames(2)
	var window := _get_window(world)
	check(window.visible and world.get_node("Party").is_frozen, "aberta, com o grupo parado")
	check(_find(GameEvent.NARRATION_STARTED).get("text") == _get_long_text(), "texto para a voz")

	await press(1, JOY_BUTTON_A)
	check(_get_page(window) == 1, "um toque no susto não passa a página")
	await wait_frames(30)
	for device in DEVICES:
		_send_button(device, JOY_BUTTON_A, true)
	await wait_frames(2)
	for device in DEVICES:
		_send_button(device, JOY_BUTTON_A, false)
	check(_get_page(window) == 2, "quatro toques juntos passam uma só: %d" % _get_page(window))
	await wait_frames(30)
	await press(3, JOY_BUTTON_DPAD_LEFT)
	check(_get_page(window) == 1, "qualquer jogador volta")
	await press(2, JOY_BUTTON_START)
	check(world.get_node("PauseMenu").visible, "e pode pausar")
	await press(2, JOY_BUTTON_START)
	check(_count(GameEvent.NARRATION_ENDED) == 0, "ainda não terminou")
	await finish_narrations(world)
	check(_count(GameEvent.NARRATION_ENDED) == 1, "terminou uma vez")
	check(not window.visible and not world.get_node("Party").is_frozen, "grupo livre")


func test_keyboard_also_turns_the_narration() -> void:
	var world := await _open([InputDevice.KEYBOARD], [
		_narrate("long", {"event": "flag_changed"}, {"wait": true, "text": _get_long_text()}),
	])
	_story.apply([{"set_flag": "a"}])
	await wait_frames(30)
	check("Enter" in _get_window(world).get_node("%HintLabel").text, "botão do teclado na tela")
	await press_key(KEY_ENTER)
	check(_get_page(_get_window(world)) == 2, "Enter avança")
	await finish_narrations(world)
	check(not _get_window(world).visible, "e termina")


func test_longest_narrations_fit_the_screen() -> void:
	var text := "Palavras compridas. ".repeat(60).left(CampaignSchema.MAX_NARRATION_LENGTH)
	var title := "W".repeat(CampaignSchema.MAX_NAME_LENGTH)
	var world := await _open([0, 1, 2, 3], [
		_narrate("stop", {"event": "flag_changed"}, {"wait": true, "text": text, "title": title}),
		_narrate("pass", {"event": "flag_changed"}, {"text": text, "title": title}),
	])
	_story.apply([{"set_flag": "a"}])
	var window := _get_window(world)
	var read := ""
	for _page in 20:
		await wait_frames(30)
		if not window.visible:
			break
		_check_fits(window)
		read += window.get_node("%TextLabel").text + " "
		await press(0, JOY_BUTTON_A)
	check(read.split(" ", false) == text.split(" ", false), "nenhuma palavra perdida")

	var banner := _get_banner(world)
	var pages: Array[String] = []
	for _frame in 10000:
		await wait_frames(1)
		if not banner.visible:
			break
		if banner.modulate.a == 1.0 and banner.get_node("%TextLabel").text not in pages:
			pages.append(banner.get_node("%TextLabel").text)
			_check_fits(banner)
			var foot := banner.get_global_rect().end.y
			check(is_equal_approx(foot, 720.0 - 92.0), "o pé não sai do lugar: %s" % foot)
	check(not banner.visible and not pages.is_empty(), "a faixa some sozinha")


func test_banner_does_not_stop_the_group() -> void:
	var world := await _open([0], [
		_narrate("one", {"event": "flag_changed", "flag": "a"}),
		_narrate("two", {"event": "flag_changed", "flag": "a"}),
	])
	_events.clear()
	_story.apply([{"set_flag": "a"}])
	await wait_frames(40)
	var banner := _get_banner(world)
	check(banner.visible and not world.get_node("Party").is_frozen, "na tela, com o grupo livre")
	check("O Mestre" in banner.get_node("%TitleLabel").text, "diz que é o mestre")
	await press(0, JOY_BUTTON_Y)
	check(not banner.visible, "dá lugar a uma janela")
	await wait_frames(600)
	check(_count(GameEvent.NARRATION_ENDED) == 0, "e espera, sem se perder")
	await press(0, JOY_BUTTON_Y)
	check(banner.visible and "one" in banner.get_node("%TextLabel").text, "volta de onde parou")
	for _frame in 2000:
		await wait_frames(1)
		if _count(GameEvent.NARRATION_ENDED) == 2:
			break
	var order := _events.filter(func(event: GameEvent) -> bool:
		return event.type in [GameEvent.NARRATION_STARTED, GameEvent.NARRATION_ENDED]
	).map(func(event: GameEvent) -> String: return event.data.narration)
	check(order == ["one", "one", "two", "two"], "uma de cada vez: %s" % [order])


func test_banner_does_not_cover_the_group() -> void:
	var world := await _open([0], [
		_narrate("high", {"event": "flag_changed", "flag": "a"}),
		_narrate("low", {"event": "flag_changed", "flag": "b"}),
	])
	var character := get_characters(world)[0]
	var banner := _get_banner(world)
	_story.apply([{"set_flag": "b"}])
	await wait_frames(40)
	check(banner.get_global_rect().end.y > 600.0, "normalmente, embaixo")
	await wait_frames(600)

	# No pé do mapa a câmera para, e o grupo desce na tela.
	character.global_position = Vector2(1024.0, 1240.0)
	await wait_physics(90)
	_story.apply([{"set_flag": "a"}])
	await wait_frames(40)
	var feet := character.get_global_transform_with_canvas().origin
	check(feet.y > 500.0, "o grupo está embaixo: %s" % feet)
	check(banner.visible and banner.get_global_rect().end.y < feet.y - 80.0, "a faixa sobe")
	_check_fits(banner)


func test_late_banner_is_dropped_after_a_trip() -> void:
	var world := await _open([0], [
		_narrate("one", {"event": "flag_changed", "flag": "a"}),
		_narrate("two", {"event": "flag_changed", "flag": "a"}),
		_narrate("three", {"event": "map_entered", "map": "woods"}),
	])
	_story.apply([{"set_flag": "a"}, {"travel": {"map": "woods", "entry": "village"}}])
	for _frame in 2000:
		await wait_frames(1)
		if _find(GameEvent.NARRATION_ENDED).get("narration") == "three":
			break
	var shown := _events.filter(func(event: GameEvent) -> bool:
		return event.type == GameEvent.NARRATION_ENDED
	).map(func(event: GameEvent) -> String: return event.data.narration)
	check(shown == ["one", "three"], "a da vila não aparece na mata: %s" % [shown])


func test_narration_waits_for_the_trip() -> void:
	var world := await _open([0], [
		_narrate("arrival", {"event": "map_entered", "map": "woods"}, {"wait": true}),
	])
	_story.apply([{"travel": {"map": "woods", "entry": "village"}}])
	var window := _get_window(world)
	for _frame in 200:
		await wait_frames(1)
		if not world.get_node("AdventureUi").is_on_hold:
			break
		check(not window.visible, "escondida durante a viagem")
	check(window.visible and world.get_node("Party").is_frozen, "abre na chegada")
	check(_story.mood == "mysterious", "clima do mapa")
	await finish_narrations(world)
	check(not world.get_node("Party").is_frozen, "grupo livre")


func test_people_come_and_go_with_the_story() -> void:
	var world := await _open([0], [], func(files: Dictionary) -> void:
		files["maps/village.json"].entities = [
			{"kind": "npc", "spot": "plaza_center", "npc": "ana", "if": [{"flag": "a"}]},
			{"kind": "npc", "spot": "notice_board", "npc": "ana", "if": [{"flag": "b"}]},
			{"kind": "clue", "spot": "gate_tracks", "id": "note", "name": "Nota", "pages": ["Oi."]},
		]
		files["encounters/wolves.json"] = null
	)
	var npcs := world.get_node("Entities")
	check(npcs.get_child_count() == 0, "ninguém ainda")
	_story.apply([{"set_flag": "a"}])
	await wait_frames(3)
	check(npcs.get_child_count() == 1, "chegou")

	# Com o diário aberto, a troca espera.
	await press(0, JOY_BUTTON_Y)
	_story.apply([{"clear_flag": "a"}, {"set_flag": "b"}])
	await wait_frames(60)
	check(npcs.get_child_count() == 1 and not npcs.get_child(0).is_leaving, "espera a janela")
	var old: Npc = npcs.get_child(0)
	get_characters(world)[0].global_position = old.global_position + Vector2(0, 28)
	await press(0, JOY_BUTTON_Y)
	await wait_physics(4)
	check(old.is_leaving and npcs.get_child_count() == 2, "um some enquanto o outro surge")
	await press(0, JOY_BUTTON_A)
	check(not world.get_node("AdventureUi").has_window(), "ninguém fala com quem está saindo")
	await wait_frames(60)
	check(npcs.get_child_count() == 1 and not is_instance_valid(old), "saiu de cena")
	check(npcs.get_child(0).modulate.a == 1.0, "o outro ficou")


func _check_fits(part: Control) -> void:
	for ribbon: Control in part.get_node("Overlay").find_children("*", "PanelContainer"):
		var rect := ribbon.get_global_rect()
		check(_SAFE_AREA.encloses(rect), "%s: fita %s" % [part.name, rect])
	check(_SAFE_AREA.encloses(part.get_global_rect()), "%s: %s" % [part.name, part.get_global_rect()])
	for label: Label in part.find_children("*", "Label", true, false):
		check(label.get_theme_font_size("font_size") >= 18, "%s legível na TV" % label.name)
		check(label.get_visible_line_count() == label.get_line_count(), "%s inteiro" % label.name)


func _narrate(id: String, when: Dictionary, changes := {}) -> Dictionary:
	return {"id": id, "when": when, "text": "Texto de %s." % id}.merged(changes, true)


## Campanha de teste com estas narrações, uma região, outro mapa e marcas que existem por existir.
func _create_files(narrations: Array, change := Callable()) -> Dictionary:
	var files := CampaignFixture.create_files()
	files["narrations/all.json"] = narrations
	files["maps/woods.json"] = {
		"id": "woods", "name": "Mata", "scene": "forest", "mood": "mysterious"
	}
	files["maps/village.json"].entities.append(
		{"kind": "region", "spot": "forest_path", "id": "path"}
	)
	files["dialogues/ana.json"].nodes[1].effects = [
		{"set_flag": "a"}, {"set_flag": "b"}, {"set_flag": "c"},
		{"decide": "fate", "as": "mercy"}, {"decide": "fate", "as": "justice"},
		{"travel": {"map": "woods", "entry": "village"}},
	]
	if change.is_valid():
		change.call(files)
	return files


## História e mestre sem a cena da aventura. Sem `master`, o que segue as regras.
func _begin(narrations: Array, change := Callable(), master: GameMaster = null) -> void:
	_clear()
	CampaignFixture.save(_create_files(narrations, change))
	var loader := CampaignLoader.new()
	_story = Story.new()
	_story.campaign = loader.load_from(CampaignFixture.DIRECTORY)
	check(_story.campaign != null, "campanha de teste: %s" % [loader.problems])
	add_child(_story)
	_desk = MasterDesk.new(_story)
	_master = ScriptedGameMaster.new() if master == null else master
	_master.setup(_desk)
	add_child(_master)
	GameEvents.published.connect(_master.observe)
	_events.clear()


func _open(devices: Array[int], narrations: Array, change := Callable()) -> World:
	_clear()
	CampaignFixture.save(_create_files(narrations, change))
	NextAdventure.campaign_directory = CampaignFixture.DIRECTORY
	var world := await open_adventure(devices)
	_story = world.get_node("Story")
	_events.clear()
	return world


## Os nós próprios do teste; os da aventura saem com a cena dela.
func _clear() -> void:
	for node: Node in get_children():
		node.free()


func _get_told() -> Array:
	return _events.filter(func(event: GameEvent) -> bool:
		return event.type == GameEvent.NARRATION_REQUESTED
	).map(func(event: GameEvent) -> String: return event.data.narration)


func _get_long_text() -> String:
	return "Uma frase comum, de tamanho médio, sobre a floresta. ".repeat(14).strip_edges()


func _get_page(window: NarrationWindow) -> int:
	return int(window.get_node("%PageLabel").text.get_slice(" ", 1))


func _send_button(device: int, button: JoyButton, is_pressed: bool) -> void:
	var event := InputEventJoypadButton.new()
	event.device = device
	event.button_index = button
	event.pressed = is_pressed
	Input.parse_input_event(event)


func _get_window(world: World) -> NarrationWindow:
	return world.get_node("AdventureUi/NarrationWindow")


func _get_banner(world: World) -> NarrationBanner:
	return world.get_node("AdventureUi/NarrationBanner")


func _get_spot(world: World, spot: String) -> Vector2:
	return world.get_node("Map").get_spot_position(spot)


func _count(type: String) -> int:
	return _events.filter(func(event: GameEvent) -> bool: return event.type == type).size()


## Dados do último evento do tipo, ou vazio.
func _find(type: String) -> Dictionary:
	var index := _events.rfind_custom(func(event: GameEvent) -> bool: return event.type == type)
	return {} if index < 0 else _events[index].data
