extends TestSuite
## Inteligência dos inimigos: comportamentos, regras respeitadas e turnos que sempre acabam.


func test_aggressive_closes_in_and_bites() -> void:
	var fixture := _create(["1.....w.."])
	_play_turn(fixture, "wolf_1", [15, 1, 1, 15])
	check(fixture.has("moved") and fixture.has("attacked"), "anda e morde")
	check(fixture.battle.get_distance(fixture.find("wolf_1"), fixture.find("hero_0")) == 5, "ao lado")


func test_aggressive_dashes_when_too_far() -> void:
	var fixture := _create(["1..................w"])
	_play_turn(fixture, "wolf_1")
	check(fixture.last("acted").get("action") == "dash", "corre")
	check(fixture.find("wolf_1").cell.x == 3, "oitenta pés em um turno")


func test_orc_uses_its_bonus_dash_to_attack() -> void:
	var fixture := _create(["1.........x"])
	_play_turn(fixture, "orc_1", [15, 5])
	check(fixture.has("attacked"), "alcança e ataca no mesmo turno")


func test_walks_around_obstacles() -> void:
	var fixture := _create([".......", "1.#.w..", "..#....", "......."])
	_play_turn(fixture, "wolf_1", [15, 1, 1, 15])
	check(fixture.has("attacked"), "dá a volta na parede")


func test_ranged_keeps_its_distance() -> void:
	var fixture := _create([
		"..............", "..............", "...1b.........", "..............", "..............",
	])
	_play_turn(fixture, "bandit_1", [10, 3, 10, 3])
	var distance := fixture.battle.get_distance(fixture.find("bandit_1"), fixture.find("hero_0"))
	check(distance > 5 or fixture.last("attacked").is_ranged == false, "não atira com alguém ao lado")


func test_ranged_shoots_from_behind_cover() -> void:
	var fixture := _create([
		"..............", "........T.....", "1.......T..b..", "........T.....", "..............",
	])
	_play_turn(fixture, "bandit_1", [10, 3])
	check(fixture.last("attacked").is_ranged, "atira de longe")
	var bandit := fixture.find("bandit_1")
	check(fixture.battle.get_distance(bandit, fixture.find("hero_0")) >= 25, "sem se aproximar")


func test_stealthy_hides_after_attacking() -> void:
	var fixture := _create([
		"..............", "........T.....", "1...........g.", "........T.....", "..............",
	])
	_play_turn(fixture, "goblin_1", [10, 3, 20])
	check(fixture.has("attacked"), "ataca")
	check(fixture.find("goblin_1").is_hidden, "e some atrás de um tronco")


func test_defensive_holds_its_ground() -> void:
	var fixture := _create(["1..............r"])
	fixture.find("giant_rat_1").behavior = "defensive"
	_play_turn(fixture, "giant_rat_1")
	check(fixture.find("giant_rat_1").cell.x == 15, "não sai do lugar")
	check(fixture.last("acted").action == "dodge", "e se esquiva")
	for _round in 3:
		fixture.pass_to("giant_rat_1")
		_play_turn(fixture, "giant_rat_1")
		fixture.pass_to("hero_0")
	check(fixture.find("giant_rat_1").cell.x < 15, "mas não espera para sempre")


func test_prefers_who_is_still_standing() -> void:
	for pair: Array in [[Difficulty.ADVENTURE, "hero_1"], [Difficulty.CHALLENGE, "hero_1"]]:
		var fixture := _create(["1w....2.."], 2)
		_drop(fixture, "hero_0")
		_play_turn(fixture, "wolf_1", [15, 1, 1, 15], pair[0])
		check(fixture.last("attacked").target == pair[1], "prefere quem está de pé (%s)" % pair[0])


