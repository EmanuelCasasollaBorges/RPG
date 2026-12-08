extends TestSuite
## O que se vê e se escolhe de magias e talentos em uma luta: menus, miras, registro e efeitos.

const _CLASSES: Array[String] = ["warrior", "rogue", "mage", "cleric"]

var _hud: BattleHud
var _story: Story
var _keeper: EncounterKeeper
var _events: Array[GameEvent] = []


func _ready() -> void:
	GameEvents.published.connect(func(event: GameEvent) -> void: _events.append(event))


func _exit_tree() -> void:
	BattleStage.is_instant = false
	BattleStage.is_automatic = false
	NextAdventure.campaign_directory = "res://campaigns/missing_villager"
	CampaignFixture.clear()


func test_menu_groups_spells_by_the_slot_they_spend() -> void:
	var fixture := _create(["mage"], ["........", "1....x..", "........"], 3)
	var mage := fixture.find("hero_0")
	mage.magic.prepared.assign(["magic_missile", "shield", "mage_armor", "misty_step"])
	var magic := _find(BattleMenu.create(fixture.battle), "talents/spellbook")
	var names: Array = magic.options.map(func(one: Dictionary) -> String: return one.name)
	check(names == ["Truques", "Espaço de nível 1", "Espaço de nível 2"], "%s" % [names])
	check(magic.text == "Espaços: nível 1: 4 de 4, nível 2: 2 de 2.", magic.text)
	var first := _list_spells(magic.options[1])
	check(first == ["mage_armor", "magic_missile"], "nível 1, sem a reação: %s" % [first])
	var second := _list_spells(magic.options[2])
	check("magic_missile" in second and "mage_armor" not in second, "só a que cresce: %s" % [second])
	check(magic.options[2].options[second.find("magic_missile")].count == 4, "um dardo a mais")


func test_menu_explains_what_cannot_be_cast() -> void:
	var fixture := _create(["mage"], ["........", "1....x..", "........"])
	var mage := fixture.find("hero_0")
	mage.magic.prepared.assign(["magic_missile"])
	mage.magic.spend_slot(1)
	mage.magic.spend_slot(1)
	var magic := _find(BattleMenu.create(fixture.battle), "talents/spellbook")
	check(magic.problem.is_empty(), "ainda há truques")
	check("acabaram" in magic.options[1].problem, "sem espaço: %s" % magic.options[1].problem)
	mage.has_action = false
	magic = _find(BattleMenu.create(fixture.battle), "talents/spellbook")
	check(magic.problem == "Já usou a ação deste turno.", magic.problem)


func test_who_has_no_magic_has_no_menu() -> void:
	var fixture := _create(["warrior"], ["...", "1x.", "..."])
	var options := BattleMenu.create(fixture.battle)
	check(_find(options, "talents/spellbook").is_empty(), "guerreiro humano")
	var talents := _find(options, "bonus")
	check(talents.options.size() == 1 and "Recuperar" in talents.options[0].name, "tem o fôlego")
	var elf := create_hero_sheet("warrior", "elf")
	elf.character_name = "Lia"
	var sheets: Array[CharacterSheet] = [elf]
	fixture = BattleFixture.new(["...", "1x.", "..."], sheets, 1)
	fixture.start(["hero_0", "orc_1"])
	var magic := _find(BattleMenu.create(fixture.battle), "talents/spellbook")
	check(magic.options.all(func(one: Dictionary) -> bool: return one.has("spell")), "o truque direto")


## Todo desenho existe, e toda opção diz algo, em todas as classes e níveis.
func test_every_option_has_an_icon_and_a_text() -> void:
	for class_id in _CLASSES:
		for level: int in [1, 3, 5]:
			var fixture := _create([class_id], [".......", "1...x..", "......."], level)
			var hero := fixture.find("hero_0")
			if hero.magic != null:
				_prepare_all(hero)
			for option in _flatten(BattleMenu.create(fixture.battle)):
				var has_drawing: bool = option.has("letter") or ResourceLoader.exists(
					CommandOption.get_icon_path(option.icon)
				)
				check(has_drawing, "%s: desenho de %s" % [class_id, option.name])
				check(not option.text.is_empty(), "%s: texto de %s" % [class_id, option.name])
				check("%" not in option.text and "<null>" not in option.text, option.text)


