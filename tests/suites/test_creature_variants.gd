extends TestSuite
## Criaturas da Sprint 11: variações de aparência sobre as mesmas folhas, magias de criatura, Vantagem
## Marcial, Fortitude Morta-Viva, rendição e criaturas grandes.

## Uma folha serve a várias criaturas: cada uma tem a sua cor e o seu tamanho.
func test_variants_share_a_sheet_with_their_own_look() -> void:
	var goblin := CreatureCatalog.find("goblin")
	var hobgoblin := CreatureCatalog.find("hobgoblin")
	check(hobgoblin.art.sheet == goblin.art.sheet, "o hobgoblin usa a folha do goblin")
	check(hobgoblin.get_tint() != Color.WHITE, "com outra cor")
	check(is_equal_approx(hobgoblin.get_scale(), 1.22), "e maior")
	check(goblin.get_tint() == Color.WHITE and goblin.get_scale() == 1.0, "o goblin fica como era")
	var visual := CreatureVisual.new()
	add_child(visual)
	visual.display(hobgoblin)
	check(is_equal_approx(visual.get_height(), hobgoblin.art.height * 1.22), "a altura acompanha")
	visual.free()


func test_every_creature_is_valid() -> void:
	var elements := JsonCatalog.new().load_from(CreatureCatalog.DIRECTORY, CreatureSchema.CREATURE)
	check(elements.size() >= 17, "%d criaturas" % elements.size())
	check(CreatureCatalog.find_problems(elements).is_empty(), "nenhum problema")


## Os números do bloco de estatísticas valem como estão: dificuldade, bônus e espaços.
func test_creature_spells_follow_the_stat_block() -> void:
	var acolyte := Combatant.from_creature("acolyte")
	var magic := acolyte.magic
	check(magic is CreatureMagic, "o acólito conjura")
	var flame := SpellCatalog.find("sacred_flame")
	var cure := SpellCatalog.find("cure_wounds")
	check(magic.get_difficulty(flame) == 12 and magic.get_attack_bonus(flame) == 4, "CD 12, +4")
	check(magic.get_modifier(cure) == 2, "Sabedoria +2")
	check(magic.get_max_level() == 1 and magic.get_slots_left(1) == 3, "três espaços de 1º nível")
	check(magic.is_ready("cure_wounds") and not magic.is_ready("fireball"), "só as suas magias")
	check(magic.find_problem(cure, 1).is_empty(), "sem ficha, sem problema de armadura")
	for _slot in 3:
		magic.spend_slot(1)
	check(not magic.find_problem(cure, 1).is_empty(), "os espaços acabam")
	check(Combatant.from_creature("goblin").magic == null, "um goblin não conjura")
	var fanatic := Combatant.from_creature("cult_fanatic")
	check(fanatic.magic.get_max_slots(2) == 3, "o fanático tem espaços de 2º nível")
	check(fanatic.magic.get_level() == 4, "e conjura como de 4º nível")


## Longe do herói, o acólito ataca com a Chama Sagrada, com a dificuldade dele.
func test_an_enemy_priest_casts_from_afar() -> void:
	var fixture := BattleFixture.new(["1.........a"], [_hero()])
	fixture.start(["acolyte_1", "hero_0"], [5])
	_finish_turn(fixture)
	var cast := fixture.last("cast")
	check(not cast.is_empty(), "conjura")
	check(cast.get("spell", "") == "sacred_flame", "a Chama Sagrada: %s" % cast.get("spell", ""))
	var saved := fixture.last("saved")
	check(saved.get("difficulty", 0) == 12, "o herói resiste contra 12")
	check(fixture.list_bad_sentences().is_empty(), "%s" % [fixture.list_bad_sentences()])


## Vantagem Marcial: 2d6 a mais quando um aliado está ao lado do alvo, uma vez por turno.
func test_martial_advantage_needs_an_ally_beside_the_target() -> void:
	var fixture := BattleFixture.new(["..h", ".1h", "..."], [_hero()])
	fixture.start(["hobgoblin_1", "hero_0", "hobgoblin_2"])
	fixture.play({"do": "attack", "strike": "longsword", "target": "hero_0"}, [19, 4, 3, 3])
	check(fixture.has("trait_used"), "usa a Vantagem Marcial")
	check(fixture.last("damaged").rolled == 4 + 1 + 6, "1d8+1 e mais 2d6")
	check(fixture.list_bad_sentences().is_empty(), "%s" % [fixture.list_bad_sentences()])

	var alone := BattleFixture.new(["h......", "1.....h"], [_hero()])
	alone.start(["hobgoblin_1", "hero_0", "hobgoblin_2"])
	alone.play({"do": "move", "to": Vector2i(1, 0)})
	alone.play({"do": "attack", "strike": "longsword", "target": "hero_0"}, [19, 4, 3, 3])
	check(not alone.has("trait_used"), "sem aliado ao lado, não")
	check(alone.last("damaged").rolled == 5, "só a espada")