func test_story_enemies_take_the_nearest() -> void:
	var sheets := _create_sheets(2)
	sheets[1] = create_sheet_as("mage", "human", {})
	sheets[1].character_name = "Maga"
	for pair: Array in [[Difficulty.STORY, "hero_0"], [Difficulty.CHALLENGE, "hero_1"]]:
		var fixture := BattleFixture.new(["1.w...2.."], sheets)
		_play_turn(fixture, "wolf_1", [15, 1, 1, 15], pair[0])
		check(fixture.last("attacked").target == pair[1], "alvo em %s" % pair[0])


func test_pack_joins_the_same_prey() -> void:
	var fixture := _create([".........", "1w...w..2", "........."], 2)
	fixture.battle.start()
	while fixture.battle.get_current().id != "wolf_2":
		fixture.battle.execute({"do": "end_turn"})
	_finish_turn(fixture, Difficulty.ADVENTURE, [15, 15, 1, 1, 15])
	check(fixture.last("attacked").target == "hero_0", "vai onde o outro lobo está")


func test_routed_enemies_run() -> void:
	var fixture := _create([
		"..........", "..........", "1..r......", "..........", "r.........",
	])
	fixture.battle.flee_at = 0.5
	fixture.battle.start()
	BattleEffects.deal(
		fixture.battle, fixture.find("giant_rat_2"), [Damage.new(20, Damage.SLASHING)]
	)
	check(fixture.battle.is_routed(), "perderam metade do bando")
	for _turn in 8:
		if fixture.battle.phase == Battle.Phase.ENDED:
			break
		if fixture.battle.get_current().id == "hero_0":
			fixture.battle.execute({"do": "end_turn"})
		else:
			_finish_turn(fixture, Difficulty.ADVENTURE, [10])
	check(fixture.find("giant_rat_1").has_left, "o outro foge pela borda")
	check(fixture.battle.outcome == Battle.VICTORY, "e isso é uma vitória")


## A coragem depende da força que resta ao bando, e não só de quantos caíram: um inimigo sozinho e
## ferido também foge.
func test_lone_wounded_enemy_runs() -> void:
	var fixture := _create(["........", "1..w....", "........"])
	fixture.battle.flee_at = 0.34
	fixture.battle.start()
	var wolf := fixture.find("wolf_1")
	hurt(wolf.vitality, ceili(wolf.vitality.max_hit_points * 0.5))
	check(not fixture.battle.is_routed(), "com metade da vida, continua")
	hurt(wolf.vitality, floori(wolf.vitality.max_hit_points * 0.34))
	check(fixture.battle.is_routed(), "com um terço, foge")
	fixture.battle.flee_at = 0.0
	check(not fixture.battle.is_routed(), "a não ser que a campanha não deixe")


func test_searches_for_the_hidden() -> void:
	var fixture := _create([".....", "1T.w.", "....."], 1, "rogue")
	fixture.battle.start()
	var hero := fixture.find("hero_0")
	hero.is_hidden = true
	hero.last_seen = hero.cell
	fixture.pass_to("wolf_1")
	_finish_turn(fixture, Difficulty.ADVENTURE, [1])
	check(not fixture.has("attacked") or not hero.is_hidden, "não ataca quem não vê")


func test_trapped_enemy_does_not_freeze_the_battle() -> void:
	var fixture := _create(["1.#w#", "..###", "....."])
	for _round in 4:
		_play_turn(fixture, "wolf_1")
		fixture.pass_to("hero_0")
	check(fixture.battle.round_number >= 4, "os turnos passam mesmo sem saída")


