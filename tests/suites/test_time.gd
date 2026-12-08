extends TestSuite
## O relógio da aventura: partes do dia, condições, luz ao ar livre e ambientes.

var _events: Array[GameEvent] = []
var _story: Story


func _ready() -> void:
	GameEvents.published.connect(func(event: GameEvent) -> void: _events.append(event))


func _exit_tree() -> void:
	CampaignFixture.clear()


func test_periods_follow_the_hours() -> void:
	var clock := Clock.new()
	var periods := {
		0: "night", 5 * 60 + 59: "night", 6 * 60: "morning", 12 * 60: "afternoon",
		17 * 60: "dusk", 19 * 60 + 59: "dusk", 20 * 60: "night", 24 * 60 - 1: "night",
	}
	for minute: int in periods:
		clock.now = minute
		check(clock.get_period() == periods[minute], "%d é %s" % [minute, clock.get_period()])
	clock.now = 2 * Clock.DAY + 21 * 60 + 5
	check(clock.get_day() == 3 and clock.get_time_of_day() == 21 * 60 + 5, "terceiro dia")
	check(clock.get_minutes_to_next() == 8 * 60 + 55, "até o amanhecer")
	check(TimeTexts.get_moment(clock) == "Dia 3, noite, 21h05", TimeTexts.get_moment(clock))
	clock.now = 8 * 60
	check(clock.get_minutes_to_next() == 4 * 60, "até a tarde")
	check(TimeTexts.get_duration(570) == "9 horas e 30 minutos", "por extenso")


func test_story_announces_each_period_once() -> void:
	var story := _create_story({"start": 11})
	_events.clear()
	story.pass_time(30)
	check(_events.is_empty(), "ainda de manhã")
	story.pass_time(31)
	story.pass_time(60)
	check(_list_periods() == [["afternoon", 1]], "a tarde: %s" % [_list_periods()])
	check(story.is_met([{"time": "afternoon", "is": true}]), "condição")
	check(story.is_met([{"time": "night", "is": false}]), "condição negada")
	check(not story.is_met([{"day": 2}]), "ainda é o primeiro dia")
	# Uma noite inteira de uma vez só conta onde termina.
	story.pass_time(17 * 60)
	check(_list_periods() == [["afternoon", 1], ["morning", 2]], "a manhã: %s" % [_list_periods()])
	check(story.is_met([{"day": 2}]) and story.is_met([{"day": 1}]), "e o segundo dia")
	check(story.get_snapshot().time == {"day": 2, "minute": 6 * 60 + 1, "period": "morning"}, "retrato")


func test_checkpoint_keeps_the_hour() -> void:
	var story := _create_story({"start": 19})
	var saved := story.save()
	story.pass_time(120)
	story.restore(saved)
	check(story.clock.get_time_of_day() == 19 * 60, "volta à hora do retrato")


func test_campaign_checks_the_time() -> void:
	var problems := {
		'{"start": 24}': "start", '{"pace": -1}': "pace", '{"hour": 3}': "hour",
	}
	for text: String in problems:
		CampaignFixture.load_changed(func(files: Dictionary) -> void:
			files["campaign.json"].clock = JSON.parse_string(text)
		)
		var loader := CampaignLoader.new()
		loader.load_from(CampaignFixture.DIRECTORY)
		check(
			loader.problems.size() == 1 and problems[text] in loader.problems[0],
			"%s: %s" % [text, loader.problems]
		)
	var campaign := CampaignFixture.load_changed(func(files: Dictionary) -> void:
		files["maps/village.json"].entities[0]["if"] = [{"time": "noon"}]
	)
	check(campaign == null, "parte do dia que não existe")
	campaign = CampaignFixture.load_changed(func(files: Dictionary) -> void:
		files["narrations/all.json"][0].when = {"event": "period_changed", "period": "noon"}
	)
	check(campaign == null, "nem em um evento")


func test_time_passes_only_while_exploring() -> void:
	var world := await open_fixture([0], func(files: Dictionary) -> void:
		files["campaign.json"].clock = {"start": 10, "pace": 600}
	)
	var story: Story = world.get_node("Story")
	var start := story.clock.now
	await wait_frames(60)
	var passed := story.clock.now - start
	check(passed >= 8 and passed <= 12, "dez minutos por segundo, e não %d" % passed)

	GameEvents.publish(GameEvent.JOURNAL_REQUESTED)
	await wait_frames(2)
	var label: Label = world.get_node("AdventureUi/JournalWindow").get_node("%TimeLabel")
	check(label.text.begins_with("Dia 1, manhã, 10h"), "no diário: %s" % label.text)
	start = story.clock.now
	await wait_frames(60)
	check(story.clock.now == start, "o diário aberto para o relógio")


