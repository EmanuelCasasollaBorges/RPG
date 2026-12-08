extends TestSuite
## O que os jogadores leem em uma luta: opções, motivos e registro. Sem janelas.


func test_main_menu_follows_the_turn() -> void:
	var fixture := _create(["......", "1w....", "......"])
	fixture.start(["hero_0", "wolf_1"])
	var options := BattleMenu.create(fixture.battle)
	check(
		_list(options, "icon") == ["move", "attack", "items", "more", "end_turn"],
		"as de sempre: %s" % [_list(options, "icon")]
	)
	check(options[BattleMenu.find_default(options)].icon == "attack", "com alguém perto, ataca")
	fixture.play({"do": "attack", "strike": _first_strike(fixture), "target": "wolf_1"}, [1])
	options = BattleMenu.create(fixture.battle)
	check(options[1].problem == "Já usou a ação deste turno.", "sem ação: %s" % options[1].problem)
	check(options[BattleMenu.find_default(options)].icon == "end_turn", "só resta passar a vez")
	fixture.find("hero_0").pack.clear()
	options = BattleMenu.create(fixture.battle)
	check("items" not in _list(options, "icon"), "sem nada para usar, sem a opção")


func test_far_enemies_suggest_moving() -> void:
	var fixture := _create(["..........", "1........w", ".........."])
	fixture.start(["hero_0", "wolf_1"])
	var options := BattleMenu.create(fixture.battle)
	check(options[BattleMenu.find_default(options)].icon in ["move", "attack"], "anda ou arremessa")
	check("m. Dá para andar" in options[0].text, "diz quanto resta: %s" % options[0].text)


func test_options_explain_why_not() -> void:
	var fixture := _create(["#####", "#1.w#", "#####"])
	fixture.start(["hero_0", "wolf_1"])
	var actions := _get_actions(fixture)
	for option: Dictionary in actions:
		check(not option.name.is_empty() and not option.text.is_empty(), "%s tem texto" % option.icon)
		if option.icon == "flee":
			check(not option.problem.is_empty(), "longe da borda, não foge")
	check(_list(actions, "icon").has("ready"), "pode preparar um ataque")
	check(not _list(actions, "icon").has("search"), "sem ninguém escondido, nada a procurar")
	fixture.find("wolf_1").is_hidden = true
	actions = _get_actions(fixture)
	check(_list(actions, "icon").has("search"), "com alguém escondido, procura")
	check(BattleMenu.list_enemies(fixture.battle, fixture.find("hero_0")).is_empty(), "mas não mira")


func test_dying_and_prone_have_their_own_options() -> void:
	var fixture := _create([".....", "1..w.", "....."])
	fixture.start(["hero_0", "wolf_1"])
	var hero := fixture.find("hero_0")
	hero.conditions.add(Conditions.PRONE, "x")
	var options := BattleMenu.create(fixture.battle)
	check(options[0].icon == "stand_up", "caído, primeiro se levanta")
	check(BattleMenu.find_default(options) == 0, "e o cursor já está lá")
	hurt(hero.vitality, 0)
	options = BattleMenu.create(fixture.battle)
	check(_list(options, "icon") == ["death_save"], "a 0, só resiste à morte")


func test_log_tells_what_happened() -> void:
	var fixture := _create([".....", "1w...", "....."])
	fixture.start(["hero_0", "wolf_1"])
	var name := fixture.find("hero_0").name
	fixture.play(
		{"do": "attack", "strike": _first_strike(fixture), "target": "wolf_1"}, [20, 1, 1, 1]
	)
	var lines := _describe(fixture)
	check(lines.any(func(line: String) -> bool:
		return line.begins_with("%s acerta em cheio Lobo" % name)
	), "o crítico: %s" % [lines])
	check(lines.any(func(line: String) -> bool: return "perde" in line and "de vida" in line), "o dano")
	fixture.facts.clear()
	fixture.play({"do": "end_turn"})
	fixture.play({"do": "attack", "strike": "bite", "target": "hero_0"}, [2])
	check(_describe(fixture).any(func(line: String) -> bool: return "erra %s" % name in line), "o erro")


## Todo fato que a luta conta tem uma frase ou é mudo de propósito.
func test_every_fact_has_a_sentence_or_is_silent() -> void:
	var silent: Array[String] = [
		"battle_started", "initiative_rolled", "turn_started", "turn_ended", "moved", "condition_removed",
		"battle_ended", "ambush_rolled", "reaction_offered", "geared",
	]
	var fixture := _create(["........", "1...w.g.", "..,.....", "2...r.s."], 2)
	fixture.dice.load_values([17, 4, 12, 8, 2, 19, 6, 10, 3, 15])
	fixture.dice.is_clamped = true
	fixture.battle.start()
	var brain := BattleBrain.new()
	for _command in 600:
		if fixture.battle.phase == Battle.Phase.ENDED:
			break
		if fixture.battle.execute(brain.choose(fixture.battle)) != "":
			fixture.battle.execute({"do": "end_turn"})
	for fact in fixture.facts:
		var line := BattleTexts.describe(fixture.battle, fact)
		check(not line.is_empty() or fact.what in silent or fact.what == "acted", "frase: %s" % [fact])
		check("%" not in line and "<null>" not in line, "frase completa: %s" % line)


func test_preview_shows_chance_and_reasons() -> void:
	var fixture := _create(["......", "1w....", "......"])
	fixture.start(["hero_0", "wolf_1"])
	var hero := fixture.find("hero_0")
	var strike := hero.get_strikes()[0]
	var wolf := fixture.find("wolf_1")
	var text := BattleTexts.describe_preview(
		strike, BattleAttacks.preview(fixture.battle, hero, strike, wolf)
	)
	check("% de acerto contra CA 13" in text and "Alcance" in text, text)
	wolf.conditions.add(Conditions.PRONE, "x")
	text = BattleTexts.describe_preview(
		strike, BattleAttacks.preview(fixture.battle, hero, strike, wolf)
	)
	check("Vantagem:" in text, "diz o motivo: %s" % text)


func test_names_are_joined_like_people_do() -> void:
	check(BattleTexts.join([]) == "", "ninguém")
	check(BattleTexts.join(["Bia"]) == "Bia", "um")
	check(BattleTexts.join(["Bia", "Caio", "Davi"]) == "Bia, Caio e Davi", "três")
	check(BattleTexts.count_points(1) == "1 ponto de vida", "singular")


func _create(drawing: Array[String], count := 1) -> BattleFixture:
	var sheets: Array[CharacterSheet] = []
	for index in count:
		var sheet := create_sheet_as(
			"warrior", "human", {"strength": 15, "dexterity": 13, "constitution": 14}
		)
		sheet.character_name = ["Bia", "Caio"][index]
		sheets.append(sheet)
	return BattleFixture.new(drawing, sheets)


func _get_actions(fixture: BattleFixture) -> Array:
	var options := BattleMenu.create(fixture.battle)
	return options[_list(options, "icon").find("more")].options


func _first_strike(fixture: BattleFixture) -> String:
	return fixture.find("hero_0").get_strikes()[0].id


func _describe(fixture: BattleFixture) -> Array[String]:
	var lines: Array[String] = []
	for fact in fixture.facts:
		lines.append(BattleTexts.describe(fixture.battle, fact))
	return lines


func _list(options: Array, field: String) -> Array:
	return options.map(func(option: Dictionary) -> Variant: return option[field])
