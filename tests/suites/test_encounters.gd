extends TestSuite
## Encontros na campanha: composição, como começam e terminam, recompensa e volta no tempo.

var _story: Story
var _events: Array[GameEvent] = []


func _ready() -> void:
	GameEvents.published.connect(func(event: GameEvent) -> void: _events.append(event))


func _exit_tree() -> void:
	CampaignFixture.clear()


func test_party_size_and_difficulty_choose_the_enemies() -> void:
	_begin({"enemies": [
		{"creature": "wolf", "count": [1, 2, 3, 4], "story": [1, 1, 2, 2]},
		{"creature": "orc", "count": [0, 0, 1, 1], "challenge": [1, 1, 1, 2], "spot": "plaza_center"},
		{"creature": "giant_rat", "count": [1, 1, 1, 1], "round": 3},
	]})
	var encounter: Dictionary = _story.campaign.encounters.wolves
	for case: Array in [
		[1, Difficulty.ADVENTURE, "wolf rat"], [2, Difficulty.ADVENTURE, "wolf wolf rat"],
		[4, Difficulty.ADVENTURE, "wolf wolf wolf wolf orc rat"],
		[4, Difficulty.STORY, "wolf wolf orc rat"], [2, Difficulty.CHALLENGE, "wolf wolf orc rat"],
	]:
		var enemies := EncounterPlan.list_enemies(encounter, case[0], case[1])
		var names := " ".join(PackedStringArray(enemies.map(
			func(enemy: Dictionary) -> String: return enemy.creature.trim_prefix("giant_")
		)))
		check(names == case[2], "%d em %s: %s" % [case[0], case[1], names])
	var orc := EncounterPlan.list_enemies(encounter, 3, Difficulty.ADVENTURE)[3]
	check(orc.spot == "plaza_center" and orc.round == 1, "o orc tem o próprio lugar")
	check(EncounterPlan.get_experience(encounter, 2, Difficulty.ADVENTURE) == 125, "soma a experiência")


func test_broken_encounters_are_refused() -> void:
	for case: Array in [
		[{"enemies": []}, "ao menos um item"],
		[{"enemies": [{"creature": "dragon", "count": [1, 1, 1, 1]}]}, "não existe a criatura"],
		[{"enemies": [{"creature": "wolf", "count": [1, 1, 1]}]}, "o mínimo é 4"],
		[{"enemies": [{"creature": "wolf", "count": [0, 1, 1, 1]}]}, "ninguém para enfrentar com 1"],
		[
			{"enemies": [{"creature": "wolf", "count": [1, 1, 1, 1], "round": 2}]},
			"ninguém para enfrentar",
		],
		[
			{"enemies": [
				{"creature": "wolf", "count": [1, 1, 1, 8]}, {"creature": "orc", "count": [1, 1, 1, 1]}
			]},
			"mais de 8 inimigos com 4",
		],
		[
			{"enemies": [{"creature": "wolf", "count": [1, 1, 1, 1], "spot": "moon"}]},
			"não tem o ponto 'moon'",
		],
		[{"goal": {"defeat": "boss"}}, "nenhum inimigo é do grupo 'boss'"],
		[{"goal": {"win": true}}, "goal"],
		[{"when": null}, "when"],
		[{"ambush": true}, "precisa de 'visible'"],
		[{"if": [{"class": "mage"}]}, "não podem citar um personagem"],
		[{"surprised_if": [{"flag": "moon"}]}, "cria a marca 'moon'"],
		[{"on_avoid": [{"start_quest": "moon"}]}, "não existe 'moon'"],
		[{"on_victory": [{"avoid_encounter": "moon"}]}, "não existe 'moon' em encounters"],
		[
			{"objects": [{
				"object": "moon", "action": "Empurrar", "damage": "1d6", "type": "fire",
				"save": "dexterity", "difficulty": 10,
			}]},
			"não existe o objeto 'moon'",
		],
		[{"flee_at": 100}, "flee_at"],
		[{"enemies": [{"creature": "bandit", "npc": "moon", "count": [1, 1, 1, 1]}]}, "'moon' em npcs"],
		[{"enemies": [{"creature": "bandit", "npc": "ana", "count": [1, 1, 2, 2]}]}, "uma pessoa só"],
		[{"on_avoid": [{"rest": "nap", "id": "x"}]}, "rest"],
		[{"if": [{"rested": "moon", "is": true}]}, "nada permite o descanso 'moon'"],
	]:
		var problems := _find_problems(case[0])
		check(
			problems.any(func(problem: String) -> bool: return case[1] in problem),
			"%s: %s" % [case[0], problems]
		)
	var files := CampaignFixture.create_files()
	files["encounters/wolves.json"].erase("when")
	check("nada começa este encontro" in "".join(_load_problems(files)), "precisa de um começo")


