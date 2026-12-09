extends TestSuite
## Mapa da região: lugares descobertos aos poucos, estradas, viagens que passam o tempo, o que acontece
## no caminho, marcas das missões, gravação e a janela.

const _FIELD := {
	"style": "outdoor",
	"rows": [
		"TTTTTTTTTTTT", "T..........T", "T..........T", "T..........T", "T..........T", "TTTTTTTTTTTT",
	],
	"entries": {"west": {"at": [2, 2]}, "east": {"at": [9, 2]}},
	"spots": {"middle": [5, 3], "corner": [3, 4]},
}
const _CAVE := {
	"style": "cave",
	"rows": ["########", "#......#", "#......#", "#......#", "########"],
	"entries": {"mouth": {"at": [3, 2]}},
	"spots": {"pool": [5, 2]},
}
const _HALL := {
	"style": "interior",
	"rows": ["##########", "##########", "#........#", "#........#", "#........#", "##########"],
	"entries": {"door": {"at": [4, 3]}},
	"spots": {"altar": [6, 3]},
}


func test_a_campaign_can_draw_its_region() -> void:
	var campaign := CampaignFixture.load_changed(_use_region)
	check(campaign != null, "a campanha abre")
	if campaign == null:
		return
	check(campaign.region.name == "Vale de Teste", "com o nome do mapa")
	check(campaign.places.size() == 4 and campaign.roads.size() == 3, "lugares e estradas")
	check(campaign.region.features.size() == 3, "e desenhos")


func test_mistakes_in_the_region_are_refused() -> void:
	var cases := {
		"lugar 'nowhere'": func(files: Dictionary) -> void: files["roads/all.json"][0].to = "nowhere",
		"não tem 'map'": func(files: Dictionary) -> void: files["roads/all.json"][0].to = "stones",
		"já é do lugar": func(files: Dictionary) -> void: files["places/all.json"][1].inside = ["village"],
		"fora do mapa da região": func(files: Dictionary) -> void:
			files["places/all.json"][0].at = [95, 60],
		"repete a estrada": func(files: Dictionary) -> void:
			files["roads/all.json"].append({"id": "again", "from": "grotto", "to": "town", "hours": 1}),
		"falta 'region'": func(files: Dictionary) -> void: files["campaign.json"].erase("region"),
		"não existe 'swamp' em places": func(files: Dictionary) -> void:
			files["quests/rescue.json"].objectives[0].place = "swamp",
		"vêm juntos": func(files: Dictionary) -> void: files["places/all.json"][1].erase("entry"),
		"já existe na estrada": func(files: Dictionary) -> void:
			files["roads/all.json"][1].events = [{"id": "found_coin", "effects": [{"journal": "Outra."}]}],
	}
	for expected: String in cases:
		var files := CampaignFixture.create_files()
		_use_region(files)
		cases[expected].call(files)
		CampaignFixture.save(files)
		var loader := CampaignLoader.new()
		loader.load_from(CampaignFixture.DIRECTORY)
		var text := "\n".join(loader.problems)
		check(expected in text, "recusa '%s': %s" % [expected, text])


## Um lugar só aparece depois de visitado ou quando a campanha conta dele; uma estrada, quando os dois
## lados forem conhecidos.
func test_places_appear_only_when_discovered() -> void:
	var story := _create_story()
	var atlas := story.atlas
	check(atlas.has_region(), "há mapa da região")
	check(atlas.get_current_place() == "town", "o grupo está na vila")
	check(atlas.is_visited("town"), "e a conhece")
	check(atlas.list_known_places() == (["town", "stones"] as Array[String]), "e as pedras, desde o começo")
	check(atlas.list_known_roads().is_empty(), "nenhuma estrada leva a um lugar conhecido")
	story.apply([{"set_flag": "heard_of_grotto"}])
	check(atlas.is_known("grotto") and not atlas.is_visited("grotto"), "ouviu falar da gruta")
	check(atlas.list_known_roads() == (["trail"] as Array[String]), "e a trilha aparece")
	story.apply([{"set_flag": "heard_of_keep"}])
	check(atlas.list_known_roads() == (["trail", "pass"] as Array[String]), "o atalho ainda é segredo")
	story.apply([{"set_flag": "knows_shortcut"}])
	check(atlas.list_known_roads().size() == 3, "até alguém contar dele")
	story.free()


