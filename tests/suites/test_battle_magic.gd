extends TestSuite
## Conjuração durante a luta: espaços, alvos, áreas, efeitos, concentração e reações. Sem janelas.

## Com os bônus de um humano: 16 no atributo da classe e 14 em Constituição e Destreza.
const _KEY: Dictionary[String, String] = {
	"mage": Attributes.INTELLIGENCE, "cleric": Attributes.WISDOM, "warrior": Attributes.STRENGTH,
	"rogue": Attributes.CHARISMA,
}


func test_cantrip_attacks_and_costs_only_the_action() -> void:
	var fixture := _create(["mage"], ["........", "1....w..", "........"])
	var mage := fixture.find("hero_0")
	var wolf := fixture.find("wolf_1")
	# 8 + 5 contra a armadura 13 do lobo, e 6 de fogo.
	check(_cast(fixture, "fire_bolt", ["wolf_1"], 0, [8, 6]) == "", "conjura")
	check(fixture.last("attacked").hits and fixture.last("attacked").spell == "fire_bolt", "acerta")
	check(wolf.vitality.hit_points == 11 - 6, "1d10, sem somar o atributo")
	check(not mage.has_action and mage.magic.get_slots_left(1) == 2, "sem gastar espaço")
	check(_cast(fixture, "fire_bolt", ["wolf_1"]) == "Já usou a ação deste turno.", "uma por ação")


func test_cantrip_grows_at_the_fifth_level() -> void:
	var fixture := _create(["mage"], ["........", "1....x..", "........"], 5)
	_cast(fixture, "fire_bolt", ["orc_1"], 0, [15, 3, 4])
	check(fixture.last("damaged").amount == 7, "2d10 no quinto nível")
	check(Spell.new(_get_data("magic_missile")).get_dice("1d4+1", "", 1, 5) == "1d4+1", "só truques")


func test_critical_spell_doubles_the_dice() -> void:
	var fixture := _create(["cleric"], ["........", "1....x..", "........"])
	fixture.find("hero_0").magic.prepared.assign(["guiding_bolt"])
	_cast(fixture, "guiding_bolt", ["orc_1"], 1, [20, 1, 1, 1, 1, 1, 1, 1, 1])
	check(fixture.last("attacked").is_critical and fixture.last("damaged").amount == 8, "8d6")


func test_slots_run_out() -> void:
	var fixture := _create(["mage"], ["........", "1....x..", "........"])
	var mage := fixture.find("hero_0")
	mage.magic.prepared.assign(["magic_missile"])
	for use in 2:
		mage.has_action = true
		var darts: Array = ["orc_1", "orc_1", "orc_1"]
		check(_cast(fixture, "magic_missile", darts, 1, [1]) == "", "espaço %d" % use)
	mage.has_action = true
	check(_cast(fixture, "magic_missile", ["orc_1"], 1) == "Os espaços de nível 1 acabaram.", "fim")
	check(_cast(fixture, "sleep", [], 1, [], Vector2i(5, 1)) != "", "nem outra do mesmo nível")


func test_magic_missile_never_misses() -> void:
	var fixture := _create(["mage"], ["........", "1....x..", ".....w.."], 3)
	var mage := fixture.find("hero_0")
	mage.magic.prepared.assign(["magic_missile"])
	# O mesmo dado vale para todos os dardos (SRD, p. 96): 1d4+1 cada um.
	check(_cast(fixture, "magic_missile", ["orc_1", "orc_1", "wolf_1"], 1, [3]) == "", "reparte")
	check(not fixture.has("attacked") and not fixture.has("saved"), "sem teste nenhum")
	check(fixture.find("orc_1").vitality.hit_points == 15 - 8, "dois dardos")
	check(fixture.find("wolf_1").vitality.hit_points == 11 - 4, "um dardo")
	mage.has_action = true
	var darts := ["orc_1", "orc_1", "orc_1", "wolf_1"]
	check(_cast(fixture, "magic_missile", darts, 1) == "Alvos demais para essa magia.", "só três")
	check(_cast(fixture, "magic_missile", darts, 2, [1]) == "", "com um espaço maior, quatro")


func test_save_halves_the_damage_of_an_area() -> void:
	var fixture := _create(["mage"], [".......", "1x.....", ".w.....", "......."])
	fixture.find("hero_0").magic.prepared.assign(["burning_hands"])
	var command := {
		"do": "cast", "spell": "burning_hands", "slot": 1, "cell": Vector2i(2, 2)
	}
	var preview := BattleMagic.preview(fixture.battle, fixture.find("hero_0"), command)
	check(preview.targets.size() == 2 and preview.problem == "", "os dois no cone")
	# 3d6 = 11 uma só vez. O orc, com Destreza 12, tira 20 e passa; o lobo falha.
	check(fixture.play(command, [4, 4, 3, 1, 20]) == "", "conjura")
	var saves := fixture.list("saved")
	check(saves.size() == 2 and saves[0].difficulty == 13, "8 + 2 + 3")
	for save in saves:
		var target := fixture.find(save.combatant)
		var lost := target.vitality.max_hit_points - target.vitality.hit_points
		check(lost == (5 if save.passed else 11), "%s perdeu %d" % [target.name, lost])


