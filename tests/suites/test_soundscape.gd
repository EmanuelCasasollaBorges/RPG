extends TestSuite
## O que a campanha e o mestre podem pedir ao áudio, e o que a história anuncia.

var _story: Story
var _desk: MasterDesk
var _scenes: Array[Dictionary] = []
var _sounds: Array[String] = []


func _ready() -> void:
	GameEvents.published.connect(func(event: GameEvent) -> void:
		if event.type == GameEvent.SOUNDSCAPE_CHANGED:
			_scenes.append(event.data)
		elif event.type == GameEvent.SOUND_REQUESTED:
			_sounds.append(event.data.sound)
	)


func _exit_tree() -> void:
	_clear()


func test_arrival_is_announced_once() -> void:
	_begin()
	check(_scenes.is_empty(), "antes da chegada, nada")
	_enter("village")
	check(_scenes.size() == 1, "uma chegada, um anúncio: %d" % _scenes.size())
	check(_scenes[0] == {
		"setting": "village", "place": "village", "mood": "calm", "period": "morning", "music": "",
		"ambience": "", "transition": "smooth",
	}, "cena: %s" % [_scenes[0]])
	_desk.act([{"journal": "Nota."}, {"set_flag": "a"}, {"mood": "calm"}])
	check(_scenes.size() == 1, "o que não muda a cena não a anuncia")
	_enter("woods")
	check(_scenes.size() == 2 and _scenes[1].setting == "forest", "outro mapa")
	check(AudioManager.music.playlist_id == "forest", "a música o acompanha")


func test_mood_and_hour_change_the_scene() -> void:
	_begin()
	_enter("village")
	_desk.act([{"mood": "triumphant"}])
	check(_scenes[-1].mood == "triumphant" and AudioManager.music.playlist_id == "triumph", "clima")
	_desk.act([{"mood": "calm"}])
	_story.pass_time(12 * Clock.HOUR)
	check(_scenes[-1].period == "night", "hora")
	check(AudioManager.music.playlist_id == "village_night", "música da noite")
	check(AudioManager.ambience.ambience_id == "village_night", "som da noite")


func test_map_choices_follow_the_story() -> void:
	_begin(func(files: Dictionary) -> void:
		files["maps/village.json"].sounds = [
			{"if": [{"flag": "a"}], "music": "sorrow"},
			{"if": [{"time": "night"}], "ambience": "storm"},
			{"music": "castle"},
		]
	)
	_enter("village")
	check(_scenes[-1].music == "castle" and _scenes[-1].ambience.is_empty(), "a opção que vale")
	_desk.act([{"set_flag": "a"}])
	check(_scenes[-1].music == "sorrow", "uma marca muda a música")
	_story.pass_time(14 * Clock.HOUR)
	check(_scenes[-1].ambience == "storm" and _scenes[-1].music == "sorrow", "cada uma por si")


func test_requests_last_until_the_map_changes() -> void:
	_begin()
	_enter("village")
	_desk.act([{"music": "silence", "transition": "slow"}, {"ambience": "rain"}])
	check(_scenes[-2].music == "silence" and _scenes[-2].transition == "slow", "silêncio dramático")
	check(_scenes[-1].ambience == "rain" and _scenes[-1].transition == "smooth", "chuva")
	check(AudioManager.music.playlist_id.is_empty(), "nada toca")
	check(AudioManager.ambience.ambience_id == "rain", "só a chuva")
	_desk.act([{"mood": "sad"}])
	check(_scenes[-1].music == "silence", "o pedido vale mais do que o clima")
	_desk.act([{"music": "scene"}])
	check(_scenes[-1].music.is_empty() and AudioManager.music.playlist_id == "sorrow", "volta à cena")
	_enter("woods")
	check(_scenes[-1].ambience.is_empty(), "a chuva ficou para trás")


func test_battles_have_their_own_music_in_the_same_place() -> void:
	_begin(func(files: Dictionary) -> void:
		files["encounters/wolves.json"].music = "battle_boss"
	)
	_enter("village")
	_desk.act([{"ambience": "rain"}])
	check(_story.request_encounter("wolves"), "começa")
	GameEvents.publish(GameEvent.BATTLE_STARTED, {"encounter": "wolves", "enemies": ["Lobo"]})
	var scene := _scenes[-1]
	check(scene.setting == "battle" and scene.place == "village", "luta na vila")
	check(scene.music == "battle_boss" and scene.ambience == "rain", "música da luta, chuva do lugar")
	check(AudioManager.music.playlist_id == "battle_boss", "toca a do encontro")
	GameEvents.publish(
		GameEvent.BATTLE_ENDED, {"encounter": "wolves", "outcome": "retreat", "rounds": 1}
	)
	_story.close_encounter("fled")
	check(AudioManager.music.playlist_id == "village_day", "depois, a da vila")


