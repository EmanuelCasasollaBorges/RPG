extends TestSuite
## Tutorial contextual: dicas na primeira vez em que cada mecânica aparece, o nível de ajuda de cada
## jogador, as dicas vistas no retrato, o guia do diário e o cartão que não para o jogo.

const _CHECKS := [
	{
		"id": "sneak", "name": "Passar quieto", "text": "Passar sem ser visto.", "difficulty": 12,
		"success_text": "Ninguém viu.", "failure_text": "Alguém viu.", "skill": "stealth",
		"who": "group",
	},
	{
		"id": "poison", "name": "Veneno", "text": "Resistir ao veneno.", "difficulty": 13,
		"success_text": "Resistiu.", "failure_text": "Passou mal.", "kind": "save",
		"attribute": "constitution", "show_difficulty": false,
	},
]


func test_every_tip_is_valid_and_has_a_moment() -> void:
	var ids := TipCatalog.get_ids()
	check(ids.size() >= 30, "há dicas para as mecânicas: %d" % ids.size())
	var source := FileAccess.get_file_as_string("res://src/tutorial/tip_triggers.gd")
	for tip_id in ids:
		var tip := TipCatalog.find(tip_id)
		check(tip.text.length() <= TipCatalog.MAX_TEXT_LENGTH, "'%s' é curta" % tip_id)
		check(not tip.important or "{" not in tip.text, "'%s', com voz, não cita botões" % tip_id)
		check("\"%s\"" % tip_id in source, "'%s' aparece em algum momento" % tip_id)
	var text := TipCatalog.get_text("controls")
	check("{" not in text, "os botões ganham nome: %s" % text)


func test_each_level_sees_its_own_tips() -> void:
	var tutorial := Tutorial.new()
	tutorial.set_level(1, Tutorial.FAMILIAR)
	tutorial.set_level(2, Tutorial.EXPERT)
	var players: Array[int] = [0, 1, 2]
	check(tutorial.get_level(0) == Tutorial.BEGINNER, "quem não escolheu começa como iniciante")
	check(tutorial.list_readers("attack_roll", players) == ([0] as Array[int]), "as regras, só para o iniciante")
	check(tutorial.list_readers("journal", players) == ([0, 1] as Array[int]), "o jeito do jogo, também para quem conhece")
	tutorial.mark_seen("journal", [0, 1] as Array[int])
	check(tutorial.list_readers("journal", players).is_empty(), "e ninguém vê duas vezes")
	check(tutorial.has_seen(1, "journal") and not tutorial.has_seen(2, "journal"), "cada um tem as suas")
	check(tutorial.change_level(2) == Tutorial.BEGINNER, "depois do último nível, volta ao primeiro")
	check(tutorial.list_readers("missing", players).is_empty(), "dica que não existe não aparece")
	tutorial.forget(1)
	check(tutorial.count_seen(1) == 0, "dá para esquecer as vistas")