func test_every_look_is_known() -> void:
	for spell in SpellCatalog.get_all():
		var look := spell.look
		for part: Array in [
			[look.projectile, SpellArt.PROJECTILES], [look.impact, SpellArt.IMPACTS],
			[look.area, SpellArt.AREAS], [look.aura, SpellArt.AURAS],
		]:
			check(part[0].is_empty() or part[0] in part[1], "%s: %s" % [spell.id, part[0]])
		check(Color.html_is_valid(look.color), "%s: cor" % spell.id)
		check(not look.impact.is_empty() or not look.area.is_empty(), "%s mostra algo" % spell.id)
		if spell.is_for_battle():
			check(look.area.is_empty() == spell.area.is_empty(), "%s: área" % spell.id)


## Um menu é refeito a cada toque: o que ele cria precisa sumir junto.
func test_menus_leave_nothing_in_memory() -> void:
	var before := Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)
	for option: Dictionary in [
		{"icon": "attack", "problem": ""}, {"icon": "", "letter": "2", "problem": ""},
	]:
		CommandOption.new(option).free()
	var after := Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)
	check(after == before, "sobraram %d nós" % (after - before))


func test_several_targets_are_picked_one_by_one() -> void:
	var fixture := _create(["cleric", "warrior"], [".........", "12.......", ".....x..."])
	fixture.find("hero_0").magic.prepared.assign(["bless"])
	var aim := TargetAim.new(fixture.battle, _find_spell(fixture, "bless", 1))
	check(aim.confirm().is_empty() and aim.get_picks().size() == 1, "falta escolher")
	check(aim.describe().text.begins_with("Alvo 2 de 3."), aim.describe().text)
	var first := aim.get_picks()[0]
	check(aim.get_target() != first, "o cursor passa ao próximo")
	check(aim.undo() and aim.get_picks().is_empty(), "volta atrás")
	check(not aim.undo(), "e depois ao menu")
	aim.confirm()
	aim.point_at(fixture.find(aim.get_picks()[0]).cell)
	check("só em quem escolheu" in aim.describe().text, "avisa que encerra")
	var command := aim.confirm()
	check(command.targets.size() == 1, "com menos do que podia")
	check(fixture.play(command) == "", "e a luta aceita")


func test_everyone_picked_casts_at_once() -> void:
	var fixture := _create(["cleric", "warrior"], [".........", "12.......", ".....x..."])
	fixture.find("hero_0").magic.prepared.assign(["bless"])
	var aim := TargetAim.new(fixture.battle, _find_spell(fixture, "bless", 1))
	aim.confirm()
	var command := aim.confirm()
	check(command.get("targets", []).size() == 2, "só há dois no grupo: %s" % [command])


func test_the_same_target_takes_several_darts() -> void:
	var fixture := _create(["mage"], ["........", "1....x..", ".....w.."])
	fixture.find("hero_0").magic.prepared.assign(["magic_missile"])
	var aim := TargetAim.new(fixture.battle, _find_spell(fixture, "magic_missile", 1))
	var first := aim.get_target()
	aim.confirm()
	check(aim.describe().marks[first] == "×1", "conta: %s" % [aim.describe().marks])
	aim.confirm()
	check(aim.describe().marks[first] == "×2", "de novo no mesmo")
	aim.step(Vector2i.RIGHT)
	var command := aim.confirm()
	check(command.targets == [first, first, aim.get_target()], "%s" % [command.targets])