func test_areas_have_the_right_shape() -> void:
	var fixture := _create(["mage"], [
		".........", ".........", ".........", ".........", "....1....", ".........", ".........",
		".........", "........x",
	], 5)
	var mage := fixture.find("hero_0")
	var expected := {
		# Cone de 15 pés: 1, 2 e 3 casas, mais ou menos, para cada lado.
		"burning_hands": [Vector2i(4, 0), 7],
		# Cubo de 15 pés: três por três.
		"thunderwave": [Vector2i(4, 0), 9],
		# Raio de 10 pés em volta de uma casa.
		"shatter": [Vector2i(4, 1), 12],
		"grease": [Vector2i(1, 1), 4],
	}
	for spell_id: String in expected:
		var cells := BattleArea.list_cells(
			fixture.battle, mage, SpellCatalog.find(spell_id), expected[spell_id][0]
		)
		check(cells.size() == expected[spell_id][1], "%s: %d casas" % [spell_id, cells.size()])
		check(not cells.has(mage.cell), "%s não pega quem conjura" % spell_id)
	var line := BattleArea.list_cells(
		fixture.battle, mage, SpellCatalog.find("lightning_bolt"), Vector2i(5, 5)
	)
	check(line.has(Vector2i(8, 8)) and not line.has(Vector2i(3, 3)), "a linha vai até a borda")


func test_walls_stop_an_area_and_fire_goes_around() -> void:
	var fixture := _create(["mage"], [
		"1........", ".........", "....#....", "....#....", "....#....", "........x",
	], 5)
	var mage := fixture.find("hero_0")
	var behind := Vector2i(5, 3)
	var aim := Vector2i(3, 3)
	var shatter := BattleArea.list_cells(
		fixture.battle, mage, SpellCatalog.find("shatter"), aim
	)
	var fireball := BattleArea.list_cells(
		fixture.battle, mage, SpellCatalog.find("fireball"), aim
	)
	check(not shatter.has(behind), "a parede protege")
	check(fireball.has(behind), "a bola de fogo contorna")
	check(not fireball.has(Vector2i(4, 3)), "e não entra na parede")


func test_evoker_spares_the_friends() -> void:
	var drawing: Array[String] = ["1......", ".......", "...2x..", ".......", "......."]
	var command := {"do": "cast", "spell": "shatter", "slot": 2, "cell": Vector2i(3, 2)}
	var fixture := _create(["mage", "warrior"], drawing, 3)
	fixture.find("hero_0").magic.prepared.assign(["shatter"])
	fixture.play(command, [5, 5, 5, 1])
	check(fixture.last("spared").targets == ["hero_1"], "poupa o guerreiro")
	var warrior := fixture.find("hero_1")
	check(warrior.vitality.hit_points == warrior.vitality.max_hit_points, "nenhum arranhão")
	check(fixture.find("orc_1").vitality.is_dead, "o orc não teve a mesma sorte")

	fixture = _create(["mage", "warrior"], drawing, 3)
	fixture.find("hero_0").sheet.growth.talents.erase("sculpt_spells")
	fixture.find("hero_0").magic.prepared.assign(["shatter"])
	fixture.play(command, [5, 5, 5, 1])
	warrior = fixture.find("hero_1")
	check(warrior.vitality.max_hit_points - warrior.vitality.hit_points == 15, "sem o talento, dói")


func test_resistances_and_immunities_count() -> void:
	var fixture := _create(["mage"], [".......", "1s.....", "......."])
	var mage := fixture.find("hero_0")
	mage.magic.cantrips.assign(["poison_spray", "acid_splash"])
	_cast(fixture, "poison_spray", ["skeleton_1"], 0, [2, 12])
	check(fixture.find("skeleton_1").vitality.hit_points == 13, "imune a veneno")
	fixture.find("skeleton_1").vitality.defenses.resistances.append(Damage.ACID)
	mage.has_action = true
	_cast(fixture, "acid_splash", ["skeleton_1"], 0, [5, 1])
	check(fixture.find("skeleton_1").vitality.hit_points == 13 - 2, "metade de 5")


func test_bonus_action_spell_allows_only_a_cantrip() -> void:
	var fixture := _create(["cleric", "warrior"], ["......", "12..x.", "......"])
	var cleric := fixture.find("hero_0")
	cleric.magic.prepared.assign(["healing_word", "guiding_bolt"])
	hurt(fixture.find("hero_1").vitality, 1)
	check(_cast(fixture, "healing_word", ["hero_1"], 1, [2]) == "", "cura com a bônus")
	# 1d4 = 2, Sabedoria 3 e Discípulo da Vida 2 + 1.
	check(fixture.find("hero_1").vitality.hit_points == 1 + 8, "com o dom do domínio")
	check(_cast(fixture, "guiding_bolt", ["orc_1"], 1).contains("só um truque"), "outra magia, não")
	check(_cast(fixture, "sacred_flame", ["orc_1"], 0, [3, 1]) == "", "um truque, sim")

	fixture = _create(["cleric", "warrior"], ["......", "12..x.", "......"])
	fixture.find("hero_0").magic.prepared.assign(["healing_word", "guiding_bolt"])
	hurt(fixture.find("hero_1").vitality, 1)
	_cast(fixture, "guiding_bolt", ["orc_1"], 1, [2])
	check(_cast(fixture, "healing_word", ["hero_1"], 1).contains("outra magia"), "nem na outra ordem")