## Fortitude Morta-Viva: o zumbi resiste e fica com 1 ponto, a não ser por luz ou crítico.
func test_zombies_get_up_unless_the_blow_is_radiant_or_critical() -> void:
	var fixture := BattleFixture.new(["1.z"], [_hero()])
	fixture.start(["hero_0", "zombie_1"])
	var zombie := fixture.find("zombie_1")
	hurt(zombie.vitality, 2)
	fixture.dice.load_values([10])
	BattleEffects.deal(fixture.battle, zombie, [Damage.new(3, Damage.SLASHING)])
	check(zombie.vitality.hit_points == 1 and zombie.is_present(), "levanta com 1 ponto")
	check(fixture.has("clung"), "e a luta conta")
	check(fixture.last("saved").difficulty == 8, "contra 5 mais o dano")

	fixture.dice.load_values([1])
	BattleEffects.deal(fixture.battle, zombie, [Damage.new(3, Damage.SLASHING)])
	check(not zombie.is_present(), "se falhar, cai")

	var lit := BattleFixture.new(["1.z"], [_hero()])
	lit.start(["hero_0", "zombie_1"])
	var other := lit.find("zombie_1")
	hurt(other.vitality, 2)
	lit.dice.load_values([20])
	BattleEffects.deal(lit.battle, other, [Damage.new(3, Damage.RADIANT)])
	check(not other.is_present() and not lit.has("saved"), "a luz radiante não deixa levantar")

	var struck := BattleFixture.new(["1.z"], [_hero()])
	struck.start(["hero_0", "zombie_1"])
	var third := struck.find("zombie_1")
	hurt(third.vitality, 2)
	struck.dice.load_values([20])
	BattleEffects.deal(struck.battle, third, [Damage.new(3, Damage.SLASHING, true)])
	check(not third.is_present(), "nem um acerto crítico")


## Quem pensa e perdeu a coragem larga as armas, se não tiver por onde fugir. Conta como vitória.
func test_cornered_humanoids_surrender() -> void:
	var fixture := BattleFixture.new(
		["#######", "#.....#", "#..1c.#", "#.....#", "#######"], [_hero()]
	)
	fixture.battle.flee_at = 0.5
	fixture.start(["cultist_1", "hero_0"])
	var cultist := fixture.find("cultist_1")
	hurt(cultist.vitality, 2)
	check(fixture.battle.is_routed(), "perdeu a coragem")
	_finish_turn(fixture)
	check(cultist.has_surrendered and cultist.has_left, "rende-se")
	check(fixture.battle.outcome == Battle.VICTORY, "é uma vitória")
	check(fixture.battle.count_surrendered() == 1, "contada")
	check(fixture.battle.get_experience() == 25, "e dá a experiência")
	check(fixture.list_bad_sentences().is_empty(), "%s" % [fixture.list_bad_sentences()])


func test_beasts_and_dull_giants_do_not_surrender() -> void:
	var fixture := BattleFixture.new(
		["1.w......", ".........", "......q.."], [_hero()]
	)
	fixture.battle.flee_at = 0.9
	fixture.start(["wolf_1", "hero_0", "ogre_1"])
	hurt(fixture.find("wolf_1").vitality, 1)
	hurt(fixture.find("ogre_1").vitality, 1)
	check(fixture.battle.is_routed(), "perderam a coragem")
	var wolf_problem := BattleActions.find_surrender_problem(fixture.battle, fixture.find("wolf_1"))
	check(not wolf_problem.is_empty(), "o lobo não se rende")
	var ogre_problem := BattleActions.find_surrender_problem(fixture.battle, fixture.find("ogre_1"))
	check(not ogre_problem.is_empty(), "o ogro, de pouca inteligência, também não")
	var hero_problem := BattleActions.find_surrender_problem(fixture.battle, fixture.find("hero_0"))
	check(not hero_problem.is_empty(), "nem os heróis")


## O ogro ocupa quatro casas e luta como os outros.
func test_large_creatures_take_more_room() -> void:
	var fixture := BattleFixture.new(["1.......", "........", "....q...", "........"], [_hero()])
	var ogre := fixture.find("ogre_1")
	check(ogre.size == 2, "duas casas de lado")
	fixture.start(["hero_0", "ogre_1"], [6])
	fixture.pass_to("ogre_1")
	_finish_turn(fixture)
	check(fixture.has("attacked") or fixture.has("moved"), "anda e ataca")
	for combatant in fixture.battle.get_present():
		check(not fixture.battle.grid.is_blocked(combatant.cell), "ninguém parado na parede")


## A campanha fica sabendo que algum inimigo se rendeu, e isso vale depois de gravar.
func test_the_story_remembers_a_surrender() -> void:
	var story := Story.new()
	story.campaign = CampaignFixture.load_changed()
	story.heroes = {0: create_hero_sheet("warrior")}
	story.current_map = "village"
	add_child(story)
	check(story.request_encounter("wolves"), "a luta começa")
	story.close_encounter("won", true)
	check(story.is_encounter("wolves", "surrendered"), "alguém se rendeu")
	check(story.is_encounter("wolves", "won") and story.is_encounter("wolves", "over"), "e venceu")
	var saved := story.save()
	var reader := SchemaReader.new()
	reader.read(saved, SaveFormat._STORY, "story")
	check(reader.problems.is_empty(), "o retrato confere: %s" % [reader.problems])
	saved.erase("surrendered")
	story.restore(saved)
	check(not story.is_encounter("wolves", "surrendered"), "um retrato antigo não tem rendição")
	check(story.is_encounter("wolves", "won"), "mas tem a vitória")
	story.free()


func _hero() -> CharacterSheet:
	var sheet := create_sheet_as("warrior", "human", {
		"strength": 14, "dexterity": 13, "constitution": 14
	})
	sheet.character_name = "Teste"
	return sheet


func _finish_turn(fixture: BattleFixture) -> void:
	var brain := BattleBrain.new()
	var actor := fixture.battle.get_current()
	for _command in BattleBrain.MAX_COMMANDS + 1:
		if fixture.battle.phase == Battle.Phase.ENDED or fixture.battle.get_current() != actor:
			return
		var problem := fixture.battle.execute(brain.choose(fixture.battle))
		if not problem.is_empty():
			check(false, "comando recusado: %s" % problem)
			fixture.battle.execute({"do": "end_turn"})