func test_area_warns_about_friends_and_empty_places() -> void:
	var fixture := _create(["mage", "warrior"], [
		"...........", "1..........", "......2x...", "...........", "...........",
	], 5)
	var mage := fixture.find("hero_0")
	mage.magic.prepared.assign(["fireball", "burning_hands"])
	var aim := AreaAim.new(fixture.battle, _find_spell(fixture, "fireball", 3))
	check(aim.cursor == fixture.find("orc_1").cell, "começa no inimigo")
	var shown := aim.describe()
	check("Orc" in shown.text and not shown.highlight.area.is_empty(), shown.text)
	check(shown.marks["orc_1"].ends_with("%"), "com a chance")
	# O mago desta versão é um evocador: do segundo nível em diante, poupa os companheiros.
	check(shown.marks["hero_1"] == "0%", "e quem será poupado")
	check("A salvo: " in shown.text, "pelo nome: %s" % shown.text)
	var cone := AreaAim.new(fixture.battle, _find_spell(fixture, "burning_hands", 1))
	cone.point_at(mage.cell + Vector2i.DOWN)
	check(cone.describe().problem == "Não atinge ninguém.", cone.describe().problem)
	check(cone.confirm().is_empty(), "e não gasta o espaço à toa")
	fixture = _create(["mage", "warrior"], ["......", "12x...", "......"])
	fixture.find("hero_0").magic.prepared.assign(["burning_hands"])
	cone = AreaAim.new(fixture.battle, _find_spell(fixture, "burning_hands", 1))
	shown = cone.describe()
	check("Cuidado: também atinge Caio" in shown.text, "sem o talento, avisa: %s" % shown.text)


func test_teleport_shows_where_it_reaches() -> void:
	var fixture := _create(["mage"], ["........#.", "1....x..#.", "........#."], 3)
	fixture.find("hero_0").magic.prepared.assign(["misty_step"])
	var aim := AreaAim.new(fixture.battle, _find_spell(fixture, "misty_step", 2))
	var places: Array = aim.describe().highlight.reach
	check(Vector2i(4, 1) in places and Vector2i(5, 1) not in places, "casas livres")
	check(Vector2i(8, 1) not in places, "nunca na parede")
	aim.point_at(Vector2i(6, 0))
	check(aim.describe().problem.is_empty(), "a 9 metros")
	check(fixture.play(aim.confirm()) == "" and fixture.find("hero_0").cell == Vector2i(6, 0), "vai")


func test_reactions_say_what_they_do() -> void:
	var fixture := _create(["mage"], ["....", "1x..", "...."])
	var mage := fixture.find("hero_0")
	mage.magic.prepared.assign(["shield"])
	mage.player = 0
	fixture.play({"do": "end_turn"})
	var strike := fixture.find("orc_1").get_strikes()[0]
	# 13 contra a armadura 12: o escudo transforma o acerto em erro.
	fixture.play({"do": "attack", "strike": strike.id, "target": "hero_0"}, [8])
	check(fixture.battle.phase == Battle.Phase.REACTION, "a luta espera")
	var options := BattleMenu.create_reaction(fixture.battle)
	check("Escudo" in options[0].name and "Orc" in options[0].text, "%s" % [options[0]])
	check("espaço" in options[0].text.to_lower(), "diz o custo: %s" % options[0].text)
	fixture.battle.answer_reaction(true)
	check(not fixture.last("attacked").hits, "e protege")


## Todo fato de magia tem uma frase completa ou é mudo de propósito.
func test_every_magic_fact_has_a_sentence_or_is_silent() -> void:
	var seen: Dictionary[String, bool] = {}
	for run in 24:
		var sheets: Array[CharacterSheet] = []
		for class_id: String in [["mage", "cleric"], ["cleric", "rogue"], ["mage", "warrior"]][run % 3]:
			sheets.append(create_hero_sheet(class_id))
			sheets[-1].character_name = "Herói %d" % sheets.size()
		var fixture := BattleFixture.new(
			["..........", "1...o..s.x", "2...o..s.w", "........g."], sheets, 3 + run % 3
		)
		for index in sheets.size():
			if fixture.find("hero_%d" % index).magic != null:
				_prepare_all(fixture.find("hero_%d" % index))
		fixture.battle.roller = DiceRoller.new(DiceSource.from_seed(run))
		fixture.battle.start()
		var brain := BattleBrain.new()
		for _command in 300:
			if fixture.battle.phase == Battle.Phase.ENDED:
				break
			if fixture.battle.execute(brain.choose(fixture.battle)) != "":
				fixture.battle.execute({"do": "end_turn"})
		for fact in fixture.facts:
			seen[fact.what] = true
		for problem in fixture.list_bad_sentences():
			check(false, problem)
	for what: String in ["cast", "talent_used", "weapon_ended", "effect_ended"]:
		check(seen.has(what), "as lutas mostraram %s" % what)