func test_encounter_is_fought_where_the_party_is() -> void:
	_begin({})
	check(_story.request_encounter("wolves"), "no mapa certo")
	_begin({})
	_story.current_map = "elsewhere"
	check(not _story.request_encounter("wolves"), "em outro mapa, não")


func test_victory_pays_once() -> void:
	_begin({
		"reward": {"gold": 5, "experience": 10, "items": [{"id": "fang"}]},
		"on_victory": [{"journal": "Vencemos."}],
	})
	check(_story.is_encounter("wolves", "pending"), "ainda não aconteceu")
	_story.request_encounter("wolves")
	check(not _story.request_encounter("wolves"), "um de cada vez")
	_story.close_encounter("won")
	_story.close_encounter("won")
	check(_story.is_encounter("wolves", "won") and _story.is_encounter("wolves", "over"), "vencido")
	check(_count(GameEvent.ENCOUNTER_RESOLVED) == 1, "resolvido uma vez")
	check(_story.get_journal() == ["Vencemos."], "consequência escrita na campanha")
	var rewards := _story.get_rewards()
	check(rewards.size() == 1 and rewards[0].gold == 5, "uma recompensa")
	check(rewards[0].experience == 60, "metade dos dois lobos e o bônus do encontro")
	check(not _story.request_encounter("wolves"), "não se repete")


func test_peaceful_solution_is_worth_the_same() -> void:
	_begin({"on_avoid": [{"journal": "Em paz."}], "on_victory": [{"journal": "Vencemos."}]})
	for _time in 2:
		_story.apply([{"avoid_encounter": "wolves"}])
	check(_story.is_encounter("wolves", "avoided") and _story.is_encounter("wolves", "over"), "evitado")
	check(_story.get_rewards().size() == 1, "uma recompensa")
	check(_story.get_rewards()[0].experience == 50, "com a experiência de quem lutaria")
	check(_story.get_journal() == ["Em paz."], "só a consequência da paz")
	check(not _story.request_encounter("wolves"), "e a luta não acontece mais")


func test_retreat_leaves_the_encounter_open() -> void:
	_begin({"on_retreat": [{"journal": "Fugimos."}]})
	_story.request_encounter("wolves")
	_story.close_encounter("fled")
	check(_story.is_encounter("wolves", "fled") and not _story.is_encounter("wolves", "over"), "fugiu")
	check(_story.get_rewards().is_empty(), "sem recompensa")
	check(_story.request_encounter("wolves"), "pode voltar")
	_story.close_encounter("won")
	check(_story.is_encounter("wolves", "won"), "e vencer")


func test_conditions_see_the_outcome() -> void:
	_begin({})
	for state: String in ["won", "avoided", "fled", "over"]:
		check(not _story.is_met([{"encounter": "wolves", "is": state}]), "antes: %s" % state)
	check(_story.is_met([{"encounter": "wolves", "is": "pending"}]), "antes: pendente")
	_story.apply([{"start_encounter": "wolves"}])
	check(_story.get_current_encounter() == "wolves", "um efeito também começa")
	_story.close_encounter("won")
	check(_story.is_met([{"encounter": "wolves", "is": "over"}]), "depois")


func test_master_cannot_decide_a_battle() -> void:
	_begin({"on_victory": [{"set_flag": "free"}, {"journal": "Vencemos."}]})
	var desk := MasterDesk.new(_story)
	check(not desk.act([{"avoid_encounter": "wolves"}]).is_empty(), "evitar é dos jogadores")
	check("depende do encontro" in "".join(desk.act([{"journal": "Vencemos."}])), "a vitória também")
	check(desk.act([{"start_encounter": "wolves"}]).is_empty(), "pedir, pode")
	check(_story.get_current_encounter() == "wolves", "e a história confere")