func test_healing_wakes_the_fallen() -> void:
	var fixture := _create(["cleric", "warrior"], ["......", "12..x.", "......"])
	hurt(fixture.find("hero_1").vitality, 0)
	check(_cast(fixture, "cure_wounds", ["hero_1"], 1, [1]) == "", "cura quem caiu")
	check(fixture.last("healed").woke_up and fixture.find("hero_1").is_standing(), "acorda")
	fixture.find("hero_0").has_action = true
	check(_cast(fixture, "cure_wounds", ["hero_0"], 1) == "Já está com a vida cheia.", "sem gastar")
	check(_cast(fixture, "cure_wounds", ["orc_1"], 1) == "Só em um companheiro.", "nem no inimigo")


func test_spare_the_dying_needs_no_dice() -> void:
	var fixture := _create(["cleric", "warrior"], ["......", "12..x.", "......"])
	fixture.find("hero_0").magic.cantrips.assign(["spare_the_dying"])
	check(_cast(fixture, "spare_the_dying", ["hero_1"]) == "Só em quem está morrendo.", "de pé")
	hurt(fixture.find("hero_1").vitality, 0)
	var count := fixture.dice.count
	check(_cast(fixture, "spare_the_dying", ["hero_1"]) == "", "estabiliza")
	check(fixture.find("hero_1").vitality.is_stable, "fora de perigo")
	check(fixture.dice.count == count, "sem rolar")


func test_bless_adds_dice_to_attacks_and_saves() -> void:
	var fixture := _create(["cleric", "warrior"], ["......", "12x...", "......"])
	check(_cast(fixture, "bless", ["hero_0", "hero_1"], 1) == "", "abençoa os dois")
	var warrior := fixture.find("hero_1")
	check(warrior.vitality.boons.has("bless"), "o guerreiro")
	check(fixture.find("hero_0").magic.concentration.spell == "bless", "com concentração")
	fixture.pass_to("hero_1")
	fixture.play({"do": "attack", "strike": "longsword", "target": "orc_1"}, [5, 4, 1])
	var roll: Dictionary = fixture.last("attacked").roll
	check(roll.modifiers[-1] == {"reason": "Bênção", "value": 4}, "1d4 no ataque")
	check(warrior.create_save(Attributes.WISDOM).get_dice_texts() == ["Bênção +1d4"], "e ao resistir")


func test_damage_tests_the_concentration() -> void:
	var fixture := _create(["cleric", "warrior"], ["......", "12x...", "......"])
	var cleric := fixture.find("hero_0")
	_cast(fixture, "bless", ["hero_1"], 1)
	fixture.dice.load_values([10])
	BattleEffects.deal(fixture.battle, cleric, [Damage.new(4, Damage.FIRE)])
	check(fixture.last("saved").difficulty == 10, "a dificuldade mínima")
	check(fixture.find("hero_1").vitality.boons.has("bless"), "10 + 2 basta")
	# Um golpe de 24 exigiria 12.
	cleric.vitality.gain_temporary(30)
	fixture.dice.load_values([9])
	BattleEffects.deal(fixture.battle, cleric, [Damage.new(24, Damage.FIRE)])
	check(fixture.last("saved").difficulty == 12 and not fixture.last("saved").passed, "metade do dano")
	check(not fixture.find("hero_1").vitality.boons.has("bless"), "a bênção acaba")
	check(fixture.last("concentration_ended").name == "Bênção", "e todos ficam sabendo")
	check(fixture.battle.effects.is_empty(), "nada fica para trás")


func test_one_concentration_at_a_time() -> void:
	var fixture := _create(["cleric", "warrior"], ["......", "12x...", "......"])
	var cleric := fixture.find("hero_0")
	cleric.magic.prepared.assign(["shield_of_faith"])
	_cast(fixture, "bless", ["hero_1"], 1)
	fixture.pass_to("hero_1")
	fixture.pass_to("hero_0")
	var armor_class := fixture.find("hero_1").get_armor_class()
	_cast(fixture, "shield_of_faith", ["hero_1"], 1)
	check(not fixture.find("hero_1").vitality.boons.has("bless"), "a nova encerra a outra")
	check(fixture.find("hero_1").get_armor_class() == armor_class + 2, "+2 de armadura")
	fixture.dice.load_values([1])
	BattleEffects.deal(
		fixture.battle, cleric, [Damage.new(cleric.vitality.hit_points, Damage.FIRE)]
	)
	check(fixture.find("hero_1").get_armor_class() == armor_class, "cair também encerra")


