extends TestSuite

var _story: Story
var _events: Array[GameEvent] = []


func _ready() -> void:
	GameEvents.published.connect(func(event: GameEvent) -> void: _events.append(event))


func _exit_tree() -> void:
	CampaignFixture.clear()


func test_flags_change_once() -> void:
	_begin()
	check(not _story.has_flag("has_key"), "começa sem a marca")
	_story.apply([{"set_flag": "has_key"}, {"set_flag": "has_key"}])
	check(_story.has_flag("has_key"), "marca criada")
	_story.apply([{"clear_flag": "has_key"}, {"clear_flag": "has_key"}])
	check(not _story.has_flag("has_key"), "marca apagada")
	_check_events([
		[GameEvent.FLAG_CHANGED, {"flag": "has_key", "value": true}],
		[GameEvent.FLAG_CHANGED, {"flag": "has_key", "value": false}],
	])


func test_exploration_damage_applies_once_after_saving() -> void:
	_begin()
	_story.heroes[0] = create_hero_sheet("warrior")
	_story.heroes[1] = create_hero_sheet("mage")
	var effects := [{"damage": 100, "type": "piercing", "id": "test_hazard"}]
	_story.apply(effects)
	check(_story.get_hero(0).vitality.hit_points == 1, "o efeito deixa o primeiro herói de pé")
	check(_story.get_hero(1).vitality.hit_points == 1, "o efeito atinge o grupo")
	var saved := _story.save()
	var reader := SchemaReader.new()
	reader.read(saved, SaveFormat._STORY, "story")
	check(reader.problems.is_empty(), "o perigo pode ser salvo")
	_story.restore(saved)
	var vitality := _story.get_hero(0).vitality
	vitality.heal(3)
	_story.apply(effects)
	check(vitality.hit_points == 4, "o perigo resolvido não se repete depois de carregar")


func test_quest_goes_from_start_to_end() -> void:
	_begin()
	check(_story.get_quest_state("rescue") == QuestLog.AVAILABLE, "disponível")
	_story.apply([{"start_quest": "rescue"}, {"start_quest": "rescue"}])
	check(_story.get_quest_state("rescue") == QuestLog.ACTIVE, "ativa")
	GameEvents.publish(GameEvent.MAP_ENTERED, {"map": "village", "entry": "start"})
	check(_story.is_objective_done("rescue", "look"), "concluído por evento")
	_story.apply([{"complete_objective": "ask", "of": "rescue"}])
	check(_story.get_quest_state("rescue") == QuestLog.COMPLETED, "opcional não é exigido")
	check(not _story.is_objective_done("rescue", "extra"), "opcional continua pendente")
	check(_story.get_journal() == ["Perguntou.", "Fim."], "diário: %s" % [_story.get_journal()])
	_check_events([
		[GameEvent.QUEST_STARTED, {"quest": "rescue"}],
		[GameEvent.MAP_ENTERED, {"map": "village", "entry": "start"}],
		[GameEvent.SETTING_CHANGED, {"from": "", "to": "road"}],
		[GameEvent.OBJECTIVE_COMPLETED, {"quest": "rescue", "objective": "look"}],
		[GameEvent.SOUNDSCAPE_CHANGED, {
			"setting": "road", "place": "road", "mood": "calm", "period": "morning", "music": "",
			"ambience": "", "transition": "smooth",
		}],
		[GameEvent.OBJECTIVE_COMPLETED, {"quest": "rescue", "objective": "ask"}],
		[GameEvent.JOURNAL_ENTRY_ADDED, {"text": "Perguntou."}],
		[GameEvent.QUEST_COMPLETED, {"quest": "rescue"}],
		[GameEvent.JOURNAL_ENTRY_ADDED, {"text": "Fim."}],
	])

	_story.apply([{"start_quest": "rescue"}, {"fail_quest": "rescue"}])
	check(_story.get_quest_state("rescue") == QuestLog.COMPLETED, "não recomeça nem fracassa")


func test_objectives_respect_their_moment() -> void:
	_begin()
	GameEvents.publish(GameEvent.MAP_ENTERED, {"map": "village", "entry": "start"})
	_story.apply([{"complete_objective": "extra", "of": "rescue"}, {"fail_quest": "rescue"}])
	check(not _story.is_objective_done("rescue", "look"), "missão inativa ignora eventos")
	check(not _story.is_objective_done("rescue", "extra"), "e efeitos")
	check(_story.get_quest_state("rescue") == QuestLog.AVAILABLE, "e não fracassa")

	_story.apply([{"start_quest": "rescue"}, {"complete_objective": "ask", "of": "rescue"}])
	check(not _story.is_objective_done("rescue", "ask"), "espera o objetivo anterior")

	_story.apply([{"fail_quest": "rescue"}])
	GameEvents.publish(GameEvent.MAP_ENTERED, {"map": "village", "entry": "start"})
	check(_story.get_quest_state("rescue") == QuestLog.FAILED, "fracassada")
	check(not _story.is_objective_done("rescue", "look"), "fracassada não avança")


