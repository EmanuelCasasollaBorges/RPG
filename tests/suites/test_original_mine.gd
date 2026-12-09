extends TestSuite
## Percursos completos com identificadores neutros. A primeira verificação usa o mestre e o
## estado da história, e a segunda executa os combates principais nas arenas reais.

const _PACK := "res://campaigns/original_mine"
const _CLASSES: Array[String] = ["warrior", "mage", "rogue", "cleric"]
var _requests: Dictionary[String, Dictionary] = {}
var _destination: Dictionary = {}
var _story: Story
var _master: ScriptedGameMaster
var _dice := LoadedDice.new()


func test_package_loads_and_constructs_all_maps() -> void:
	var loader := CampaignLoader.new()
	var campaign := loader.load_from(_PACK)
	check(campaign != null, "pacote validado: %s" % [loader.problems])
	if campaign == null:
		return
	check(loader.notices.is_empty(), "arquivos locais presentes: %s" % [loader.notices])
	check(CampaignLibrary.find_directory(campaign.id) == _PACK, "abre pelo menu")
	check(campaign.chapters.size() == 5, "cinco capítulos disponíveis")
	for map_id: String in campaign.maps:
		var map := MapBuilder.create_map(campaign, map_id)
		check(map.get_bounds().has_area(), "mapa %s tem terreno" % map_id)
		map.free()


func test_complete_routes_for_every_party() -> void:
	var groups: Array = [["warrior"], ["rogue", "mage", "cleric"], _CLASSES]
	for first in _CLASSES.size():
		for second in range(first, _CLASSES.size()):
			groups.append([_CLASSES[first], _CLASSES[second]])
	for index in groups.size():
		var group: Array = groups[index]
		await _play(group, index % 3)


func _play(group: Array, route: int) -> void:
	_open(group)
	_arrive("m01")
	GameEvents.publish(GameEvent.ADVENTURE_STARTED, {"campaign": "lost_mine"})
	check(_story.get_quest_state("q01") == QuestLog.ACTIVE, "a abertura ativa a missão")
	_use("o01")
	_move("m03")
	_use("o02")
	_move("m04")
	var first := _talk("n02")
	first.choose(0 if route != 2 else 1)
	if route == 2:
		check(_story.get_current_encounter() == "e01", "o encontro foi pedido")
		_story.cancel_encounter()
		check(_story.request_encounter("e01"), "o encontro aceita nova tentativa")
		_story.close_encounter("fled")
		check(_story.request_encounter("e01"), "o encontro aceita retorno depois da retirada")
		await _win_for_real("e01")
	else:
		_roll("t01", 20 if route == 0 else 1)
		first.resume()
	_finish(first)
	_use("o03")
	_check_chapter("q01", "q02", 2)

	_move("m05")
	_move("m06")
	var second := _talk("n03")
	second.choose(0)
	_roll("t02", 20 if route == 0 else 1)
	second.resume()
	_finish(second)
	_use("start_s05")
	var vote := _talk("n11")
	check(vote.needs_vote, "a escolha pode ser decidida em grupo")
	vote.choose(route % 2)
	_finish(vote)
	check(_story.get_quest_state("s05") == QuestLog.COMPLETED, "missão secundária resolvida")
	_move("m07")
	_use("o04")
	_move("m06")
	_move("m08")
	_use("o05")
	GameEvents.publish(GameEvent.REGION_ENTERED, {"region": "r03", "map": "m08", "player": 0})
	_roll("t03", 1 if route == 1 else 20)
	_use("o06")
	_check_chapter("q02", "q03", 3)

	# O retrato viaja pelo mesmo esquema usado pelo disco, antes de retomar os dados.
	var snapshot := _story.save_for_later()
	var reader := SchemaReader.new()
	var accepted: Variant = reader.read(snapshot, SaveFormat._STORY, "story")
	check(reader.problems.is_empty(), "retrato válido")
	if accepted != null and reader.problems.is_empty():
		_story.resume(accepted)

	_move("m09")
	_use("o07")
	_move("m10")
	var third := _talk("n04")
	third.choose(route % 2)
	_finish(third)
	_move("m11")
	_use("o08")
	_move("m10")
	third = _talk("n04")
	third.choose(route % 2)
	_finish(third)
	_check_chapter("q03", "q06", 4)

	if route != 0:
		_move("m11")
	_move("m25" if route == 0 else "m26")
	_use("o39" if route == 0 else "o40")
	var notice := _talk("n24" if route == 0 else "n25")
	notice.choose(0)
	_finish(notice)
	_check_chapter("q06", "q04", 4)

	if route == 0:
		_move("m10")
	_move("m11")
	_move("m12")
	if route == 0:
		_use("start_s09")
		var ally := _talk("n14")
		ally.choose(0)
		_finish(ally)
	var fourth := _talk("n05")
	fourth.choose(0 if route != 2 else 1)
	if route == 2:
		await _win_for_real("e04")
	else:
		_roll("t04", 20 if route == 0 else 1)
		fourth.resume()
	_finish(fourth)
	_use("o09")
	_move("m13")
	_use("o10")
	_move("m14")
	_use("o11")
	_check_chapter("q04", "q07", 5)

	_move("m13")
	_move("m27")
	_use("o41")
	_move("m28")
	var passage := _talk("n26")
	passage.choose(0 if route != 2 else 1)
	if route != 2:
		_roll("t10", 20 if route == 0 else 1)
		passage.resume()
	_finish(passage)
	_use("o42")
	_check_chapter("q07", "q05", 5)

	_move("m27")
	_move("m13")
	_move("m14")
	_move("m15")
	var fifth := _talk("n06")
	fifth.choose(0)
	fifth.advance()
	fifth.choose(0 if route != 1 else 1)
	if route == 2:
		await _win_for_real("e05")
	_finish(fifth)
	_use("o12")
	var final_choice := _talk("n07")
	final_choice.choose(route % 2)
	_finish(final_choice)
	check(_story.get_quest_state("q05") == QuestLog.COMPLETED, "última etapa concluída")
	check(not _story.get_ending().is_empty(), "o epílogo foi acionado")
	var rewards := _story.get_rewards().map(func(value: Dictionary) -> String: return value.source)
	check(rewards.size() == rewards.duplicate().reduce(_add_unique, []).size(), "recompensa sem duplicação")
	_close()
	await wait_frames(1)


