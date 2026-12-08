extends TestSuite
## Missões: estados, metas, decisões, recompensas, diário, acompanhamento e notificações.

const _DEMO_DIRECTORY := "res://campaigns/missing_villager"
const _SAFE_AREA := Rect2(48.0, 28.0, 1184.0, 664.0)

var _story: Story
var _events: Array[GameEvent] = []


func _ready() -> void:
	GameEvents.published.connect(func(event: GameEvent) -> void: _events.append(event))


func _exit_tree() -> void:
	World.campaign_directory = _DEMO_DIRECTORY
	CampaignFixture.clear()


func test_quest_passes_through_every_state() -> void:
	_begin({
		"first": {}, "second": {"requires": [{"quest": "first", "is": "completed"}]},
	})
	check(_story.get_quest_state("first") == QuestLog.AVAILABLE, "sem requisito, disponível")
	check(_story.get_quest_state("second") == QuestLog.LOCKED, "com requisito, bloqueada")
	check(_is_met({"quest": "second", "is": "inactive"}), "bloqueada também é inativa")
	_story.apply([{"start_quest": "second"}])
	check(_story.get_quest_state("second") == QuestLog.LOCKED, "bloqueada não começa")
	check(_count(GameEvent.QUEST_STARTED) == 0, "nem anuncia")

	_story.apply([{"start_quest": "first"}])
	check(_story.get_quest_state("first") == QuestLog.ACTIVE, "em andamento")
	_finish("first")
	check(_story.get_quest_state("first") == QuestLog.COMPLETED, "concluída")
	check(_story.get_quest_state("second") == QuestLog.AVAILABLE, "liberou a outra")
	check(_count(GameEvent.QUEST_AVAILABLE) == 1, "avisa uma vez")
	_story.apply([{"start_quest": "second"}, {"fail_quest": "second"}])
	check(_story.get_quest_state("second") == QuestLog.FAILED, "fracassada")
	check(_count(GameEvent.QUEST_AVAILABLE) == 1, "sem repetir o aviso")


func test_endings_happen_once() -> void:
	_begin({"first": {
		"reward": {"text": "A gratidão de Ana.", "gold": 5},
		"on_complete": [{"journal": "Venceu."}], "on_fail": [{"journal": "Perdeu."}],
	}, "second": {"on_fail": [{"journal": "Perdeu."}]}})
	_story.apply([{"start_quest": "first"}, {"start_quest": "second"}])
	for _time in 3:
		_finish("first")
		_story.apply([{"fail_quest": "second"}, {"fail_quest": "first"}])
	check(_story.get_journal() == ["Venceu.", "Perdeu."], "diário: %s" % [_story.get_journal()])
	check(_count(GameEvent.QUEST_COMPLETED) == 1 and _count(GameEvent.QUEST_FAILED) == 1, "eventos")
	check(_story.get_rewards().size() == 1, "uma recompensa")
	check(_story.get_rewards()[0].text == "A gratidão de Ana.", "com a parte narrativa")


func test_parallel_sequential_and_optional_objectives() -> void:
	_begin({"first": {"objectives": [
		{"id": "a", "text": "A.", "done_when": {"event": "map_entered"}},
		{"id": "b", "text": "B.", "goal": {"open": "box"}},
		{"id": "c", "text": "C.", "after": ["a", "b"], "goal": {"talk": "ana"}},
		{"id": "d", "text": "D.", "optional": true, "goal": {"investigate": "note"}},
	]}})
	_story.apply([{"start_quest": "first"}])
	check(_get_open("first") == ["a", "b", "d"], "paralelos: %s" % [_get_open("first")])
	_story.use_object("box", 0, null)
	check(_get_open("first") == ["a", "d"], "em qualquer ordem")
	_enter("village")
	check(_get_open("first") == ["c", "d"], "o seguinte espera os dois")
	_talk("ana")
	check(_story.get_quest_state("first") == QuestLog.COMPLETED, "sem precisar do opcional")