## Uma escolha que só uma luta abre não é beco sem saída: dá para insistir.
func test_reach_follows_the_encounters() -> void:
	var files := CampaignFixture.create_files()
	files["quests/rescue.json"].objectives = [
		{"id": "win", "text": "Vença.", "goal": {"overcome": "wolves"}},
		{"id": "after", "text": "Siga.", "done_when": {
			"event": "encounter_resolved", "encounter": "wolves", "outcome": "won",
		}},
	]
	check(_load_problems(files).is_empty(), "aceita: %s" % [_load_problems(files)])


func test_restore_goes_back_in_time() -> void:
	_begin({"reward": {"gold": 5}, "on_victory": [{"journal": "Vencemos."}]})
	_story.apply([{"start_quest": "rescue"}])
	var hero := _story.get_hero(0)
	hero.vitality.take([Damage.new(3, Damage.FIRE)])
	hero.vitality.conditions.exhaustion = 1
	var saved := _story.save()
	var picture := _story.get_snapshot()
	check(PlainData.is_plain(saved), "só dados simples")

	_story.request_encounter("wolves")
	hero.vitality.take([Damage.new(100, Damage.FIRE)])
	_story.use_object("box", 0, _story.heroes[0])
	_story.close_encounter("won")
	check(_story.get_snapshot() != picture and hero.vitality.is_dead, "muita coisa mudou")

	_story.restore(saved)
	check(_story.get_snapshot() == picture, "e tudo voltou")
	check(hero.vitality.hit_points == hero.vitality.max_hit_points - 3, "com a vida de antes")
	check(not hero.vitality.is_dead and hero.vitality.conditions.exhaustion == 1, "vivo e cansado")
	check(_story.request_encounter("wolves"), "a luta pode acontecer de novo")
	_story.close_encounter("won")
	check(_story.get_rewards().size() == 1, "com uma recompensa só")
	_story.restore(saved)
	check(_story.get_snapshot() == picture, "o mesmo retrato serve mais de uma vez")


func test_fallen_heroes_get_up_after_the_battle() -> void:
	_begin({})
	var fallen := _story.get_hero(0)
	fallen.vitality.take([Damage.new(fallen.vitality.hit_points, Damage.FIRE)])
	fallen.vitality.conditions.add(Conditions.POISONED, "x")
	fallen.leave_battle()
	check(fallen.vitality.hit_points == 1 and fallen.vitality.conditions.get_all().is_empty(), "acorda")
	var dead := _story.get_hero(1)
	dead.vitality.take([Damage.new(100, Damage.FIRE)])
	dead.leave_battle()
	check(dead.vitality.hit_points == 1 and dead.vitality.conditions.exhaustion == 1, "volta exausto")
	var test := D20Test.for_skill(dead.sheet, Skills.STEALTH)
	dead.vitality.conditions.affect_check(test)
	check(test.get_stance() == D20Test.Stance.DISADVANTAGE, "e sente isso nos testes")


## As regras do descanso: dados de vida no curto; vida, metade dos dados e um nível de exaustão no
## longo.
func test_rests_follow_the_rules() -> void:
	_begin({})
	var hero := _story.get_hero(0)
	hero.sheet.level = 3
	hero.vitality = Vitality.for_sheet(hero.sheet)
	var maximum := hero.vitality.max_hit_points
	var roller := DiceRoller.new(LoadedDice.new([4]))
	check(not hero.needs_rest(Hero.SHORT_REST) and not hero.needs_rest(Hero.LONG_REST), "inteiro")
	hurt(hero.vitality, maximum - 1)
	check(not hero.needs_rest(Hero.SHORT_REST), "um arranhão não gasta um dado")
	check(hero.needs_rest(Hero.LONG_REST), "mas uma noite o cura")
	hurt(hero.vitality, 1)
	var gain := 4 + hero.sheet.get_modifier(Attributes.CONSTITUTION)
	var healed := hero.take_short_rest(roller, "a", 0)
	check(healed == gain * 3 and hero.get_hit_dice_left() == 0, "três dados: %d" % healed)
	check(not hero.needs_rest(Hero.SHORT_REST), "sem dados, sem descanso curto")
	hero.vitality.conditions.exhaustion = 2
	var copy := Hero.new(hero.sheet)
	copy.load_dict(JSON.parse_string(JSON.stringify(hero.to_dict())))
	check(copy.get_hit_dice_left() == 0 and copy.vitality.conditions.exhaustion == 2, "grava tudo")
	hero.take_long_rest()
	check(hero.vitality.hit_points == maximum, "vida inteira")
	check(hero.vitality.conditions.exhaustion == 1, "um nível a menos")
	check(hero.get_hit_dice_left() == 1, "metade dos dados, ao menos um")
	hero.vitality.take([Damage.new(200, Damage.FIRE)])
	check(not hero.needs_rest(Hero.LONG_REST), "dormir não traz ninguém de volta")