func test_hold_person_paralyzes_until_a_save() -> void:
	var fixture := _create(["mage"], ["......", "1.x.w.", "......"], 3)
	var mage := fixture.find("hero_0")
	mage.magic.prepared.assign(["hold_person"])
	check(_cast(fixture, "hold_person", ["wolf_1"], 2).contains("tipo"), "só humanoides")
	check(_cast(fixture, "hold_person", ["orc_1"], 2, [2, 2]) == "", "conjura")
	var orc := fixture.find("orc_1")
	check(orc.conditions.has(Conditions.PARALYZED), "paralisado")
	fixture.dice.load_values([2])
	mage.has_action = true
	fixture.battle.execute({"do": "end_turn"})
	check(fixture.list("turn_skipped").any(
		func(fact: Dictionary) -> bool: return fact.combatant == "orc_1"
	), "perde a vez")
	check(orc.conditions.has(Conditions.PARALYZED), "não resistiu no fim do turno")
	fixture.dice.load_values([20])
	fixture.pass_to("orc_1")
	fixture.pass_to("hero_0")
	check(not orc.conditions.has(Conditions.PARALYZED), "resistiu")
	check(mage.magic.concentration.is_empty(), "não há mais no que se concentrar")


func test_sleep_takes_the_weakest_first() -> void:
	var fixture := _create(["mage"], ["........", "1...x.g.", "....s...", "........"])
	var mage := fixture.find("hero_0")
	mage.magic.prepared.assign(["sleep"])
	# 5d8 = 10: o goblin, com 7, dorme; o orc, com 15, não cabe; o esqueleto é morto-vivo.
	_cast(fixture, "sleep", [], 1, [2], Vector2i(5, 1))
	var goblin := fixture.find("goblin_1")
	check(goblin.conditions.has(Conditions.UNCONSCIOUS), "o goblin dorme")
	check(not fixture.find("orc_1").conditions.has(Conditions.UNCONSCIOUS), "o orc aguenta")
	check(not fixture.find("skeleton_1").conditions.has(Conditions.UNCONSCIOUS), "ossos não dormem")
	fixture.dice.load_values([1])
	BattleEffects.deal(fixture.battle, goblin, [Damage.new(1, Damage.FIRE)])
	check(not goblin.conditions.has(Conditions.UNCONSCIOUS), "o dano acorda")
	check(goblin.conditions.has(Conditions.PRONE), "ainda no chão")


func test_sleeper_can_be_shaken_awake() -> void:
	var fixture := _create(["mage", "warrior"], ["........", "12......", ".......g"])
	fixture.find("hero_0").magic.prepared.assign(["sleep"])
	hurt(fixture.find("hero_1").vitality, 2)
	_cast(fixture, "sleep", [], 1, [1], Vector2i(2, 1))
	check(fixture.find("hero_1").conditions.has(Conditions.UNCONSCIOUS), "o sono não escolhe lado")
	var mage := fixture.find("hero_0")
	check(mage.conditions.has(Conditions.UNCONSCIOUS) == false, "o mago ficou de fora")
	mage.has_action = true
	check(fixture.play({"do": "wake", "target": "hero_1"}) == "", "sacode")
	check(not fixture.find("hero_1").conditions.has(Conditions.UNCONSCIOUS), "acorda")


func test_elf_never_sleeps_by_magic() -> void:
	var sheet := _create_sheet("warrior", "elf")
	var fixture := _create(["mage"], ["........", "1......g"])
	var elf := BattleFixture.create_hero(1, sheet, 1)
	elf.cell = Vector2i(3, 0)
	fixture.battle.add(elf)
	hurt(elf.vitality, 1)
	fixture.find("hero_0").magic.prepared.assign(["sleep"])
	_cast(fixture, "sleep", [], 1, [8], Vector2i(4, 0))
	check(not elf.conditions.has(Conditions.UNCONSCIOUS), "elfos não dormem")


func test_misty_step_leaves_without_provoking() -> void:
	var fixture := _create(["mage"], ["........", "1x......", "....#..."], 3)
	var mage := fixture.find("hero_0")
	mage.magic.prepared.assign(["misty_step"])
	check(_cast(fixture, "misty_step", [], 2, [], Vector2i(4, 2)) == "Há um obstáculo ali.", "parede")
	check(_cast(fixture, "misty_step", [], 2, [], Vector2i(7, 1)) == "Longe demais.", "35 pés")
	check(_cast(fixture, "misty_step", [], 2, [], Vector2i(1, 1)).contains("alguém"), "no orc")
	check(_cast(fixture, "misty_step", [], 2, [], Vector2i(6, 1)) == "", "30 pés")
	check(mage.cell == Vector2i(6, 1) and not fixture.has("attacked"), "sem ataque de oportunidade")
	check(mage.has_action and not mage.has_bonus_action, "só a ação bônus")