func test_sentences_name_targets_and_slots() -> void:
	var fixture := _create(["mage"], ["........", "1....x..", ".....w.."], 3)
	fixture.find("hero_0").magic.prepared.assign(["magic_missile"])
	fixture.play({
		"do": "cast", "spell": "magic_missile", "slot": 2, "targets": ["orc_1", "orc_1", "wolf_1"]
	}, [1])
	var line := BattleTexts.describe(fixture.battle, fixture.last("cast"))
	check(
		line == "Bia conjura Mísseis Mágicos em Orc 1 e Lobo 1, com um espaço de nível 2.", line
	)


## Uma luta no mapa, com os botões: abre o menu, lê os detalhes, mira e conjura.
func test_player_casts_with_the_buttons() -> void:
	await _open(["mage"], 5)
	var mage := _find_hero(0)
	mage.magic.prepared.assign(["fireball", "magic_missile"])
	await _pass_to(0)
	await _choose("talents/spellbook")
	await _choose("3")
	check(_hud._get_option().spell.id == "fireball", "a do nível vem primeiro")
	await press(0, JOY_BUTTON_Y)
	check(_hud._details_panel.visible, "Y mostra a descrição")
	var texts: Array = _hud._details.get_children().map(func(one: Label) -> String: return one.text)
	check(texts[0] == "Bola de Fogo" and texts.size() >= 5, "%s" % [texts])
	await press(0, JOY_BUTTON_Y)
	check(not _hud._details_panel.visible, "e esconde")
	await press(0, JOY_BUTTON_A)
	check(_hud._aim is AreaAim, "pede o lugar")
	await press(0, JOY_BUTTON_B)
	check(_hud._aim == null and _hud._get_option().spell.id == "fireball", "voltar não gasta nada")
	await press(0, JOY_BUTTON_A)
	_events.clear()
	await press(0, JOY_BUTTON_A)
	await wait_frames(5)
	check(mage.magic.get_slots_left(3) == 1, "gasta o espaço")
	var casts := _events.filter(
		func(event: GameEvent) -> bool: return event.type == GameEvent.BATTLE_CAST
	)
	check(casts.size() == 1 and casts[0].data.spell == "fireball", "o som da magia tem um evento")
	check(_hud.get_log().any(func(line: String) -> bool: return "conjura Bola de Fogo" in line), "log")


## Luta de verdade, com as animações, para nada ficar para trás no mapa.
func test_effects_leave_nothing_behind() -> void:
	await _open(["cleric", "mage"], 5)
	var view: BattleMagicView = _keeper.get_stage().get_node("MagicView")
	for index in 2:
		_prepare_all(_find_hero(index))
	await _pass_to(0)
	BattleStage.is_instant = false
	Engine.time_scale = 12.0
	var foe: Combatant = _get_battle().get_opponents(_find_hero(0))[0]
	for command: Dictionary in [
		{"do": "cast", "spell": "spirit_guardians", "slot": 3},
		{"do": "cast", "spell": "spiritual_weapon", "slot": 2, "targets": [foe.id]},
	]:
		_find_hero(0).has_action = true
		_find_hero(0).has_bonus_action = true
		_find_hero(0).has_cast_spell = false
		_find_hero(0).has_cast_bonus = false
		foe.vitality.grow(200)
		foe.vitality.heal(200)
		var problem := _get_battle().find_problem(command)
		check(problem.is_empty(), "%s: %s" % [command.spell, problem])
		_hud._send(command)
		await _wait_turn()
	check(view._zones.size() == 1, "a área acompanha quem a chamou")
	check(view._weapons.size() == 1, "a arma espera no ar")
	Engine.time_scale = 1.0
	BattleStage.is_instant = true
	BattleStage.is_automatic = true
	_hud._send({"do": "end_turn"})
	for _frame in 3000:
		if _keeper.get_summary().visible:
			break
		await wait_frames(1)
	check(_keeper.get_summary().visible, "a luta acaba")
	_keeper.get_stage().close()
	await wait_frames(3)
	check(view.get_child_count() == 0 and view._auras.is_empty(), "e o mapa fica limpo")