## Um efeito descansa o grupo uma vez por identificador, mesmo que a conversa se repita.
func test_rest_effect_happens_once() -> void:
	_begin({"on_avoid": [{"rest": "long", "id": "inn"}]})
	for player in 2:
		hurt(_story.get_hero(player).vitality, 2)
	var saved := _story.save()
	_story.apply([{"rest": "long", "id": "inn", "meal": true}])
	for player in 2:
		var vitality := _story.get_hero(player).vitality
		check(vitality.hit_points == vitality.max_hit_points, "o grupo inteiro")
		hurt(vitality, 2)
	_story.apply([{"rest": "long", "id": "inn", "meal": true}])
	check(_story.get_hero(0).vitality.hit_points == 2, "uma vez")
	check(_count(GameEvent.HEROES_RESTED) == 1, "e um aviso")
	_story.restore(saved)
	check(not _story.is_met([{"rested": "inn", "is": true}]), "voltar no tempo devolve o descanso")
	check(not MasterDesk.new(_story).act([{"rest": "long", "id": "gift"}]).is_empty(), "nem o mestre dá")


## A luta usa uma cópia: nada do que acontece na partida muda a ficha escolhida.
func test_match_sheet_is_a_copy() -> void:
	var sheet := create_sheet_as("rogue", "halfling", {"dexterity": 15})
	sheet.choose_skill(Skills.STEALTH)
	var copy := sheet.create_copy()
	check(copy.to_dict() == sheet.to_dict(), "igual")
	copy.level = 3
	copy.hit_points = 1
	copy.lower_attribute("dexterity")
	copy.drop_skill(Skills.STEALTH)
	check(sheet.level == 1 and sheet.hit_points == sheet.get_max_hit_points(), "nível e vida")
	check(sheet.get_base_attribute("dexterity") == 15 and sheet.has_skill(Skills.STEALTH), "o resto")


func _begin(change: Dictionary) -> void:
	var files := CampaignFixture.create_files()
	files["encounters/wolves.json"].merge(change, true)
	# Algo precisa citar a marca, para ela existir.
	files["dialogues/ana.json"].nodes[1].effects = [{"set_flag": "free"}]
	CampaignFixture.save(files)
	var loader := CampaignLoader.new()
	if is_instance_valid(_story):
		_story.free()
	_story = Story.new()
	_story.campaign = loader.load_from(CampaignFixture.DIRECTORY)
	check(_story.campaign != null, "campanha de teste: %s" % [loader.problems])
	for player in 2:
		_story.heroes[player] = create_sheet_as("warrior", "human", {})
	add_child(_story)
	GameEvents.publish(GameEvent.MAP_ENTERED, {"map": "village", "entry": "start"})
	_events.clear()


func _find_problems(change: Dictionary) -> Array[String]:
	var files := CampaignFixture.create_files()
	files["encounters/wolves.json"].merge(change, true)
	return _load_problems(files)


func _load_problems(files: Dictionary) -> Array[String]:
	CampaignFixture.save(files)
	var loader := CampaignLoader.new()
	loader.load_from(CampaignFixture.DIRECTORY)
	return loader.problems


func _count(type: String) -> int:
	return _events.filter(func(event: GameEvent) -> bool: return event.type == type).size()
