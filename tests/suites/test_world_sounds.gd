extends TestSuite
## O que se ouve do mapa e da luta, e se cada coisa diz um som que existe.

const _DEMO_DIRECTORY := "res://campaigns/missing_villager"
const _MAPS_DIRECTORY := "res://src/world/maps"
const _SPELL_MOMENTS: Array[String] = ["cast", "fly", "impact", "area"]

var _world: World
var _story: Story
var _played: Array[String] = []


func _ready() -> void:
	AudioManager.sounds.played.connect(_on_played)


func _exit_tree() -> void:
	BattleStage.is_instant = false
	BattleStage.is_automatic = false
	NextAdventure.campaign_directory = _DEMO_DIRECTORY
	CampaignFixture.clear()


func test_every_thing_names_sounds_that_exist() -> void:
	for spell: Spell in SpellCatalog.get_all():
		var set_id := "spell_%s" % spell.look.sound
		check(AudioLibrary.has_set(set_id), "%s: família %s" % [spell.id, set_id])
		check(_has_any(set_id, _SPELL_MOMENTS), "%s se ouve" % spell.id)
	for creature_id: String in CreatureCatalog.get_ids():
		var creature := CreatureCatalog.find(creature_id)
		for moment: String in ["attack", "hurt", "death"]:
			check(
				not AudioLibrary.find_in_set(creature.sounds, moment).is_empty(),
				"%s: %s" % [creature_id, moment]
			)
		for attack: Dictionary in creature.attacks:
			check(_has_any("weapon_%s" % attack.art, ["hit"]), "%s: %s" % [creature_id, attack.id])
	for item_id in ItemCatalog.get_ids():
		var item := ItemCatalog.find(item_id)
		var set_id := WorldSounds.get_item_set(item)
		if item.is_equipment():
			check(_has_any(set_id, ["wear"]), "%s: vestir" % item_id)
		if not item.use.is_empty() or item.light > 0:
			check(_has_any(set_id, ["use"]), "%s: usar" % item_id)
		if not item.weapon.is_empty():
			check(_has_any("weapon_%s" % item.weapon.art, ["hit"]), "%s: golpe" % item_id)


func test_every_floor_has_a_step() -> void:
	for file_name in DirAccess.get_files_at(_MAPS_DIRECTORY):
		if not file_name.ends_with(".tscn"):
			continue
		var map: GameMap = load(_MAPS_DIRECTORY.path_join(file_name)).instantiate()
		add_child(map)
		for marker: Marker2D in map.find_children("*", "Marker2D", true, false):
			var surface := map.get_surface(marker.global_position)
			check(
				_has_any("surface_%s" % surface, ["step"]),
				"%s: %s pisa em '%s'" % [file_name, marker.get_path(), surface]
			)
		map.free()
	var village: GameMap = load(_MAPS_DIRECTORY.path_join("village.tscn")).instantiate()
	add_child(village)
	var bridge: TileMapLayer = village.find_child("Bridge")
	var plank := bridge.to_global(bridge.map_to_local(bridge.get_used_cells()[2]))
	check(village.get_surface(plank) == "wood", "a ponte é de madeira")
	check(village.get_surface(Vector2(-900, -900)) == "", "fora do mapa, nada")
	village.free()


func test_steps_follow_the_walk() -> void:
	await _open([0])
	await wait_frames(20)
	check(_count("step_") == 0, "parado, silêncio")
	tilt(0, Vector2.DOWN)
	await wait_frames(60)
	tilt(0, Vector2.ZERO)
	await wait_frames(4)
	var steps := _count("step_")
	check(steps >= 3 and steps <= 6, "um por pisada, em um segundo: %d" % steps)
	await wait_frames(30)
	check(_count("step_") == steps, "parou de andar, parou o som")
	_story.get_tree().paused = true
	await wait_frames(20)
	check(_count("step_") == steps, "e nada na pausa")


func test_objects_sound_like_what_they_are() -> void:
	await _open([0])
	_story.use_object("box", 0, _story.heroes[0])
	check("chest_open" in _played, "o baú abre: %s" % [_played])
	for kind: String in CampaignSchema.OBJECT_STATES:
		# Uma saída não faz som parada: ele vem da viagem.
		if kind == "exit":
			continue
		var set_id := WorldSounds.get_object_set({"kind": kind, "look": "unknown"})
		check(AudioLibrary.has_set(set_id), "%s tem família" % kind)
	check(
		WorldSounds.get_object_set({"kind": "door", "look": "grate"}) == "object_door_grate",
		"uma grade tem a dela"
	)


func test_items_sound_like_what_they_are() -> void:
	await _open([0])
	var pack := _story.goods.get_bag(0)
	hurt(_story.get_hero(0).vitality, 2)
	_story.goods.use(0, pack.find("healing_potion"), "healing_potion", 0, _story.dice)
	check("potion" in _played, "a poção: %s" % [_played])
	_story.apply([{"reward": {"text": "", "gold": 5, "experience": 0, "items": []}, "id": "r"}])
	check("coins" in _played, "as moedas")