func test_travel_takes_the_shortest_known_road_and_passes_time() -> void:
	var story := _create_story()
	var atlas := story.atlas
	story.apply([{"set_flag": "heard_of_grotto"}, {"set_flag": "heard_of_keep"}])
	var route := atlas.find_route("town", "keep")
	check(route.roads == ["trail", "pass"], "pela gruta: %s" % [route.get("roads")])
	check(route.hours == 5, "cinco horas")
	story.apply([{"set_flag": "knows_shortcut"}])
	check(atlas.find_route("town", "keep").hours == 5, "o atalho de oito horas não compensa")
	check(atlas.find_travel_problem("town") == "O grupo já está aqui.", "não viaja para onde está")
	check(not atlas.find_travel_problem("stones").is_empty(), "nem para onde não há mapa")
	var travels: Array[Dictionary] = []
	var listen := func(event: GameEvent) -> void:
		if event.type == GameEvent.TRAVEL_REQUESTED:
			travels.append(event.data)
	GameEvents.published.connect(listen)
	var before := story.clock.now
	var result := atlas.travel("keep")
	GameEvents.published.disconnect(listen)
	check(result.arrived and result.hours == 5, "chega em cinco horas")
	check(story.clock.now - before == 5 * Clock.HOUR, "e o relógio anda")
	check(travels == [{"map": "hall", "entry": "door"}], "pela entrada do lugar: %s" % [travels])
	check(result.event == "found_coin" and atlas.has_happened("found_coin"), "algo acontece no caminho")
	check("Acharam uma moeda na trilha." in story.get_journal(), "e fica no diário")
	story.free()


## Cada acontecimento vem uma vez só, e um que leva a outro mapa interrompe a viagem.
func test_a_road_event_can_stop_the_journey() -> void:
	var story := _create_story()
	var atlas := story.atlas
	story.apply([{"set_flag": "heard_of_grotto"}, {"set_flag": "angry_wolves"}])
	var result := atlas.travel("grotto")
	check(not result.arrived and result.event == "wolf_tracks", "os rastros desviam o grupo")
	story.current_map = "village"
	result = atlas.travel("grotto")
	check(result.arrived and result.event == "found_coin", "na volta, o outro acontecimento")
	story.current_map = "village"
	result = atlas.travel("grotto")
	check(result.arrived and result.event.is_empty(), "e depois, nada se repete")
	story.free()


func test_objectives_mark_places() -> void:
	var story := _create_story()
	story.apply([{"set_flag": "heard_of_grotto"}, {"start_quest": "rescue"}])
	check(RegionWindow.list_marked_places(story) == (["grotto"] as Array[String]), "a missão marca a gruta")
	var route := story.atlas.find_route("town", "grotto")
	var text := RegionWindow.describe_route(story, route)
	check("3 horas" in text and "Trilha da Gruta" in text and "Chegada" in text, text)
	story.free()


func test_region_state_survives_a_save() -> void:
	var story := _create_story()
	story.apply([{"set_flag": "heard_of_grotto"}])
	story.atlas.travel("grotto")
	story.current_map = "cave"
	story.atlas.note_map("cave")
	var saved := story.save()
	var reader := SchemaReader.new()
	reader.read(saved, SaveFormat._STORY, "story")
	check(reader.problems.is_empty(), "o retrato confere: %s" % [reader.problems])
	var other := _create_story()
	other.restore(saved)
	check(other.atlas.is_visited("grotto") and other.atlas.has_happened("found_coin"), "lembra de tudo")
	saved.erase("atlas")
	saved.map = "village"
	other.restore(saved)
	check(other.atlas.is_visited("town") and not other.atlas.is_visited("grotto"), "um retrato antigo conhece onde está")
	story.free()
	other.free()


## A análise de alcance conhece as viagens: a gruta só tem estrada, e a missão continua possível.
func test_the_reach_analysis_follows_roads() -> void:
	var needs_grotto := func(files: Dictionary) -> void:
		_use_region(files)
		files["quests/rescue.json"].objectives.append({
			"id": "enter", "text": "Entre na gruta.", "done_when": {"event": "map_entered", "map": "cave"},
		})
	var campaign := CampaignFixture.load_changed(needs_grotto)
	check(CampaignReach.new(campaign._definition, [])._has_completed("rescue"), "pela estrada, dá")
	var without_road := func(files: Dictionary) -> void:
		needs_grotto.call(files)
		files["roads/all.json"] = files["roads/all.json"].filter(func(road: Dictionary) -> bool:
			return road.to != "grotto" and road.from != "grotto"
		)
	campaign = CampaignFixture.load_changed(without_road)
	check(not CampaignReach.new(campaign._definition, [])._has_completed("rescue"), "sem estrada, não")