func test_thunderwave_pushes_who_fails() -> void:
	var fixture := _create(["mage"], ["........", ".1x.....", "........"], 3)
	fixture.find("hero_0").magic.prepared.assign(["thunderwave"])
	_cast(fixture, "thunderwave", [], 1, [1, 1, 2], Vector2i(2, 1))
	check(fixture.last("pushed").to == Vector2i(4, 1), "10 pés para trás")
	fixture = _create(["mage"], ["........", ".1x#....", "........"], 3)
	fixture.find("hero_0").magic.prepared.assign(["thunderwave"])
	_cast(fixture, "thunderwave", [], 1, [1, 1, 2], Vector2i(2, 1))
	check(not fixture.has("pushed"), "a parede segura")


func test_ray_of_frost_slows_for_a_round() -> void:
	var fixture := _create(["mage"], ["........", "1....x..", "........"])
	fixture.find("hero_0").magic.cantrips.assign(["ray_of_frost"])
	_cast(fixture, "ray_of_frost", ["orc_1"], 0, [15, 1])
	fixture.pass_to("orc_1")
	check(fixture.find("orc_1").get_speed() == 20, "30 - 10")
	fixture.pass_to("hero_0")
	check(fixture.find("orc_1").get_speed() == 30, "até o próximo turno do mago")


func test_shocking_grasp_prevents_reactions() -> void:
	var fixture := _create(["mage"], ["........", "1x......", "........"])
	fixture.find("hero_0").magic.cantrips.assign(["shocking_grasp"])
	_cast(fixture, "shocking_grasp", ["orc_1"], 0, [15, 1])
	fixture.facts.clear()
	fixture.play({"do": "move", "to": Vector2i(0, 0)})
	fixture.play({"do": "move", "to": Vector2i(4, 0)})
	check(not fixture.has("attacked"), "sai de perto sem ataque")


func test_guiding_bolt_helps_one_attack() -> void:
	var fixture := _create(["cleric", "warrior"], ["......", "12x...", "......"])
	fixture.find("hero_0").magic.prepared.assign(["guiding_bolt"])
	_cast(fixture, "guiding_bolt", ["orc_1"], 1, [15, 1])
	fixture.pass_to("hero_1")
	var warrior := fixture.find("hero_1")
	var orc := fixture.find("orc_1")
	var strike := warrior.find_strike("longsword")
	var preview := BattleAttacks.preview(fixture.battle, warrior, strike, orc)
	check(preview.advantages == ["Alvo: Raio Guiador"], "%s" % [preview.advantages])
	fixture.play({"do": "attack", "strike": "longsword", "target": "orc_1"}, [1])
	preview = BattleAttacks.preview(fixture.battle, warrior, strike, orc)
	check(preview.advantages.is_empty(), "só o próximo ataque")
	check(fixture.battle.effects.is_empty(), "e o efeito acaba")


func test_invisibility_ends_with_an_attack() -> void:
	var fixture := _create(["mage", "warrior"], ["......", "12x...", "......"], 3)
	fixture.find("hero_0").magic.prepared.assign(["invisibility"])
	_cast(fixture, "invisibility", ["hero_1"], 2)
	var warrior := fixture.find("hero_1")
	check(warrior.conditions.has(Conditions.INVISIBLE), "some")
	fixture.pass_to("hero_1")
	fixture.play({"do": "attack", "strike": "longsword", "target": "orc_1"}, [10, 12, 1])
	check(fixture.last("attacked").roll.advantages == ["Invisibilidade"], "o ataque tem vantagem")
	check(not warrior.conditions.has(Conditions.INVISIBLE), "e o revela")
	check(fixture.find("hero_0").magic.concentration.is_empty(), "o mago volta a ficar livre")


func test_grease_slows_and_trips() -> void:
	var fixture := _create(["mage"], ["1.......", "........", "......x."])
	fixture.find("hero_0").magic.prepared.assign(["grease"])
	check(_cast(fixture, "grease", [], 1, [1], Vector2i(3, 1)) == "", "perto do orc")
	check(fixture.battle.zones.size() == 1 and fixture.battle.zones[0].cells.size() == 4, "2 por 2")
	fixture.battle.execute({"do": "end_turn"})
	var reach := BattleMoves.find_reach(fixture.battle, fixture.find("orc_1"))
	check(reach[Vector2i(4, 2)].cost == 15, "a gordura custa o dobro")
	fixture.dice.load_values([2])
	fixture.play({"do": "move", "to": Vector2i(3, 2)})
	var orc := fixture.find("orc_1")
	check(orc.conditions.has(Conditions.PRONE) and orc.cell == Vector2i(4, 2), "cai ao entrar")


func test_spirit_guardians_follow_and_hurt() -> void:
	var fixture := _create(["cleric"], [
		".........", ".........", "1......x.", ".........", ".........",
	], 5)
	var cleric := fixture.find("hero_0")
	cleric.magic.prepared.assign(["spirit_guardians"])
	_cast(fixture, "spirit_guardians", [], 3)
	fixture.dice.load_values([1])
	fixture.play({"do": "move", "to": Vector2i(4, 2)})
	check(fixture.battle.zones[0].cells.has(Vector2i(7, 2)), "os espíritos acompanham")
	check(not fixture.has("damaged"), "a área chegar não fere")
	fixture.dice.load_values([1, 4, 4, 4, 10])
	fixture.battle.execute({"do": "end_turn"})
	check(fixture.last("damaged").amount == 12, "começar o turno ali, sim: 3d8")
	check(cleric.vitality.hit_points == cleric.vitality.max_hit_points, "quem conjura, nunca")
	BattleSpells.drop_concentration(fixture.battle, cleric)
	check(fixture.battle.zones.is_empty(), "acaba com a concentração")