func test_moments_ask_for_their_tips() -> void:
	var story := _create_story()
	var asks := func(type: String, data: Dictionary) -> Array[String]:
		return TipTriggers.list(GameEvent.new(type, data), story)
	var tips: Array[String] = asks.call(GameEvent.CHECK_REQUESTED, {"check": "sneak", "object": "", "player": 0})
	check(tips == (["ability_checks", "skills", "proficiency", "group_checks"] as Array[String]), "um teste de perícia em grupo: %s" % [tips])
	tips = asks.call(GameEvent.CHECK_REQUESTED, {"check": "poison", "object": "", "player": 0})
	check("saving_throws" in tips, "uma salvaguarda")
	var results := [{"stance": D20Test.Stance.ADVANTAGE}]
	tips = asks.call(GameEvent.CHECK_RESOLVED, {"check": "sneak", "passed": true, "player": -1, "results": results})
	check(tips == (["reading_rolls", "difficulty", "advantage"] as Array[String]), "depois do dado: %s" % [tips])
	tips = asks.call(GameEvent.CHECK_RESOLVED, {"check": "poison", "passed": true, "player": 0, "results": []})
	check("difficulty" not in tips, "a dificuldade secreta nem é explicada ali")
	var moment := func(what: String, player: int, target_player: int, detail: String) -> Array[String]:
		return asks.call(GameEvent.BATTLE_MOMENT, {
			"what": what, "player": player, "target_player": target_player, "detail": detail
		})
	check(moment.call("attacked", 0, -1, "cover") == (["attack_roll", "cover"] as Array[String]), "um ataque contra quem se protege")
	check(moment.call("attacked", -1, 1, "critical") == (["armor_class", "critical"] as Array[String]), "um crítico contra um herói")
	check(moment.call("fell", -1, -1, "").is_empty(), "um inimigo que cai não ensina nada")
	check(moment.call("fell", 1, -1, "") == (["death_saves"] as Array[String]), "um herói caído, sim")
	check(moment.call("cast", 0, -1, "bless") == (["spells", "concentration"] as Array[String]), "uma magia de concentração")
	check(moment.call("acted", 0, -1, "hide") == (["stealth"] as Array[String]), "esconder-se")
	check(asks.call(GameEvent.BATTLE_TURN_STARTED, {"name": "Lobo", "player": -1, "round": 1}).is_empty(), "a vez de um inimigo, não")
	check(asks.call(GameEvent.ITEM_USED, {"item": "healing_potion", "player": 0, "to": 0, "results": []}) == (["potions"] as Array[String]), "uma poção")
	story.free()


func test_the_tips_survive_a_save() -> void:
	var story := _create_story()
	story.tutorial.set_level(1, Tutorial.EXPERT)
	story.tutorial.mark_seen("journal", [0] as Array[int])
	var saved := story.save()
	var reader := SchemaReader.new()
	reader.read(saved, SaveFormat._STORY, "story")
	check(reader.problems.is_empty(), "o retrato confere: %s" % [reader.problems])
	var other := _create_story()
	other.restore(saved)
	check(other.tutorial.get_level(1) == Tutorial.EXPERT, "o nível de cada um")
	check(other.tutorial.has_seen(0, "journal"), "e as dicas vistas")
	saved.tutorial.seen["0"]["removed_tip"] = true
	other.restore(saved)
	check(not other.tutorial.has_seen(0, "removed_tip"), "dica que deixou de existir é esquecida")
	saved.erase("tutorial")
	other.restore(saved)
	check(other.tutorial.get_level(1) == Tutorial.BEGINNER and other.tutorial.count_seen(0) == 0, "um retrato antigo começa do zero")
	story.free()
	other.free()


func test_the_card_shows_a_tip_without_stopping_anyone() -> void:
	var world := await open_fixture([0, 1])
	var story: Story = world.get_node("Story")
	var board: TipBoard = world.get_node("TipBoard")
	await _wait_for(func() -> bool: return story.tutorial.has_seen(0, "controls"))
	check(story.tutorial.has_seen(1, "controls"), "o começo explica os controles a todos")
	board.clear()
	story.tutorial.set_level(1, Tutorial.EXPERT)
	GameEvents.publish(GameEvent.EQUIPMENT_CHANGED, {"item": "longsword", "player": 1})
	await wait_frames(2)
	check(board.get_shown() == "equipment", "a dica aparece: %s" % board.get_shown())
	check(board.get_node("%ReadersLabel").text == "Para J1", "só para quem quer: %s" % board.get_node("%ReadersLabel").text)
	check(story.tutorial.has_seen(0, "equipment") and not story.tutorial.has_seen(1, "equipment"), "e conta para quem viu")
	var party: Party = world.get_node("Party")
	check(not party.is_frozen and not get_tree().paused, "ninguém fica parado")
	press_key(KEY_J)
	await wait_frames(2)
	var journal: JournalWindow = world.get_node("AdventureUi/JournalWindow")
	check(journal.visible, "os botões continuam valendo")
	var card: Control = board.get_node("%Card")
	check(not card.visible, "a dica não cobre o diário")
	await press_key(KEY_J)
	check(card.visible, "a leitura continua ao fechar o diário")
	await press_key(KEY_ESCAPE)
	check(not card.visible, "a dica não cobre a pausa")