func test_time_stands_still_without_a_clock() -> void:
	var world := await open_fixture([0])
	var story: Story = world.get_node("Story")
	var start := story.clock.now
	var light: MapLight = world.get_node("Map/Light")
	var color := light.color
	await wait_frames(40)
	check(story.clock.now == start, "ninguém pediu para contar o tempo")
	story.pass_time(14 * 60)
	await wait_frames(2)
	check(light.color == color and not light.is_dark(), "e a luz é sempre a da cena")


func test_light_follows_the_hour_outdoors() -> void:
	var world := await open_fixture([0], func(files: Dictionary) -> void:
		files["campaign.json"].clock = {"start": 10, "pace": 0}
	)
	var story: Story = world.get_node("Story")
	var map: GameMap = world.get_node("Map")
	var light: MapLight = map.get_node("Light")
	var day := light.color
	check(not map.is_dark() and light.clouds.visible, "de dia")
	story.pass_time(8 * 60)
	check(light.color != day and not map.is_dark() and light.color.b < day.b, "entardece")
	story.pass_time(3 * 60)
	await wait_frames(2)
	check(map.is_dark() and not light.clouds.visible and light.fireflies.emitting, "anoitece")
	check(get_characters(world)[0].has_node("Torch"), "e cada herói leva uma luz")
	var lamps := get_tree().get_nodes_in_group("lamps").filter(map.is_ancestor_of)
	check(lamps.all(func(lamp: Lamp) -> bool: return lamp.enabled), "com as janelas acesas")
	story.pass_time(12 * 60)
	await wait_frames(2)
	check(light.color == day and not map.is_dark(), "e amanhece")


func test_light_stays_indoors() -> void:
	var map: GameMap = load("res://src/world/maps/tavern.tscn").instantiate()
	add_child(map)
	var light: MapLight = map.get_node("Light")
	var color := light.color
	map.follow_time(23 * 60)
	check(light.color == color, "a taverna não muda")
	map.free()


## Cada minuto muda a luz só um pouco.
func test_sky_never_jumps() -> void:
	var map: GameMap = load("res://src/world/maps/village.tscn").instantiate()
	add_child(map)
	var light: MapLight = map.get_node("Light")
	map.follow_time(0)
	var previous := light.color
	var biggest := 0.0
	for minute in range(5, Clock.DAY, 5):
		map.follow_time(minute)
		biggest = maxf(biggest, absf(light.color.get_luminance() - previous.get_luminance()))
		previous = light.color
	check(biggest < 0.05, "maior passo em cinco minutos: %.3f" % biggest)
	map.free()


func test_setting_follows_the_scene() -> void:
	var story := _create_story({}, "tavern")
	GameEvents.publish(GameEvent.MAP_ENTERED, {"map": "village", "entry": "start"})
	GameEvents.publish(GameEvent.BATTLE_STARTED, {"encounter": "wolves", "enemies": []})
	GameEvents.publish(GameEvent.BATTLE_ENDED, {
		"encounter": "wolves", "outcome": "victory", "rounds": 1
	})
	var changes := _events.filter(
		func(event: GameEvent) -> bool: return event.type == GameEvent.SETTING_CHANGED
	).map(func(event: GameEvent) -> Array: return [event.data.from, event.data.to])
	check(changes == [["", "tavern"], ["tavern", "battle"], ["battle", "tavern"]], str(changes))
	check(story.setting == "tavern" and story.get_snapshot().setting == "tavern", "e no retrato")


func _list_periods() -> Array:
	return _events.filter(
		func(event: GameEvent) -> bool: return event.type == GameEvent.PERIOD_CHANGED
	).map(func(event: GameEvent) -> Array: return [event.data.period, event.data.day])


func _create_story(clock: Dictionary, setting := "road") -> Story:
	if is_instance_valid(_story):
		_story.free()
	_events.clear()
	var story := Story.new()
	_story = story
	story.campaign = CampaignFixture.load_changed(func(files: Dictionary) -> void:
		files["campaign.json"].clock = clock
		files["maps/village.json"].setting = setting
	)
	story.heroes[0] = create_sheet("Ana")
	add_child(story)
	return story