func test_spiritual_weapon_fights_with_the_bonus_action() -> void:
	var fixture := _create(["cleric"], [
		"...........", "1....x....x", "...........",
	], 3)
	var cleric := fixture.find("hero_0")
	check(_cast(fixture, "spiritual_weapon", ["orc_1"], 2, [15, 4]) == "", "surge e ataca")
	check(fixture.last("damaged").amount == 7, "1d8 + Sabedoria")
	check(cleric.has_action and not cleric.has_bonus_action, "com a ação bônus")
	check(_cast(fixture, "sacred_flame", ["orc_1"], 0, [1, 20]) == "", "sobra a ação para um truque")
	fixture.pass_to("orc_1")
	fixture.pass_to("hero_0")
	check(fixture.play({"do": "weapon", "target": "orc_2"}).contains("alcança"), "longe demais")
	check(fixture.play({"do": "weapon", "target": "orc_1"}, [15, 8]) == "", "ataca de novo")
	check(fixture.find("orc_1").vitality.is_dead, "11 de dano")
	check(cleric.magic.concentration.is_empty(), "sem concentração")


func test_shield_is_offered_only_when_it_helps() -> void:
	var fixture := _create(["mage"], ["......", "1x....", "......"])
	var mage := fixture.find("hero_0")
	mage.magic.prepared.assign(["shield"])
	var armor_class := mage.get_armor_class()
	fixture.pass_to("orc_1")
	var attack := {"do": "attack", "strike": "greataxe", "target": "hero_0"}
	# O orc tem +5: um total igual à armadura acerta, e o Escudo barra.
	fixture.play(attack, [armor_class - 5])
	check(fixture.last("cast").spell == "shield", "reage sozinho, sem jogador")
	check(not fixture.last("attacked").hits, "o acerto vira erro")
	check(fixture.last("attacked").armor_class == armor_class + 5, "a armadura nova aparece")
	check(mage.magic.get_slots_left(1) == 1 and not mage.has_reaction, "gasta espaço e reação")
	check(mage.get_armor_class() == armor_class + 5, "dura até o próximo turno")
	fixture.pass_to("hero_0")
	check(mage.get_armor_class() == armor_class, "e acaba")
	fixture.pass_to("orc_1")
	fixture.facts.clear()
	fixture.play(attack, [20, 1])
	check(not fixture.has("cast"), "um 20 acerta de qualquer jeito")


func test_player_may_refuse_the_shield() -> void:
	var fixture := _create(["mage"], ["......", "1x....", "......"])
	var mage := fixture.find("hero_0")
	mage.player = 0
	mage.magic.prepared.assign(["shield"])
	fixture.pass_to("orc_1")
	fixture.play(
		{"do": "attack", "strike": "greataxe", "target": "hero_0"},
		[mage.get_armor_class() - 5, 1]
	)
	check(fixture.battle.phase == Battle.Phase.REACTION, "a luta espera")
	check(fixture.battle.reaction.kind == "shield", "pela resposta")
	fixture.battle.answer_reaction(false)
	check(fixture.last("attacked").hits and mage.magic.get_slots_left(1) == 2, "sofre o golpe")
	check(fixture.battle.phase == Battle.Phase.TURN, "e a luta continua")


func test_dispel_ends_spells_on_someone() -> void:
	var fixture := _create(["mage", "warrior"], ["......", "12x...", "......"], 5)
	var mage := fixture.find("hero_0")
	mage.magic.prepared.assign(["dispel_magic", "mage_armor", "hold_person"])
	check(_cast(fixture, "dispel_magic", ["orc_1"], 3) == "Não há magia nele.", "nada a encerrar")
	var orc := fixture.find("orc_1")
	_cast(fixture, "hold_person", ["orc_1"], 2, [2])
	mage.has_action = true
	_cast(fixture, "dispel_magic", ["orc_1"], 3)
	check(not orc.conditions.has(Conditions.PARALYZED), "a paralisia acaba")
	check(mage.magic.concentration.is_empty(), "e a concentração também")


func test_revivify_needs_a_diamond() -> void:
	var fixture := _create(["cleric", "warrior"], ["......", "12x...", "......"], 5)
	var warrior := fixture.find("hero_1")
	warrior.vitality.destroy()
	warrior.death_round = 1
	check(_cast(fixture, "revivify", ["hero_1"], 3) == "Falta diamante.", "o material custa caro")
	fixture.find("hero_0").pack.add("diamond")
	check(_cast(fixture, "revivify", ["hero_1"], 3) == "", "com ele, conjura")
	check(warrior.is_standing() and warrior.vitality.hit_points == 1, "volta com 1 de vida")
	check(not fixture.find("hero_0").pack.has("diamond"), "o diamante se gasta")