func test_one_event_does_not_complete_a_chain() -> void:
	_begin(func(files: Dictionary) -> void:
		var objectives: Array = files["quests/rescue.json"].objectives
		objectives[1].done_when = {"event": "map_entered"}
	)
	_story.apply([{"start_quest": "rescue"}])
	GameEvents.publish(GameEvent.MAP_ENTERED, {"map": "village", "entry": "start"})
	check(_story.is_objective_done("rescue", "look"), "primeiro concluído")
	check(not _story.is_objective_done("rescue", "ask"), "segundo espera outra chegada")
	GameEvents.publish(GameEvent.MAP_ENTERED, {"map": "village", "entry": "start"})
	check(_story.is_objective_done("rescue", "ask"), "segunda chegada")


func test_conditions() -> void:
	_begin()
	_story.apply([{"set_flag": "has_key"}, {"start_quest": "rescue"}])
	GameEvents.publish(GameEvent.MAP_ENTERED, {"map": "village", "entry": "start"})
	var elf := create_sheet("Elfa")
	elf.race = CharacterCatalog.find_race("elf")
	elf.character_class = CharacterCatalog.find_class("mage")
	var strength := elf.get_attribute(Attributes.STRENGTH)

	# As condições passam pelo leitor, que completa os valores padrão.
	var cases: Dictionary[String, bool] = {
		'[]': true,
		'[{"flag": "has_key"}]': true,
		'[{"flag": "has_key", "is": false}]': false,
		'[{"flag": "other", "is": false}]': true,
		'[{"quest": "rescue", "is": "active"}]': true,
		'[{"quest": "rescue", "is": "inactive"}]': false,
		'[{"objective": "look", "of": "rescue"}]': true,
		'[{"objective": "ask", "of": "rescue"}]': false,
		'[{"objective": "ask", "of": "rescue", "is": false}]': true,
		'[{"race": "elf"}]': true,
		'[{"race": "dwarf"}]': false,
		'[{"class": "mage"}]': true,
		'[{"class": "warrior"}]': false,
		'[{"attribute": "strength", "min": %d}]' % strength: true,
		'[{"attribute": "strength", "min": %d}]' % (strength + 1): false,
		'[{"flag": "has_key"}, {"race": "dwarf"}]': false,
		'[{"any": [{"flag": "other"}, {"race": "elf"}]}]': true,
		'[{"any": [{"flag": "other"}, {"race": "dwarf"}]}]': false,
		'[{"not": {"flag": "has_key"}}]': false,
		'[{"not": {"race": "dwarf"}}]': true,
	}
	for text in cases:
		var conditions := _read_conditions(text)
		check(_story.is_met(conditions, elf) == cases[text], "condição %s" % text)
	check(not _story.is_met(_read_conditions('[{"race": "elf"}]')), "sem ninguém agindo")


func test_requests_are_published() -> void:
	_begin()
	_story.apply([
		{"narrate": "Anoitece.", "title": "", "wait": true, "voice": {}},
		{"travel": {"map": "village", "entry": "start"}},
	])
	_check_events([
		[GameEvent.NARRATION_REQUESTED, {
			"narration": "", "title": "", "text": "Anoitece.", "wait": true, "voice": {}
		}],
		[GameEvent.TRAVEL_REQUESTED, {"map": "village", "entry": "start"}],
	])


func test_state_is_not_shared_between_games() -> void:
	_begin()
	var first := _story
	first.apply([{"set_flag": "has_key"}, {"start_quest": "rescue"}, {"journal": "Nota."}])
	var second := Story.new()
	second.campaign = first.campaign
	add_child(second)
	check(not second.has_flag("has_key"), "marcas")
	check(second.get_quest_state("rescue") == QuestLog.AVAILABLE, "missões")
	check(second.get_journal().is_empty(), "diário")
	second.free()


## Cria a história de uma missão com três objetivos: um por evento, um por efeito e um
## opcional.
func _begin(change := Callable()) -> void:
	var files := CampaignFixture.create_files()
	files["quests/rescue.json"] = {
		"id": "rescue",
		"name": "Resgate",
		"description": "Encontre Téo.",
		"objectives": [
			{
				"id": "look", "text": "Olhe.",
				"done_when": {"event": "map_entered", "map": "village"},
			},
			{
				"id": "ask", "text": "Pergunte.", "after": ["look"],
				"effects": [{"journal": "Perguntou."}],
			},
			{"id": "extra", "text": "Se quiser.", "optional": true},
		],
		"on_complete": [{"journal": "Fim."}],
	}
	files["dialogues/ana.json"].nodes[1].effects = [
		{"complete_objective": "ask", "of": "rescue"},
		{"complete_objective": "extra", "of": "rescue"},
	]
	if change.is_valid():
		change.call(files)
	CampaignFixture.save(files)
	var loader := CampaignLoader.new()
	if is_instance_valid(_story):
		_story.free()
	_story = Story.new()
	_story.campaign = loader.load_from(CampaignFixture.DIRECTORY)
	check(_story.campaign != null, "campanha de teste: %s" % [loader.problems])
	add_child(_story)
	_events.clear()


func _read_conditions(text: String) -> Array:
	var reader := CampaignReader.new()
	var type := {"list_of": CampaignSchema.Type.CONDITION}
	var conditions: Array = reader.read(JSON.parse_string(text), type, "teste")
	check(reader.problems.is_empty(), "%s: %s" % [text, reader.problems])
	return conditions


func _check_events(expected: Array) -> void:
	var received := _events.map(func(event: GameEvent) -> Array: return [event.type, event.data])
	check(received == expected, "eventos: %s" % [received])