func test_too_many_tips_wait_for_the_next_time() -> void:
	var world := await open_fixture([0])
	var story: Story = world.get_node("Story")
	var board: TipBoard = world.get_node("TipBoard")
	await wait_frames(2)
	board.clear()
	for item_id: String in ["longsword", "dagger"]:
		GameEvents.publish(GameEvent.EQUIPMENT_CHANGED, {"item": item_id, "player": 0})
	GameEvents.publish(GameEvent.ITEM_GIVEN, {"item": "dagger", "count": 1, "player": 0, "to": -1})
	GameEvents.publish(GameEvent.BATTLE_MOMENT, {
		"what": "damaged", "player": 0, "target_player": -1, "detail": ""
	})
	await _wait_for(func() -> bool: return not board.get_shown().is_empty())
	check(board.get_shown() == "equipment", "a primeira aparece, uma vez só: %s" % board.get_shown())
	check(board.list_waiting() == (["trade"] as Array[String]), "a outra espera: %s" % [board.list_waiting()])
	check(not story.tutorial.has_seen(0, "hit_points"), "a que sobrou fica para a próxima vez")
	check(not story.tutorial.has_seen(0, "trade"), "e a que espera ainda não conta")


func test_the_guide_has_every_tip() -> void:
	var world := await open_fixture([0])
	await wait_frames(2)
	await press(0, JOY_BUTTON_Y)
	var journal: JournalWindow = world.get_node("AdventureUi/JournalWindow")
	check(journal.visible, "o diário abre")
	await press(0, JOY_BUTTON_DPAD_RIGHT, 4)
	check(journal._tab == JournalWindow.Tab.GUIDE, "a última aba é o guia")
	check(journal._entries[JournalWindow.Tab.GUIDE].size() == TipCatalog.get_ids().size(), "com todas as dicas")
	check(journal.get_node("%NameLabel").text == "Como jogar", "na ordem de quem aprende")
	var text := "\n".join(journal.get_node("%Details").get_children().map(
		func(label: Node) -> String: return label.text if label is Label else ""
	))
	check(not text.is_empty() and "{" not in text, "com o nome dos botões: %s" % text)
	await press(0, JOY_BUTTON_DPAD_DOWN)
	check(journal.get_node("%NameLabel").text == "Seu herói", "folheia para a próxima")


func test_each_player_chooses_the_help_in_the_pause() -> void:
	var world := await open_fixture([0, 1])
	var story: Story = world.get_node("Story")
	var menu: TipsMenu = world.get_node("PauseMenu/TipsMenu")
	menu.open(story)
	await wait_frames(1)
	check(menu.get_button(0).visible and menu.get_button(1).visible, "um botão para cada jogador")
	check(not menu.get_button(2).visible, "e nenhum para vaga vazia")
	check(menu.get_button(1).text.ends_with("Iniciante"), "começa como iniciante: %s" % menu.get_button(1).text)
	menu.get_button(1).pressed.emit()
	check(story.tutorial.get_level(1) == Tutorial.FAMILIAR, "o botão muda o nível")
	check(story.tutorial.get_level(0) == Tutorial.BEGINNER, "só daquele jogador")
	check(menu.get_button(1).text.ends_with("Familiarizado"), "e mostra o novo")
	check(menu.get_node("%DescriptionLabel").text == Tutorial.LEVEL_DESCRIPTIONS[Tutorial.FAMILIAR], "explicando o que muda")
	menu.close()


func _wait_for(condition: Callable, frames := 600) -> void:
	for _frame in frames:
		if condition.call():
			return
		await wait_frames(1)


func _create_story() -> Story:
	var story := Story.new()
	story.campaign = CampaignFixture.load_changed(func(files: Dictionary) -> void:
		files["checks/tests.json"] = _CHECKS.duplicate(true)
		files["maps/village.json"].entities[1].effects.append_array([{"check": "sneak"}, {"check": "poison"}])
	)
	story.heroes = {0: create_hero_sheet("warrior"), 1: create_hero_sheet("mage")}
	story.current_map = "village"
	add_child(story)
	return story