func test_the_window_shows_the_region_and_travels() -> void:
	var world := await open_fixture([0, 1], _use_region)
	var story: Story = world.get_node("Story")
	story.apply([{"set_flag": "heard_of_grotto"}])
	await wait_frames(2)
	press_key(KEY_M)
	await wait_frames(2)
	var window: RegionWindow = world.find_child("RegionWindow", true, false)
	check(window.visible, "o M abre o mapa")
	check(window.get_selected() == "town", "começa onde o grupo está")
	press_key(KEY_RIGHT)
	await wait_frames(1)
	check(window.get_selected() == "grotto", "a seta escolhe a gruta: %s" % window.get_selected())
	press_key(KEY_ENTER)
	await wait_frames(1)
	check(window.visible, "pede confirmação")
	press_key(KEY_ENTER)
	for _frame in 240:
		if story.current_map == "cave" and not world.get("_is_travelling"):
			break
		await wait_frames(1)
	check(not window.visible, "a janela fecha")
	check(story.current_map == "cave", "e o grupo chega à gruta")


func _create_story() -> Story:
	var story := Story.new()
	story.campaign = CampaignFixture.load_changed(_use_region)
	story.heroes = {0: create_hero_sheet("warrior")}
	story.current_map = "village"
	add_child(story)
	story.atlas.note_map("village")
	return story


func _use_region(files: Dictionary) -> void:
	files["layouts/field.json"] = _FIELD.duplicate(true)
	files["layouts/cave.json"] = _CAVE.duplicate(true)
	files["layouts/hall.json"] = _HALL.duplicate(true)
	files["maps/village.json"] = {
		"id": "village", "name": "Vila", "layout": "layouts/field.json",
		"entities": [
			{"kind": "npc", "spot": "middle", "npc": "ana"},
			{
				"kind": "chest", "spot": "corner", "id": "box", "name": "Baú", "pages": ["Notícias."],
				"effects": [
					{"set_flag": "heard_of_grotto"}, {"set_flag": "heard_of_keep"},
					{"set_flag": "knows_shortcut"}, {"set_flag": "angry_wolves"},
				],
			},
		],
	}
	files["maps/cave.json"] = {"id": "cave", "name": "Gruta", "layout": "layouts/cave.json", "setting": "cave"}
	files["maps/hall.json"] = {"id": "hall", "name": "Salão", "layout": "layouts/hall.json", "setting": "castle"}
	files["campaign.json"].start = {"map": "village", "entry": "west"}
	files["campaign.json"].region = {
		"name": "Vale de Teste",
		"features": [
			{"kind": "forest", "points": [[20, 10], [40, 8], [44, 24], [24, 26]], "name": "Mata"},
			{"kind": "river", "points": [[50, 0], [52, 20], [48, 53]]},
			{"kind": "mountains", "points": [[70, 30], [74, 32], [78, 30]]},
		],
	}
	files["places/all.json"] = [
		{"id": "town", "name": "Vila", "kind": "village", "at": [20, 30], "map": "village", "entry": "west", "known_if": []},
		{
			"id": "grotto", "name": "Gruta", "kind": "cave", "at": [40, 30], "map": "cave", "entry": "mouth",
			"known_if": [{"flag": "heard_of_grotto"}],
		},
		{
			"id": "keep", "name": "Fortim", "kind": "castle", "at": [60, 20], "map": "hall", "entry": "door",
			"known_if": [{"flag": "heard_of_keep"}],
		},
		{"id": "stones", "name": "Pedras", "kind": "landmark", "at": [80, 40], "known_if": []},
	]
	files["roads/all.json"] = [
		{
			"id": "trail", "from": "town", "to": "grotto", "hours": 3, "name": "Trilha da Gruta",
			"events": [
				{
					"id": "wolf_tracks", "if": [{"flag": "angry_wolves"}],
					"effects": [{"travel": {"map": "hall", "entry": "door"}}],
				},
				{"id": "found_coin", "effects": [{"journal": "Acharam uma moeda na trilha."}]},
			],
		},
		{"id": "pass", "from": "grotto", "to": "keep", "hours": 2, "points": [[50, 26]]},
		{
			"id": "shortcut", "from": "town", "to": "keep", "hours": 8,
			"known_if": [{"flag": "knows_shortcut"}],
		},
	]
	files["quests/rescue.json"].objectives[0]["place"] = "grotto"
	for path: String in files:
		if path.begins_with("encounters/") or path.begins_with("camps/"):
			files[path] = null