func test_one_event_completes_every_matching_objective() -> void:
	_begin({"first": {"objectives": [
		{"id": "a", "text": "A.", "goal": {"open": "box"}},
		{"id": "b", "text": "B.", "optional": true, "done_when": {
			"event": "object_state_changed", "object": "box", "state": "open",
		}},
	]}})
	_story.apply([{"start_quest": "first"}])
	_story.use_object("box", 0, null)
	check(_story.is_objective_done("first", "b"), "o opcional não se perde")
	check(_count(GameEvent.QUEST_COMPLETED) == 1, "e a missão termina")


## Cada meta, com o que a alcança.
func test_goals() -> void:
	var cases: Dictionary[String, Callable] = {
		"talk:ana": _talk.bind("ana"),
		"return:ana": _talk.bind("ana"),
		"find:key": _use.bind("box"),
		"investigate:note": _use.bind("note"),
		"open:box": _use.bind("box"),
		"activate:lever": _use.bind("lever"),
		"visit:woods": _enter.bind("woods"),
		"reach:glade": _reach.bind("glade"),
		"decide:fate": func() -> void: _story.apply([{"decide": "fate", "as": "mercy"}]),
		"overcome:wolves": func() -> void: _story.apply([{"avoid_encounter": "wolves"}]),
	}
	check(cases.size() == CampaignSchema.GOALS.size(), "todas as metas")
	for case in cases:
		var goal := {case.get_slice(":", 0): case.get_slice(":", 1)}
		_begin({"first": {"objectives": [{"id": "a", "text": "A.", "goal": goal}]}})
		_enter("village")
		_story.apply([{"start_quest": "first"}])
		check(not _story.is_objective_done("first", "a"), "%s: pendente" % case)
		cases[case].call()
		cases[case].call()
		check(_story.is_objective_done("first", "a"), "%s: alcançada" % case)
		check(_count(GameEvent.OBJECTIVE_COMPLETED) == 1, "%s: uma vez" % case)
		check(_count(GameEvent.QUEST_COMPLETED) == 1, "%s: missão concluída" % case)

		# O que já foi feito vale; uma conversa antiga, não.
		_begin({"first": {"objectives": [{"id": "a", "text": "A.", "goal": goal}]}})
		cases[case].call()
		_story.apply([{"start_quest": "first"}])
		var is_talk: bool = goal.has("talk") or goal.has("return")
		check(_story.is_objective_done("first", "a") != is_talk, "%s: feito antes" % case)


func test_conversation_goal_needs_a_new_conversation() -> void:
	_begin({"first": {"objectives": [{"id": "a", "text": "A.", "goal": {"return": "ana"}}]}})
	var talk := {"dialogue": "ana", "npc": "ana", "player": 0}
	GameEvents.publish(GameEvent.DIALOGUE_STARTED, talk)
	_story.apply([{"start_quest": "first"}])
	GameEvents.publish(GameEvent.DIALOGUE_ENDED, talk)
	check(not _story.is_objective_done("first", "a"), "a conversa que deu a missão não conta")
	_talk("ana")
	check(_story.is_objective_done("first", "a"), "a seguinte, sim")


func test_hidden_objectives_wait_to_be_revealed() -> void:
	_begin({"first": {"objectives": [
		{"id": "a", "text": "A.", "done_when": {"event": "map_entered"}},
		{"id": "b", "text": "B.", "hidden": true, "goal": {"open": "box"}},
	]}}, [{"reveal_objective": "b", "of": "first"}])
	_story.apply([{"start_quest": "first"}])
	_story.use_object("box", 0, null)
	_enter("village")
	check(_get_open("first").is_empty(), "oculto não aparece")
	check(_story.get_quest_state("first") == QuestLog.ACTIVE, "mas a missão espera por ele")
	_story.apply([
		{"reveal_objective": "b", "of": "first"}, {"reveal_objective": "b", "of": "first"}
	])
	check(_count(GameEvent.OBJECTIVE_REVEALED) == 1, "revelado uma vez")
	check(_story.get_quest_state("first") == QuestLog.COMPLETED, "o baú já estava aberto")