func test_mage_armor_and_aid_last_beyond_the_battle() -> void:
	var sheet := _create_sheet("mage")
	sheet.character_name = "Lia"
	var state := Hero.new(sheet)
	state.grow_alone()
	state.magic.prepared.assign(["mage_armor"])
	var fixture := BattleFixture.new([".....w"])
	var mage := Combatant.from_hero(
		0, sheet, state.vitality, state.pack, state.magic, state.talent_uses
	)
	mage.player = Combatant.NO_PLAYER
	fixture.battle.add(mage)
	fixture.start(["hero_0", "wolf_1"])
	var armor_class := mage.get_armor_class()
	check(_cast(fixture, "mage_armor", ["hero_0"], 1) == "", "conjura em si")
	state.leave_battle()
	check(state.get_armor_class() == armor_class + 3, "continua depois da luta")

	var next := BattleFixture.new([".....w"])
	next.battle.add(Combatant.from_hero(
		0, sheet, state.vitality, state.pack, state.magic, state.talent_uses
	))
	check(BattleSpells.list_on(next.battle, next.find("hero_0")) == ["mage_armor"], "e na próxima")


func test_battle_end_drops_short_spells() -> void:
	var sheet := _create_sheet("cleric")
	var state := Hero.new(sheet)
	state.grow_alone()
	state.magic.concentration = {"spell": "bless", "level": 1}
	state.vitality.boons.add("bless", "Bênção", {"attack_die": "1d4"}, {"duration": "minute"})
	state.leave_battle()
	check(not state.vitality.boons.has("bless"), "um minuto passa rápido")
	check(state.magic.concentration.is_empty(), "e a concentração se vai")


func test_every_battle_spell_can_be_cast() -> void:
	for spell in SpellCatalog.get_all():
		if not spell.is_for_battle() or spell.time == SpellSchema.REACTION:
			continue
		var class_id: String = spell.classes[0]
		var fixture := _create([class_id, "warrior"], [
			".........", ".........", ".2.......", "..1x.....", ".........", ".........",
		], 5)
		fixture.dice.is_clamped = true
		var caster := fixture.find("hero_0")
		caster.magic.cantrips.append(spell.id)
		caster.magic.prepared.append(spell.id)
		caster.pack.add("diamond")
		var friend := fixture.find("hero_1")
		_set_up_for(spell, caster, friend, fixture)
		var command := _choose_command(fixture, caster, spell)
		check(not command.is_empty(), "%s: ninguém serve de alvo" % spell.id)
		if not command.is_empty():
			var problem := fixture.play(command, [3])
			check(problem.is_empty(), "%s: %s" % [spell.id, problem])
			check(fixture.has("cast"), "%s: não foi conjurada" % spell.id)
			check(
				fixture.facts.size() > fixture.list("cast").size(), "%s: não fez nada" % spell.id
			)
			BattleSpells.drop_concentration(fixture.battle, caster)
			for bad in fixture.list_bad_sentences():
				check(false, "%s: %s" % [spell.id, bad])


## Lutas inteiras, com cada um no piloto automático e alguns comandos ao acaso no meio.
func test_random_battles_keep_the_rules() -> void:
	var parties: Array[Array] = [
		["mage"], ["cleric"], ["warrior", "mage"], ["cleric", "rogue"], ["mage", "mage"],
		["warrior", "rogue", "mage", "cleric"],
	]
	var cast: Dictionary[String, bool] = {}
	for run in 60:
		var random := RandomNumberGenerator.new()
		random.seed = run
		var party := parties[run % parties.size()]
		var fixture := _create_random(party, 1 + run % 5, run)
		var battle := fixture.battle
		var brain := BattleBrain.new()
		var refusals := 0
		for _step in 3000:
			if battle.phase == Battle.Phase.ENDED:
				break
			var actor := battle.get_current()
			var command := brain.choose(battle)
			if random.randf() < 0.15:
				command = _choose_random(battle, actor, random)
			if not battle.execute(command).is_empty():
				refusals += 1
				battle.execute({"do": "death_save" if actor.vitality.is_dying else "end_turn"})
			_check_state(battle, run)
		check(battle.phase == Battle.Phase.ENDED, "a luta %d não acaba" % run)
		check(refusals == 0, "a luta %d recusou %d comandos" % [run, refusals])
		for fact in fixture.list("cast"):
			cast[fact.spell] = true
	check(cast.size() >= 12, "poucas magias foram usadas: %s" % [cast.keys()])