## Muitas lutas ao acaso, com todos comandados: nenhum comando recusado, nenhuma luta sem fim.
func test_random_battles_always_end() -> void:
	var drawing: Array[String] = [
		"..................", "..T....o....#.....", ".1......,,..#..w..", "..o..T..,...#.....",
		".2...........T..g.", ".....~~~..........", ".3...~~~....o...x.", "..T......T........",
		".4.............b..", "......o.......s...", "..................",
	]
	var outcomes: Dictionary[String, int] = {}
	var refused := 0
	for seed_number in 24:
		var sheets := _create_sheets(1 + seed_number % 4)
		for index in sheets.size():
			sheets[index].character_class = CharacterCatalog.CLASSES[(seed_number + index) % 4]
		var fixture := BattleFixture.new(drawing, sheets)
		fixture.battle.roller.source = SeededDice.new(seed_number)
		for hero in fixture.battle.get_all():
			if hero.is_hero():
				hero.behavior = ["aggressive", "ranged", "stealthy"][seed_number % 3]
		var brain := BattleBrain.new()
		brain.difficulty = Difficulty.ALL[seed_number % 3]
		fixture.battle.start()
		for _command in 3000:
			if fixture.battle.phase == Battle.Phase.ENDED:
				break
			if not fixture.battle.execute(brain.choose(fixture.battle)).is_empty():
				refused += 1
				fixture.battle.execute({"do": "end_turn"})
		var outcome := fixture.battle.outcome
		outcomes[outcome] = outcomes.get(outcome, 0) + 1
		_check_cells(fixture.battle)
	check(not outcomes.has(""), "toda luta termina: %s" % outcomes)
	check(outcomes.get(Battle.VICTORY, 0) > 0 and outcomes.get(Battle.DEFEAT, 0) > 0, "dos dois jeitos")
	check(refused == 0, "nenhum comando contra as regras, e foram %d" % refused)


## Dados de verdade, mas sempre os mesmos para cada semente.
class SeededDice:
	extends DiceSource

	var _random := RandomNumberGenerator.new()

	func _init(seed_number: int) -> void:
		_random.seed = seed_number

	func roll_die(sides: int) -> int:
		return _random.randi_range(1, sides)


func _check_cells(battle: Battle) -> void:
	var taken: Dictionary[Vector2i, bool] = {}
	for combatant in battle.get_present():
		if taken.has(combatant.cell) or battle.grid.is_blocked(combatant.cell):
			check(false, "%s parou em uma casa ocupada" % combatant.name)
		taken[combatant.cell] = true


func _create(drawing: Array[String], count := 1, class_id := "warrior") -> BattleFixture:
	var sheets := _create_sheets(count)
	for sheet in sheets:
		sheet.character_class = CharacterCatalog.find_class(class_id)
	return BattleFixture.new(drawing, sheets)


func _create_sheets(count: int) -> Array[CharacterSheet]:
	var sheets: Array[CharacterSheet] = []
	for index in count:
		sheets.append(create_sheet_as("warrior", "human", {
			"strength": 14, "dexterity": 13, "constitution": 14
		}))
		sheets[index].character_name = "Teste"
	return sheets


## Começa a luta pela vez de alguém e a joga inteira.
func _play_turn(
	fixture: BattleFixture, id: String, values: Array[int] = [10],
	difficulty := Difficulty.ADVENTURE
) -> void:
	if fixture.battle.phase == Battle.Phase.PREPARING:
		var order: Array[String] = [id]
		for combatant in fixture.battle.get_all():
			if combatant.id != id:
				order.append(combatant.id)
		fixture.start(order)
	_finish_turn(fixture, difficulty, values)


func _finish_turn(fixture: BattleFixture, difficulty: String, values: Array[int]) -> void:
	var brain := BattleBrain.new()
	brain.difficulty = difficulty
	var actor := fixture.battle.get_current()
	var turn := fixture.battle.round_number
	fixture.dice.load_values(values)
	for _command in BattleBrain.MAX_COMMANDS + 1:
		if fixture.battle.get_current() != actor or fixture.battle.round_number != turn:
			return
		var problem := fixture.battle.execute(brain.choose(fixture.battle))
		if not problem.is_empty():
			check(false, "comando recusado: %s" % problem)
			fixture.battle.execute({"do": "end_turn"})
	check(false, "o turno de %s não acabou" % actor.name)


func _drop(fixture: BattleFixture, id: String) -> void:
	var fallen := fixture.find(id)
	fallen.vitality.take([Damage.new(fallen.vitality.hit_points, Damage.SLASHING)])