func test_decisions_cannot_be_undone() -> void:
	_begin({"first": {}})
	check(_story.get_decision("fate").is_empty(), "nada decidido")
	_story.apply([{"decide": "fate", "as": "mercy"}, {"decide": "fate", "as": "justice"}])
	check(_story.get_decision("fate") == "mercy", "vale a primeira")
	check(_is_met({"decision": "fate", "is": "mercy"}), "condição")
	check(not _is_met({"decision": "fate", "is": "justice"}), "e a outra escolha não")
	check(_count(GameEvent.DECISION_MADE) == 1, "um evento")


func test_repeated_conversation_rewards_once() -> void:
	_begin({"first": {}})
	var gift := _read_effects([{"reward": {"gold": 3}, "id": "gift"}])
	_story.apply(gift)
	_story.apply(gift)
	check(_story.get_rewards().size() == 1, "presente dado uma vez")
	check(_events[-1].data.source == "gift", "com a origem")


func test_quest_mistakes_are_reported() -> void:
	var cases: Array[Array] = [
		[{"requires": [{"quest": "second", "is": "completed"}]}, "depende da própria missão"],
		[{"requires": [{"class": "mage"}]}, "a missão é do grupo"],
		[{"kind": "epic"}, "deve ser main, side"],
		[{"objectives": [{"id": "a", "text": "A.", "goal": {"open": "lever"}}]}, "chest ou door"],
		[{"objectives": [{"id": "a", "text": "A.", "goal": {"find": "crown"}}]}, "o item 'crown'"],
		[{"objectives": [{"id": "a", "text": "A.", "goal": {"talk": "bob"}}]}, "'bob' em npcs"],
		[{"objectives": [{"id": "a", "text": "A.", "goal": {"visit": "moon"}}]}, "'moon' em maps"],
		[{"objectives": [{"id": "a", "text": "A.", "goal": {"decide": "war"}}]}, "decisão 'war'"],
		[{"objectives": [{"id": "a", "text": "A.", "goal": {"steal": "x"}}]}, "exatamente um"],
		[{"objectives": [{"id": "a", "text": "A.", "goal": {"open": "box"}, "done_when":
			{"event": "map_entered"}}]}, "não os dois"],
		[{"objectives": [{"id": "a", "text": "A.", "goal": {"open": "box"}, "hidden": true}]},
			"revela este objetivo"],
		[{"on_fail": [{"journal": "x"}], "objectives": [{"id": "a", "text": "A".repeat(91),
			"goal": {"open": "box"}}]}, "o máximo é 90"],
	]
	for case in cases:
		var files := _create_files({
			"first": case[0], "second": {"requires": [{"quest": "first", "is": "completed"}]}
		}, [])
		CampaignFixture.save(files)
		var loader := CampaignLoader.new()
		check(loader.load_from(CampaignFixture.DIRECTORY) == null, "recusada: %s" % [case[0]])
		check("\n".join(loader.problems).contains(case[1]), "%s: %s" % [case[1], loader.problems])


func test_tracker_follows_the_last_change() -> void:
	var world := await _open([0, InputDevice.KEYBOARD], {
		"first": {"objectives": [
			{"id": "a", "text": "Um.", "goal": {"open": "box"}},
			{"id": "b", "text": "Dois.", "goal": {"activate": "lever"}, "optional": true},
			{"id": "c", "text": "Três.", "goal": {"investigate": "note"}},
			{"id": "d", "text": "Quatro.", "goal": {"talk": "ana"}},
		]},
		"second": {"kind": "side"},
	})
	var tracker: QuestTracker = world.get_node("AdventureUi/QuestTracker")
	check(_list_texts(tracker) == ["J ou Y: diário    I ou X: mochila"], "vazio: %s" % [_list_texts(tracker)])
	_story.apply([{"start_quest": "first"}])
	check(_list_texts(tracker) == [
		"Missão first", "• Um.", "• Dois. (opcional)", "• Três.", "e mais 1 no diário",
		"J ou Y: diário    I ou X: mochila",
	], "missão: %s" % [_list_texts(tracker)])
	_story.apply([{"start_quest": "second"}])
	check(_list_texts(tracker)[0] == "Missão second", "a mais recente")
	_finish("second")
	check(_list_texts(tracker)[0] == "Missão first", "concluída, volta à outra")
	_story.apply([{"fail_quest": "first"}])
	check(_list_texts(tracker) == ["J ou Y: diário    I ou X: mochila"], "nada a fazer")