func test_fires_are_heard_only_while_lit() -> void:
	var look: Node2D = load("res://src/world/entities/looks/campfire.tscn").instantiate()
	add_child(look)
	var source: SoundSource = look.get_node("Lamp/Sound")
	look.get_node("Lamp").hide()
	check(source.get_level(source.global_position) == 0.0, "apagada, não se ouve")
	look.get_node("Lamp").show()
	check(source.get_level(source.global_position) == 1.0, "acesa, sim")
	look.free()


func test_battle_plays_what_the_rules_decided() -> void:
	await _open([0, 1])
	BattleStage.is_instant = false
	BattleStage.is_automatic = true
	_story.dice.source = DiceSource.from_seed(7)
	_story.request_encounter("wolves")
	var summary: BattleSummary = _world.get_node("EncounterKeeper").get_summary()
	var facts: Array[GameEvent] = []
	var listen := func(event: GameEvent) -> void: facts.append(event)
	GameEvents.published.connect(listen)
	for _frame in 12000:
		if summary.visible:
			break
		await wait_frames(1)
	GameEvents.published.disconnect(listen)
	check(summary.visible, "a luta acaba")
	for sound: String in ["wolf_alert", "wolf_attack", "wolf_death", "body_fall", "die_quick"]:
		check(sound in _played, "ouviu-se %s" % sound)
	var hits := facts.filter(func(event: GameEvent) -> bool:
		return event.type == GameEvent.BATTLE_ATTACKED and event.data.hits
	).size()
	var heard := _count("blade_hit") + _count("axe_hit") + _count("blunt_hit") + _count("fists") \
			+ _count("arrow_hit")
	check(heard > 0 and heard <= hits, "%d golpes certeiros, %d ouvidos" % [hits, heard])
	check(AudioManager.sounds.get_voice_count() <= SoundPlayer.MAX_VOICES, "dentro do limite")


func test_a_miss_says_what_stopped_it() -> void:
	var sheet := create_hero_sheet("warrior")
	var hero := Combatant.from_hero(0, sheet, Vitality.new("Teste", 12), Inventory.new())
	var fact := {"hits": true, "armor_class": 16, "roll": {"total": 18}}
	check(BattleSounds.get_result(hero, fact) == "hit", "acertou")
	fact.hits = false
	fact.roll.total = 14
	var has_shield := sheet.equipment.has_shield()
	check(BattleSounds.get_result(hero, fact) == ("block" if has_shield else "deflect"), "por pouco")
	fact.roll.total = 12
	check(BattleSounds.get_result(hero, fact) == "deflect", "a armadura segura")
	fact.roll.total = 5
	check(BattleSounds.get_result(hero, fact) == "", "longe, só o ar")
	var wolf := Combatant.from_creature("wolf")
	fact.roll.total = 15
	check(BattleSounds.get_result(wolf, fact) == "", "um lobo não tem armadura")
	check(BattleSounds.get_weapon_set({"art": "", "is_ranged": true}) == "weapon_flask", "frasco")
	check(BattleSounds.get_weapon_set({"art": "axe", "is_ranged": false}) == "weapon_axe", "machado")


## Um NPC pode entrar na luta no lugar de qualquer criatura.
func test_every_creature_attack_can_be_drawn_on_a_person() -> void:
	var visual: CharacterVisual = load("res://src/characters/character_visual.tscn").instantiate()
	add_child(visual)
	visual.display(create_sheet("Vado"))
	for creature_id: String in CreatureCatalog.get_ids():
		for attack: Dictionary in CreatureCatalog.find(creature_id).attacks:
			check(visual.strike(attack.art) > 0.0, "%s: %s" % [creature_id, attack.id])
			await wait_frames(2)
	visual.free()


func test_leaving_the_adventure_silences_it() -> void:
	await _open([0])
	AudioManager.play_at("wolf_death", Vector2.ZERO)
	check(AudioManager.sounds.is_playing("wolf_death"), "soa no mapa")
	SceneRouter.go_to_main_menu()
	await wait_frames(3)
	check(not AudioManager.sounds.is_playing("wolf_death"), "não passa para o menu")
	check(AudioManager.music.playlist_id == "menu", "que tem a sua música")


func _open(devices: Array[int]) -> void:
	_world = await open_fixture(devices, func(files: Dictionary) -> void:
		files["encounters/wolves.json"].spot = "plaza_corner"
	)
	_story = _world.get_node("Story")
	_played.clear()


func _count(prefix: String) -> int:
	return _played.filter(func(id: String) -> bool: return id.begins_with(prefix)).size()


func _has_any(set_id: String, moments: Array[String]) -> bool:
	return moments.any(
		func(moment: String) -> bool: return not AudioLibrary.find_in_set(set_id, moment).is_empty()
	)


func _on_played(id: String) -> void:
	_played.append(id)