func _open(classes: Array[String], level: int) -> void:
	_events.clear()
	BattleStage.is_instant = true
	BattleStage.is_automatic = false
	party_classes = classes
	var devices: Array[int] = []
	devices.assign(range(classes.size()))
	var world := await open_fixture(devices, func(files: Dictionary) -> void:
		files["encounters/wolves.json"].spot = "plaza_corner"
	)
	_story = world.get_node("Story")
	_keeper = world.get_node("EncounterKeeper")
	_hud = _keeper.get_stage().get_hud()
	_story.dice.source = DiceSource.from_seed(3)
	for player: int in _story.heroes:
		var hero := _story.get_hero(player)
		hero.sheet.experience = Progression.get_experience_for(level)
		hero.grow_alone()
		hero.take_long_rest()
	check(_story.request_encounter("wolves"), "a luta começa")
	await _wait_turn()


func _wait_turn() -> void:
	for _frame in 2000:
		await wait_frames(1)
		if _hud.is_asking() or _keeper.get_summary().visible:
			return
	check(false, "ninguém recebeu a vez")


func _pass_to(player: int) -> void:
	for _turn in 20:
		if _get_battle().get_current().player == player:
			return
		_hud._send({"do": "end_turn"})
		await _wait_turn()


func _get_battle() -> Battle:
	return _keeper.get_stage().get_battle()


func _find_hero(player: int) -> Combatant:
	return _get_battle().find("hero_%d" % player)


func _choose(mark: String) -> void:
	for _step in 14:
		var option := _hud._get_option()
		if option.icon == mark or option.get("letter", "") == mark:
			break
		await press(0, JOY_BUTTON_DPAD_RIGHT)
	await press(0, JOY_BUTTON_A)


func _prepare_all(hero: Combatant) -> void:
	for spell in SpellCatalog.get_all():
		if hero.sheet.character_class.id in spell.classes and not spell.is_cantrip():
			if spell.level <= hero.magic.get_max_level():
				hero.magic.book.append(spell.id)
				hero.magic.prepared.append(spell.id)


func _create(classes: Array[String], drawing: Array[String], level := 1) -> BattleFixture:
	var sheets: Array[CharacterSheet] = []
	for index in classes.size():
		sheets.append(create_hero_sheet(classes[index]))
		sheets[index].character_name = ["Bia", "Caio"][index]
	var fixture := BattleFixture.new(drawing, sheets, level)
	var order: Array[String] = []
	for index in classes.size():
		order.append("hero_%d" % index)
	for combatant in fixture.battle.get_all():
		if not combatant.is_hero():
			order.append(combatant.id)
	fixture.start(order)
	return fixture


func _find(options: Array[Dictionary], icon: String) -> Dictionary:
	for option in options:
		if option.icon == icon:
			return option
	return {}


func _list_spells(group: Dictionary) -> Array:
	return group.options.map(func(one: Dictionary) -> String: return one.spell.id)


func _find_spell(fixture: BattleFixture, spell_id: String, slot: int) -> Dictionary:
	for option in _flatten(BattleMenu.create(fixture.battle)):
		if option.has("spell") and option.spell.id == spell_id and option.command.slot == slot:
			return option
	check(false, "%s no menu" % spell_id)
	return {}


func _flatten(options: Array) -> Array[Dictionary]:
	var all: Array[Dictionary] = []
	for option: Dictionary in options:
		all.append(option)
		if option.has("options"):
			all.append_array(_flatten(option.options))
	return all