func test_notices_show_every_change_in_order() -> void:
	var world := await _open([0], {"first": {"reward": {"gold": 5, "items": [
		{"id": "apple", "count": 2}
	]}}, "second": {}})
	_story.apply([{"start_quest": "first"}, {"start_quest": "second"}])
	_finish("first")
	_story.apply([{"fail_quest": "second"}])
	var notice: QuestNotice = world.get_node("AdventureUi/Notices/QuestNotice")
	var seen: Array[String] = []
	for _tick in 1200:
		await get_tree().physics_frame
		var text := "%s: %s" % [
			notice.get_node("%HeadingLabel").text, notice.get_node("%TextLabel").text
		]
		if notice.visible and notice.modulate.a == 1.0 and (seen.is_empty() or seen[-1] != text):
			seen.append(text)
			check(_SAFE_AREA.encloses(notice.get_global_rect()), "%s na área segura" % text)
	check(seen == [
		"Nova missão: Missão first", "Nova missão: Missão second",
		"Missão concluída: Missão first", "Recompensa: 5 de ouro, Maçã (2)",
		"Missão fracassada: Missão second",
	], "avisos: %s" % [seen])
	check(not notice.visible, "depois some")
	check(not world.get_node("Party").is_frozen, "sem parar o grupo")


func test_anyone_reads_the_journal() -> void:
	var world := await _open([InputDevice.KEYBOARD, 1], {
		"first": {}, "second": {"kind": "side"}, "third": {},
	})
	var window: JournalWindow = world.get_node("AdventureUi/JournalWindow")
	await press_key(KEY_J)
	check(window.visible and world.get_node("Party").is_frozen, "J abre e o grupo espera")
	check(window.get_node("%EmptyLabel").text.contains("nenhuma missão"), "ainda vazio")
	await press(1, JOY_BUTTON_Y)
	check(not window.visible and not world.get_node("Party").is_frozen, "o outro fecha com Y")

	_story.apply([
		{"start_quest": "second"}, {"start_quest": "first"}, {"start_quest": "third"},
		{"journal": "Primeira."}, {"journal": "Segunda."},
	])
	_finish("third")
	await press(1, JOY_BUTTON_Y)
	var name_label: Label = window.get_node("%NameLabel")
	check(name_label.text == "Missão first", "a principal primeiro: %s" % name_label.text)
	check(window.get_node("%StateLabel").text == "Missão principal · em andamento", "estado")
	await press_key(KEY_S)
	check(name_label.text == "Missão second", "depois a secundária")
	check(window.get_node("%StateLabel").text.begins_with("Missão secundária"), "tipo")
	await press(1, JOY_BUTTON_DPAD_DOWN, 2)
	check(name_label.text == "Missão third", "por fim as encerradas")
	check("Já feito" in _list_texts(window.get_node("%Details")), "o que já foi feito")
	await press_key(KEY_D)
	check(_list_texts(window.get_node("%Notes")) == ["Segunda.", "Primeira."], "anotações")
	await click(window.get_node("%QuestsTab"))
	check(window.get_node("%QuestsPage").visible, "o mouse também folheia")
	await press_key(KEY_TAB)
	check(not window.visible, "Tab fecha")