func test_master_asks_through_the_desk() -> void:
	_begin()
	_enter("village")
	check(_desk.act([
		{"music": "mystery"}, {"ambience": "storm", "transition": "cut"}, {"sound": "far_thunder"},
	]).is_empty(), "o mestre pode")
	check(_scenes[-1].music == "mystery" and _scenes[-1].ambience == "storm", "e é ouvido")
	check(_sounds == ["far_thunder"], "efeito pedido")
	var snapshot := _desk.get_snapshot()
	check(snapshot.soundscape.music == "mystery", "e sabe o que está tocando")
	for effects: Array in [
		[{"music": "nothing"}], [{"ambience": "nothing"}], [{"sound": "nothing"}],
		[{"sound": "res://file.wav"}], [{"music": "mystery", "transition": "jump"}],
	]:
		check(not _desk.act(effects).is_empty(), "recusado: %s" % [effects])


func test_campaign_mistakes_are_explained() -> void:
	var cases := [
		[func(files: Dictionary) -> void: files["maps/village.json"].sounds = [{"music": "loud"}],
			"'loud' não existe em data/audio/playlists"],
		[func(files: Dictionary) -> void: files["maps/village.json"].sounds = [{"ambience": "sea"}],
			"'sea' não existe em data/audio/ambiences"],
		[func(files: Dictionary) -> void: files["encounters/wolves.json"].music = "loud",
			"'loud' não existe em data/audio/playlists"],
		[func(files: Dictionary) -> void: files["narrations/all.json"][0].effects = [{"sound": "boo"}],
			"'boo' não existe em data/audio/sounds"],
		[func(files: Dictionary) -> void:
			files["maps/village.json"].sounds = [{"if": [{"class": "mage"}], "music": "camp"}],
			"não podem citar um personagem"],
	]
	for case: Array in cases:
		var files := _create_files(case[0])
		CampaignFixture.save(files)
		var loader := CampaignLoader.new()
		check(loader.load_from(CampaignFixture.DIRECTORY) == null, "recusada: %s" % case[1])
		check(case[1] in "\n".join(loader.problems), "%s em %s" % [case[1], loader.problems])


func test_requests_are_saved_and_old_saves_still_open() -> void:
	_begin()
	_enter("village")
	_desk.act([{"music": "mystery"}])
	var saved := _story.save_for_later()
	check(saved.soundscape == {"music": "mystery"}, "no salvamento")
	_desk.act([{"music": "scene"}])
	check(_scenes[-1].music.is_empty(), "sem pedido")
	_story.restore(saved)
	GameEvents.publish(GameEvent.CHECKPOINT_RESTORED, {"encounter": "wolves"})
	check(_scenes[-1].music == "mystery", "de volta ao que tocava")

	var reader := SchemaReader.new()
	var old: Dictionary = JSON.parse_string(JSON.stringify(saved))
	old.erase("soundscape")
	var read: Dictionary = reader.read(old, SaveFormat._STORY, "história")
	check(reader.problems.is_empty() and read.soundscape == {}, "sem o campo: %s" % [reader.problems])


func test_demo_campaign_has_a_sound_for_each_place() -> void:
	_begin_at("res://campaigns/missing_villager")
	var day := {
		"village": ["village_day", "village_day"], "house": ["sorrow", "indoors"],
		"shop": ["village_day", "indoors"], "smithy": ["village_day", "indoors"],
		"tavern": ["tavern", "tavern"], "forest": ["forest", "forest_day"],
		"cave": ["cave", "cave"],
	}
	check(_story.campaign.maps.size() == day.size(), "todos os mapas")
	for map_id: String in day:
		_enter(map_id)
		check([AudioManager.music.playlist_id, AudioManager.ambience.ambience_id] == day[map_id], map_id)
	_story.pass_time(14 * Clock.HOUR)
	var night := {"village": "village_night", "forest": "mystery", "tavern": "tavern", "cave": "cave"}
	for map_id: String in night:
		_enter(map_id)
		check(AudioManager.music.playlist_id == night[map_id], "%s à noite" % map_id)
	for encounter_id: String in _story.campaign.encounters:
		var music: String = _story.campaign.encounters[encounter_id].music
		var expected: String = {
			"hall_watch": "battle_important", "toll_gang": "battle_boss"
		}.get(encounter_id, "")
		check(music == expected, "%s toca '%s'" % [encounter_id, music])


func _create_files(change := Callable()) -> Dictionary:
	var files := CampaignFixture.create_files()
	files["maps/village.json"].setting = "village"
	files["maps/woods.json"] = {"id": "woods", "name": "Mata", "scene": "forest", "setting": "forest"}
	files["campaign.json"].clock = {"start": 8}
	files["dialogues/ana.json"].nodes[1].effects = [
		{"set_flag": "a"}, {"travel": {"map": "woods", "entry": "village"}},
	]
	if change.is_valid():
		change.call(files)
	return files


func _begin(change := Callable()) -> void:
	_clear()
	CampaignFixture.save(_create_files(change))
	_begin_at(CampaignFixture.DIRECTORY)


func _begin_at(directory: String) -> void:
	_clear()
	var loader := CampaignLoader.new()
	_story = Story.new()
	_story.campaign = loader.load_from(directory)
	check(_story.campaign != null, "campanha de teste: %s" % [loader.problems])
	add_child(_story)
	_desk = MasterDesk.new(_story)
	_scenes.clear()
	_sounds.clear()


func _enter(map_id: String) -> void:
	GameEvents.publish(GameEvent.MAP_ENTERED, {"map": map_id, "entry": "start"})


func _clear() -> void:
	if is_instance_valid(_story):
		_story.free()