## Magia, talento ou fim do turno, entre o que a luta aceita agora.
func _choose_random(
	battle: Battle, actor: Combatant, random: RandomNumberGenerator
) -> Dictionary:
	var options: Array[Dictionary] = [{"do": "end_turn"}]
	for spell in BattleMagic.list_spells(actor):
		for slot in actor.magic.list_slots_for(spell):
			var command := {"do": "cast", "spell": spell.id, "slot": slot}
			if BattleMagic.needs_cell(spell):
				command.cell = battle.grid.area.position + Vector2i(
					random.randi() % battle.grid.area.size.x, random.randi() % battle.grid.area.size.y
				)
			else:
				var targets := BattleMagic.list_targets(battle, actor, spell)
				command.targets = targets.map(
					func(one: Combatant) -> String: return one.id
				).slice(0, 1)
			options.append(command)
	for talent in BattleTalents.list_active(actor):
		options.append({"do": "talent", "talent": talent.id})
	options = options.filter(
		func(command: Dictionary) -> bool: return battle.find_problem(command).is_empty()
	)
	if options.is_empty():
		return {"do": "death_save"}
	return options[random.randi() % options.size()]


func _check_state(battle: Battle, run: int) -> void:
	var cells: Dictionary[Vector2i, String] = {}
	for one in battle.get_present():
		var vitality := one.vitality
		if vitality.hit_points < 0 or vitality.hit_points > vitality.max_hit_points:
			check(false, "luta %d: vida %d" % [run, vitality.hit_points])
		for cell in BattleGrid.list_cells(one.cell, one.size):
			if cells.has(cell) and one.vitality.hit_points > 0:
				check(false, "luta %d: %s na casa de %s" % [run, one.id, cells[cell]])
			if battle.grid.is_blocked(cell):
				check(false, "luta %d: %s na parede" % [run, one.id])
			cells[cell] = one.id
		if one.magic == null or one.magic.concentration.is_empty():
			continue
		if not one.is_able():
			check(false, "luta %d: %s se concentra sem poder" % [run, one.id])
	for effect in battle.effects:
		if effect.get("is_concentration", false):
			if battle.find(effect.source).magic.concentration.get("spell", "") != effect.spell:
				check(false, "luta %d: %s dura sem concentração" % [run, effect.spell])


func _create_random(party: Array, level: int, run: int) -> BattleFixture:
	var sheets: Array[CharacterSheet] = []
	for class_id: String in party:
		sheets.append(_create_sheet(class_id))
		sheets[-1].character_name = "Herói %d" % sheets.size()
	var enemies := "gwsxb"
	var drawing: Array[String] = [
		"............", "..1...#..a..", "..2...#...b.", "......,.....", "..3..,,..c..", "..4..o...d..",
		"............",
	]
	for index in 4:
		var mark := "." if index >= party.size() + mini(level, 2) - 1 else enemies[(run + index) % 5]
		for row in drawing.size():
			drawing[row] = drawing[row].replace("abcd"[index], "ABCD"[index])
		for row in drawing.size():
			drawing[row] = drawing[row].replace("ABCD"[index], mark)
	var fixture := BattleFixture.new(drawing, sheets, level)
	fixture.battle.roller = DiceRoller.new(DiceSource.from_seed(run))
	fixture.battle.start()
	return fixture


## Deixa alguém precisando da magia.
func _set_up_for(
	spell: Spell, caster: Combatant, friend: Combatant, fixture: BattleFixture
) -> void:
	if spell.has_effect("heal"):
		hurt(friend.vitality, 3)
	if spell.has_effect("stabilize"):
		hurt(friend.vitality, 0)
	if spell.has_effect("cure"):
		friend.conditions.add(Conditions.POISONED)
	if spell.has_effect("revive"):
		friend.vitality.destroy()
		friend.death_round = fixture.battle.round_number
	if spell.has_effect("dispel"):
		BattleSpells.grant(
			fixture.battle, caster, SpellCatalog.find("bane"), 1, fixture.find("orc_1"),
			SpellCatalog.find("bane").get_effect("grant")
		)
		fixture.facts.clear()


func _choose_command(fixture: BattleFixture, caster: Combatant, spell: Spell) -> Dictionary:
	var command := {"do": "cast", "spell": spell.id, "slot": spell.level}
	if BattleMagic.needs_cell(spell):
		command.cell = Vector2i(5, 3) if spell.has_effect("teleport") else Vector2i(3, 3)
		return command
	var targets := BattleMagic.list_targets(fixture.battle, caster, spell)
	command.targets = targets.map(func(one: Combatant) -> String: return one.id).slice(0, 1)
	return {} if targets.is_empty() else command


func _get_data(spell_id: String) -> Dictionary:
	return SpellCatalog.find(spell_id)._data


func _cast(
	fixture: BattleFixture, spell: String, targets: Array, slot := 0, values: Array[int] = [],
	cell := Vector2i.MAX
) -> String:
	var command := {"do": "cast", "spell": spell, "slot": slot, "targets": targets}
	if cell != Vector2i.MAX:
		command.cell = cell
	return fixture.play(command, values)


func _create_sheet(class_id: String, race_id := "human") -> CharacterSheet:
	return create_sheet_as(class_id, race_id, {
		_KEY[class_id]: 15, Attributes.CONSTITUTION: 13, Attributes.DEXTERITY: 13
	})


## Os heróis agem primeiro, na ordem.
func _create(classes: Array[String], drawing: Array[String], level := 1) -> BattleFixture:
	var sheets: Array[CharacterSheet] = []
	for index in classes.size():
		sheets.append(_create_sheet(classes[index]))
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