func test_journal_waits_for_its_moment() -> void:
	var world := await _open([0, 1], {"first": {}})
	var window: JournalWindow = world.get_node("AdventureUi/JournalWindow")
	GameEvents.publish(GameEvent.READING_REQUESTED, {
		"title": "Placa", "pages": ["Texto."], "kind": "sign", "player": 0
	})
	await press(1, JOY_BUTTON_Y)
	check(not window.visible, "não abre sobre outra janela")
	await press(0, JOY_BUTTON_A)
	check(not window.visible, "nem depois dela")
	await press(3, JOY_BUTTON_Y)
	check(not window.visible, "um controle de fora não abre")
	await press(0, JOY_BUTTON_START)
	await press(1, JOY_BUTTON_Y)
	check(not window.visible, "nem com o jogo em pausa")


func test_fullest_journal_fits_the_screen() -> void:
	var words := "palavras compridas e curtas "
	var objectives: Array[Dictionary] = []
	for index in CampaignSchema.MAX_OBJECTIVES:
		objectives.append({
			"id": "o%d" % index, "goal": {"open": "box"}, "optional": index % 2 == 1,
			"text": words.repeat(9).left(CampaignSchema.MAX_OBJECTIVE_LENGTH),
		})
	var quests := {}
	for index in 12:
		quests["q%d" % index] = {
			"name": "W".repeat(CampaignSchema.MAX_NAME_LENGTH), "objectives": objectives,
			"description": words.repeat(60).left(CampaignSchema.MAX_TEXT_LENGTH),
			"reward": {"text": words.repeat(60).left(CampaignSchema.MAX_TEXT_LENGTH)},
		}
	var world := await _open([0], quests)
	for index in 12:
		_story.apply([{"start_quest": "q%d" % index}])
		_story.apply([{"journal": words.repeat(60).left(CampaignSchema.MAX_TEXT_LENGTH)}])
	var window: JournalWindow = world.get_node("AdventureUi/JournalWindow")
	await press(0, JOY_BUTTON_Y)
	var open := await _read_all(window, window.get_node("%Details"))
	check(open == 12 * (1 + CampaignSchema.MAX_OBJECTIVES), "tudo a fazer: %d linhas" % open)
	await press(0, JOY_BUTTON_DPAD_RIGHT)
	var notes := await _read_all(window, window.get_node("%Notes"))
	check(notes == 12, "todas as anotações: %d" % notes)
	await press(0, JOY_BUTTON_Y)
	_story.use_object("box", 0, null)
	await press(0, JOY_BUTTON_A)
	await press(0, JOY_BUTTON_Y)
	var done := await _read_all(window, window.get_node("%Details"))
	check(done == 12 * (3 + CampaignSchema.MAX_OBJECTIVES), "tudo feito: %d linhas" % done)


## Folheia a aba até o fim, conferindo cada página. Retorna quantas linhas foram lidas.
func _read_all(window: JournalWindow, box: Control) -> int:
	var count := 0
	for _page in 100:
		await wait_frames(2)
		_check_fits(window, window.get_node("%PageLabel").text)
		count += box.get_child_count()
		if window.get_node("%PageLabel").text.ends_with(_get_last_page(window)):
			break
		await press(0, JOY_BUTTON_DPAD_DOWN)
	return count


## Último número de "Página 1 de 4".
func _get_last_page(window: JournalWindow) -> String:
	var count: String = window.get_node("%PageLabel").text.get_slice(" de ", 1)
	return "%s de %s" % [count, count]


func _check_fits(window: Control, page: String) -> void:
	for part: Control in [window, window.get_node("Overlay/Tabs")]:
		var rect := part.get_global_rect()
		check(_SAFE_AREA.encloses(rect), "%s: %s na área segura" % [page, part.name])
	for label: Label in window.get_node("Content").find_children("*", "Label", true, false):
		if label.is_visible_in_tree():
			var rect := label.get_global_rect()
			check(window.get_global_rect().encloses(rect), "%s: %s" % [page, rect])
			check(label.get_theme_font_size("font_size") >= 18, "%s: legível" % page)


