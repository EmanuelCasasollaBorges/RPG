extends TestSuite

var _story: Story
var _events: Array[GameEvent] = []


func _ready() -> void:
	GameEvents.published.connect(func(event: GameEvent) -> void: _events.append(event))


func _exit_tree() -> void:
	CampaignFixture.clear()


func test_options_lead_to_different_nodes() -> void:
	_begin()
	var runner := _start("mage")
	check(runner.text == "Ajuda?", "primeira fala")
	check(runner.options == ["Sim.", "Não."], "respostas: %s" % [runner.options])
	runner.choose(1)
	check(runner.text == "Até logo." and runner.options.is_empty(), "fala sem respostas")
	check(not runner.has_next and not runner.is_finished, "é a última")
	runner.advance()
	check(runner.is_finished, "terminou")
	check(_story.get_quest_state("rescue") == QuestLog.AVAILABLE, "recusou a missão")


func test_start_depends_on_the_story() -> void:
	_begin()
	var runner := _start("mage")
	runner.choose(0)
	check(runner.is_finished, "resposta sem continuação encerra")
	check(_story.get_quest_state("rescue") == QuestLog.ACTIVE, "efeito da resposta")
	check(_start("mage").text == "Até logo.", "outro começo com a missão ativa")


func test_options_depend_on_who_is_talking() -> void:
	_begin(func(files: Dictionary) -> void:
		files["dialogues/ana.json"].nodes[0].options[0]["if"] = [{"class": "warrior"}]
	)
	check(_start("warrior").options == ["Sim.", "Não."], "guerreiro")
	var runner := _start("mage")
	check(runner.options == ["Não."], "mago: %s" % [runner.options])
	runner.choose(0)
	check(runner.text == "Até logo.", "a escolha segue a lista exibida")


func test_node_effects_come_before_its_options() -> void:
	_begin(func(files: Dictionary) -> void:
		var node: Dictionary = files["dialogues/ana.json"].nodes[0]
		node.effects = [{"set_flag": "met_ana"}]
		node.options[0]["if"] = [{"flag": "met_ana"}]
	)
	check(_start("mage").options.size() == 2, "a marca criada na fala libera a resposta")


func test_nodes_can_follow_without_options() -> void:
	_begin(func(files: Dictionary) -> void:
		var nodes: Array = files["dialogues/ana.json"].nodes
		nodes[0].erase("options")
		nodes[0].next = "bye"
		nodes[1].effects = [{"start_quest": "rescue"}]
	)
	var runner := _start("mage")
	check(runner.has_next, "há outra fala")
	runner.advance()
	check(runner.text == "Até logo.", "seguiu")


func test_every_step_is_published() -> void:
	_begin()
	var runner := _start("mage")
	runner.choose(0)
	var talk := {"dialogue": "ana", "player": 2}
	var expected := [
		[GameEvent.DIALOGUE_STARTED, talk.merged({"npc": "ana"})],
		[GameEvent.DIALOGUE_OPTION_CHOSEN, talk.merged({"text": "Sim."})],
		[GameEvent.QUEST_STARTED, {"quest": "rescue"}],
		[GameEvent.DIALOGUE_ENDED, talk.merged({"npc": "ana"})],
	]
	var received := _events.map(func(event: GameEvent) -> Array: return [event.type, event.data])
	check(received == expected, "eventos: %s" % [received])


func test_group_vote_waits_for_all_and_reopens_on_a_tie() -> void:
	var world := await open_fixture([0, 1], func(files: Dictionary) -> void:
		files["dialogues/ana.json"].nodes[0].group_vote = true
	)
	var story: Story = world.get_node("Story")
	GameEvents.publish(GameEvent.DIALOGUE_REQUESTED, {"npc": "ana", "dialogue": "ana", "player": 0})
	await wait_frames(2)
	await press(0, JOY_BUTTON_A)
	check(story.get_quest_state("rescue") == QuestLog.AVAILABLE, "ainda falta um voto")
	await press(1, JOY_BUTTON_DPAD_DOWN)
	await press(1, JOY_BUTTON_A)
	check(story.get_quest_state("rescue") == QuestLog.AVAILABLE, "o empate não executa efeitos")
	await press(1, JOY_BUTTON_DPAD_UP)
	await press(1, JOY_BUTTON_A)
	check(story.get_quest_state("rescue") == QuestLog.AVAILABLE, "cada um vota novamente")
	await press(0, JOY_BUTTON_A)
	check(story.get_quest_state("rescue") == QuestLog.ACTIVE, "os jogadores decidiram juntos")


func _begin(change := Callable()) -> void:
	if is_instance_valid(_story):
		_story.free()
	_story = Story.new()
	_story.campaign = CampaignFixture.load_changed(change)
	check(_story.campaign != null, "campanha de teste")
	add_child(_story)
	_events.clear()


## Começa a conversa com Ana, pelo jogador 3, com um personagem da classe.
func _start(class_id: String) -> DialogueRunner:
	var sheet := create_sheet("Teste")
	sheet.character_class = CharacterCatalog.find_class(class_id)
	var runner := DialogueRunner.new(_story, _story.campaign.find_dialogue("ana"), "ana", 2, sheet)
	runner.start()
	return runner