func _add_unique(list: Array, value: String) -> Array:
	if value not in list:
		list.append(value)
	return list


func _open(group: Array, loaded_dice := true) -> void:
	_story = Story.new()
	var loader := CampaignLoader.new()
	_story.campaign = loader.load_from(_PACK)
	check(_story.campaign != null, "campanha válida")
	if loaded_dice:
		_story.dice = DiceRoller.new(_dice)
	for player in group.size():
		var sheet := create_sheet("Teste")
		sheet.character_class = CharacterCatalog.find_class(group[player])
		sheet.id = str(player)
		choose_skills(sheet)
		_story.heroes[player] = sheet
	add_child(_story)
	_master = ScriptedGameMaster.new()
	add_child(_master)
	_master.setup(MasterDesk.new(_story))
	GameEvents.published.connect(_master.observe)
	GameEvents.published.connect(_record)
	_requests.clear()


func _close() -> void:
	GameEvents.published.disconnect(_record)
	GameEvents.published.disconnect(_master.observe)
	_master.free()
	_story.free()


func _record(event: GameEvent) -> void:
	if event.type == GameEvent.CHECK_REQUESTED:
		_requests[event.data.check] = event.data
	elif event.type == GameEvent.EXIT_REQUESTED:
		_destination = _story.campaign.find_object(event.data.object).to


func _arrive(map_id: String) -> void:
	GameEvents.publish(GameEvent.MAP_ENTERED, {"map": map_id, "entry": "start"})


func _move(map_id: String) -> void:
	_destination = {}
	var object_id := "to_%s_%s" % [_story.current_map, map_id]
	var door := _story.campaign.find_object(object_id)
	check(not door.is_empty(), "existe a passagem %s" % object_id)
	if door.is_empty():
		return
	_use(object_id)
	check(_destination.get("map") == map_id, "passagem %s liberada" % object_id)
	if _destination.get("map") == map_id:
		GameEvents.publish(GameEvent.MAP_ENTERED, _destination)


func _use(object_id: String) -> void:
	_story.use_object(object_id, 0, _story.heroes[0])