## Missões com um objetivo cada, mudadas pelos campos informados. `extra` são efeitos que existem só
## para a campanha ser aceita.
func _create_files(quests: Dictionary, extra: Array) -> Dictionary:
	var files := CampaignFixture.create_files()
	files["encounters/wolves.json"].when = {"event": "region_entered", "region": "glade"}
	files["narrations/all.json"] = null
	files["quests/rescue.json"] = null
	files["campaign.json"].chapters[0].quests = quests.keys()
	files["maps/woods.json"] = {"id": "woods", "name": "Mata", "scene": "forest"}
	files["maps/village.json"].entities = [
		{"kind": "npc", "spot": "plaza_center", "npc": "ana"},
		{
			"kind": "chest", "spot": "plaza_corner", "id": "box", "name": "Baú",
			"pages": ["Uma chave."], "loot": {"items": [{"id": "key"}]},
		},
		{"kind": "clue", "spot": "gate_tracks", "id": "note", "name": "Bilhete", "pages": ["Oi."]},
		{"kind": "lever", "spot": "notice_board", "id": "lever", "name": "Alavanca"},
		{"kind": "region", "spot": "forest_path", "id": "glade"},
	]
	var effects: Array = extra + [
		{"decide": "fate", "as": "mercy"}, {"decide": "fate", "as": "justice"}
	]
	for quest_id: String in quests:
		files["quests/%s.json" % quest_id] = {
			"id": quest_id, "name": "Missão %s" % quest_id, "description": "Descrição.",
			"objectives": [{"id": "only", "text": "Faça."}],
		}.merged(quests[quest_id], true)
		effects.append({"start_quest": quest_id})
		if not quests[quest_id].has("objectives"):
			effects.append({"complete_objective": "only", "of": quest_id})
	files["dialogues/ana.json"] = {
		"id": "ana", "starts": [{"node": "hello"}],
		"nodes": [{"id": "hello", "text": "Oi.", "effects": effects}],
	}
	return files


func _begin(quests: Dictionary, extra: Array = []) -> void:
	CampaignFixture.save(_create_files(quests, extra))
	var loader := CampaignLoader.new()
	if is_instance_valid(_story):
		_story.free()
	_story = Story.new()
	_story.campaign = loader.load_from(CampaignFixture.DIRECTORY)
	check(_story.campaign != null, "campanha de teste: %s" % [loader.problems])
	add_child(_story)
	_events.clear()


func _open(devices: Array[int], quests: Dictionary) -> World:
	if is_instance_valid(_story):
		_story.free()
	CampaignFixture.save(_create_files(quests, []))
	World.campaign_directory = CampaignFixture.DIRECTORY
	var world := await open_adventure(devices)
	_story = world.get_node("Story")
	_events.clear()
	return world


func _finish(quest_id: String) -> void:
	_story.apply([{"complete_objective": "only", "of": quest_id}])


func _talk(npc_id: String) -> void:
	for type: String in [GameEvent.DIALOGUE_STARTED, GameEvent.DIALOGUE_ENDED]:
		GameEvents.publish(type, {"dialogue": npc_id, "npc": npc_id, "player": 0})


func _use(object_id: String) -> void:
	_story.use_object(object_id, 0, null)


func _enter(map_id: String) -> void:
	GameEvents.publish(GameEvent.MAP_ENTERED, {"map": map_id, "entry": "start"})


func _reach(region_id: String) -> void:
	GameEvents.publish(GameEvent.REGION_ENTERED, {
		"region": region_id, "map": "village", "player": 0
	})


func _get_open(quest_id: String) -> Array:
	return _story.get_open_objectives(quest_id).map(
		func(objective: Dictionary) -> String: return objective.id
	)


func _is_met(condition: Dictionary) -> bool:
	return _story.is_met([condition])


## Completa os valores padrão, como na leitura da campanha.
func _read_effects(effects: Array) -> Array:
	var type := {"list_of": CampaignSchema.Type.EFFECT}
	return CampaignReader.new().read(effects, type, "teste")


func _count(type: String) -> int:
	return _events.filter(func(event: GameEvent) -> bool: return event.type == type).size()


func _list_texts(root: Node) -> Array:
	return root.find_children("*", "Label", true, false).filter(
		func(label: Label) -> bool: return label.visible
	).map(func(label: Label) -> String: return label.text)