func _talk(npc_id: String) -> DialogueRunner:
	var runner := DialogueRunner.new(
		_story, _story.campaign.find_dialogue(npc_id), npc_id, 0, _story.heroes[0]
	)
	runner.start()
	return runner


func _finish(runner: DialogueRunner) -> void:
	for _step in 8:
		if runner.is_finished:
			return
		if runner.is_waiting or not runner.options.is_empty():
			break
		runner.advance()
	check(runner.is_finished, "a conversa foi encerrada corretamente")


func _roll(id: String, value: int) -> void:
	check(_requests.has(id), "o mestre pediu %s" % id)
	if not _requests.has(id):
		return
	var session := _story.open_check(_requests[id])
	check(session != null, "o teste abriu")
	if session == null:
		return
	_dice.load_values([value, value])
	if session.leader < 0:
		session.lead(0)
	session.roll(0)
	_story.close_check()


func _check_chapter(done: String, active: String, level: int) -> void:
	check(_story.get_quest_state(done) == QuestLog.COMPLETED, "%s concluída" % done)
	check(_story.get_quest_state(active) == QuestLog.ACTIVE, "%s ativa" % active)
	for hero: Hero in _story.get_party().values():
		hero.grow_alone()
		check(hero.sheet.level >= level, "nível %d alcançado" % level)


func test_combat_matrix_uses_the_campaign_arenas() -> void:
	var groups: Array = [["warrior"], ["rogue", "mage", "cleric"], _CLASSES]
	for first in _CLASSES.size():
		for second in range(first, _CLASSES.size()):
			groups.append([_CLASSES[first], _CLASSES[second]])
	var levels := {"e01": 1, "e04": 4, "e05": 5}
	var victories := 0
	for index in groups.size():
		for encounter: String in levels:
			_open(groups[index], false)
			_story.dice = DiceRoller.new(DiceSource.from_seed(9203 + index))
			var outcome := await _run_encounter(encounter, levels[encounter])
			check(outcome in [Battle.VICTORY, Battle.DEFEAT], "a arena %s terminou" % encounter)
			if outcome == Battle.VICTORY:
				victories += 1
			_close()
	check(victories > groups.size(), "os combates admitem vitórias com dados reais")
	print("Matriz tática: %d vitórias em %d simulações" % [victories, groups.size() * levels.size()])


## Nível esperado do grupo em cada encontro, seguindo a ordem dos capítulos.
const _BALANCE_LEVELS: Dictionary[String, int] = {
	"e01": 1, "e06": 1, "e07": 1, "e15": 1, "e18": 1, "e08": 2, "e12": 2, "e19": 2, "e20": 2,
	"e09": 3, "e24": 3, "e10": 3, "e21": 3, "e11": 4, "e25": 4, "e27": 4, "e04": 4, "e22": 4,
	"e13": 4, "e26": 5, "e14": 5, "e16": 5, "e17": 5, "e23": 5, "e05": 5,
}
const _BALANCE_SEEDS := 1


## Duplas de iniciantes: cada encontro precisa ser vencível pela maioria das duplas, e o clímax
## precisa custar alguma coisa. As lutas são reais, com dados sorteados e o mesmo cérebro tático.
func test_balance_for_two_players() -> void:
	var duos: Array = []
	for first in _CLASSES.size():
		for second in range(first, _CLASSES.size()):
			duos.append([_CLASSES[first], _CLASSES[second]])
	for encounter: String in _BALANCE_LEVELS:
		var wins := 0
		var rounds := 0
		var health := 0.0
		var fights := 0
		for index in duos.size():
			for seed in _BALANCE_SEEDS:
				_open(duos[index], false)
				_story.dice = DiceRoller.new(DiceSource.from_seed(4100 + index * 31 + seed * 7))
				var result := await _fight(encounter, _BALANCE_LEVELS[encounter])
				_close()
				fights += 1
				rounds += result.rounds
				if result.outcome == Battle.VICTORY:
					wins += 1
					health += result.health
		var rate := float(wins) / fights
		var left := health / maxf(wins, 1)
		print("Equilíbrio|%s|L%d|vitórias %d/%d|rodadas %.1f|vida restante %.0f%%" % [
			encounter, _BALANCE_LEVELS[encounter], wins, fights, float(rounds) / fights, left * 100.0
		])
		check(rate >= 0.6, "%s é vencível pela maioria das duplas (%d/%d)" % [encounter, wins, fights])
		if encounter == "e05":
			check(left <= 0.85 or rate <= 0.9, "o clímax cobra o seu preço (%.0f%%)" % (left * 100.0))


## Luta de verdade, no nível em que o grupo chegou; só fecha o encontro com uma vitória real.
func _win_for_real(encounter_id: String) -> void:
	var dice := _story.dice
	var won := false
	for attempt in 4:
		_story.dice = DiceRoller.new(DiceSource.from_seed(7700 + attempt))
		if (await _fight(encounter_id, 0)).outcome == Battle.VICTORY:
			won = true
			break
	_story.dice = dice
	if not won:
		var classes := []
		for hero: Hero in _story.get_party().values():
			classes.append("%s L%d" % [hero.sheet.character_class.id, hero.sheet.level])
		print("Derrota real em %s: %s" % [encounter_id, classes])
	check(won, "o grupo venceu %s lutando" % encounter_id)
	_story.close_encounter("won")


func _run_encounter(encounter_id: String, level: int) -> String:
	return (await _fight(encounter_id, level)).outcome


func _fight(encounter_id: String, level: int) -> Dictionary:
	for hero: Hero in _story.get_party().values():
		if level > 0:
			hero.sheet.experience = Progression.get_experience_for(level)
			hero.grow_alone()
	var encounter: Dictionary = _story.campaign.encounters[encounter_id]
	var map := MapBuilder.create_map(_story.campaign, encounter.map)
	add_child(map)
	await wait_physics(2)
	var bodies := EncounterBodies.new()
	var party := Party.new()
	bodies.setup(encounter, _story, map, party)
	bodies.set_process(false)
	map.add_child(bodies)
	var center := map.get_spot_position(encounter.spot)
	var positions: Dictionary[int, Vector2] = {}
	for player in _story.heroes:
		positions[player] = center + Vector2(-128.0, 32.0 * float(player - 1))
	var battle := BattleSetup.create(encounter, _story, map, positions, bodies, 1)
	var brain := BattleBrain.new()
	battle.start()
	for _step in 1600:
		if battle.phase == Battle.Phase.ENDED:
			break
		if battle.phase == Battle.Phase.REACTION:
			battle.answer_reaction(true)
		else:
			var problem := battle.execute(brain.choose(battle))
			if not problem.is_empty():
				battle.execute({"do": "death_save" if battle.get_current().vitality.is_dying else "end_turn"})
	var health := 0.0
	var heroes := 0
	for combatant: Combatant in battle.get_all():
		if combatant.player != Combatant.NO_PLAYER:
			heroes += 1
			health += float(maxi(combatant.vitality.hit_points, 0)) / combatant.vitality.max_hit_points
	var result := {"outcome": battle.outcome, "rounds": battle.round_number, "health": health / maxi(heroes, 1)}
	map.free()
	party.free()
	return result


func test_opens_in_world_and_saves_with_two_players() -> void:
	SceneRouter.go_to_main_menu()
	await wait_frames(3)
	await begin_campaign_from_menu(0, "lost_mine")
	check(current_screen() is Lobby, "seleção normal pelo menu")
	check(NextAdventure.campaign_directory == _PACK, "o menu entrega a campanha escolhida")
	var world := await start_adventure([0, 1])
	check(world != null, "o mundo abre")
	if world == null:
		return
	var story: Story = world.get_node("Story")
	var cinematic: CinematicWindow = world.get_node("AdventureUi/CinematicWindow")
	check(cinematic.visible, "cinematográfica de abertura")
	for _frame in 1100:
		if not cinematic.visible:
			break
		for device in [0, 1]:
			await confirm(device)
	check(not cinematic.visible, "os dois jogadores podem seguir")
	await wait_physics(3)
	check(story.current_map == "m01", "entrada no mapa inicial")
	check(story.heroes.size() == 2, "dois heróis no mapa")
	var keeper: SaveKeeper = world.get_node("SaveKeeper")
	check(keeper.save().is_empty(), "salvamento em disco")
	var latest := SaveStore.load_latest()
	check(latest != null and latest.campaign_id == "lost_mine", "campanha correta no salvamento")
	NextAdventure.begin(NextAdventure.DEFAULT_DIRECTORY)
