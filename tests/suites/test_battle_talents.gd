extends TestSuite
## Talentos de classe durante a luta. Sem janelas.

## Com os bônus de um humano: 16 no atributo da classe e 14 em Constituição e Destreza.
const _KEY: Dictionary[String, String] = {
	"mage": Attributes.INTELLIGENCE, "cleric": Attributes.WISDOM, "warrior": Attributes.STRENGTH,
	"rogue": Attributes.CHARISMA,
}


func test_second_wind_heals_once() -> void:
	var fixture := _create(["warrior"], ["......", "1....x", "......"], 2)
	var warrior := fixture.find("hero_0")
	var command := {"do": "talent", "talent": "second_wind"}
	check(fixture.play(command) == "Já está com a vida cheia.", "sem desperdício")
	hurt(warrior.vitality, 2)
	check(fixture.play(command, [6]) == "", "usa")
	check(warrior.vitality.hit_points == 2 + 6 + 2, "1d10 + nível")
	check(warrior.has_action and not warrior.has_bonus_action, "com a ação bônus")
	fixture.pass_to("orc_1")
	fixture.pass_to("hero_0")
	check(fixture.play(command).begins_with("Já usou"), "só volta com um descanso")


func test_action_surge_gives_another_action() -> void:
	var fixture := _create(["warrior"], ["......", "1x....", "......"], 2)
	var surge := {"do": "talent", "talent": "action_surge"}
	var attack := {"do": "attack", "strike": "longsword", "target": "orc_1"}
	check(fixture.play(surge) == "Antes, use a ação deste turno.", "guarda para depois")
	fixture.play(attack, [1])
	check(fixture.play(attack) != "", "a ação acabou")
	check(fixture.play(surge) == "", "surto")
	check(fixture.play(attack, [1]) == "", "ataca de novo")
	check(fixture.play(surge) != "", "uma vez por descanso")


func test_extra_attack_at_the_fifth_level() -> void:
	var fixture := _create(["warrior"], ["......", "1x....", "......"], 5)
	var attack := {"do": "attack", "strike": "longsword", "target": "orc_1"}
	check(fixture.play(attack, [1]) == "" and fixture.play(attack, [1]) == "", "dois ataques")
	check(fixture.play(attack) != "", "e só")
	fixture.play({"do": "talent", "talent": "action_surge"})
	check(fixture.play(attack, [1]) == "" and fixture.play(attack, [1]) == "", "com o surto, quatro")


func test_champion_is_critical_with_19() -> void:
	for level: int in [2, 3]:
		var fixture := _create(["warrior"], ["......", "1x....", "......"], level)
		fixture.play({"do": "attack", "strike": "longsword", "target": "orc_1"}, [19, 1, 1])
		check(fixture.last("attacked").is_critical == (level == 3), "no nível %d" % level)


func test_fighting_styles_change_the_numbers() -> void:
	var sheet := _create_sheet("warrior")
	var sword := func() -> Attack: return Attack.with_weapon(sheet, "longsword")
	check(sword.call().get_damage_text() == "1d8+3 cortante", "sem estilo")
	sheet.growth.style = Growth.DUELING
	check(sword.call().get_damage_text() == "1d8+5 cortante", "Duelo, mesmo de escudo")
	sheet.growth.style = Growth.ARCHERY
	check(Attack.with_weapon(sheet, "longbow").test.get_total_modifier() == 2 + 2 + 2, "Arquearia")
	check(sword.call().test.get_total_modifier() == 5, "só de longe")
	sheet.growth.style = Growth.TWO_WEAPONS
	check(
		Attack.with_weapon(sheet, "shortsword", false, true).get_damage_text()
		== "1d6+3 perfurante", "Duas Armas"
	)
	sheet.growth.style = Growth.GREAT_WEAPON
	# O 2 e o 1 são rolados de novo, uma só vez: saem 5 e 1.
	var roller := DiceRoller.new(LoadedDice.new([2, 1, 5, 1]))
	var damage := Attack.with_weapon(sheet, "greatsword").roll_damage(roller, "golpe")
	check(damage.amount == 5 + 1 + 3, "Armas Grandes: %d" % damage.amount)


func test_protection_gives_disadvantage() -> void:
	var fixture := _create(["warrior", "mage"], ["......", "12x...", "......"])
	fixture.find("hero_0").sheet.growth.style = Growth.PROTECTION
	fixture.pass_to("orc_1")
	var attack := {"do": "attack", "strike": "greataxe", "target": "hero_1"}
	fixture.play(attack, [20, 3])
	check(fixture.last("attacked").roll.disadvantages == ["Proteção"], "o escudo atrapalha")
	check(not fixture.last("attacked").hits, "e o 20 não vale")
	check(not fixture.find("hero_0").has_reaction, "gasta a reação")
	fixture.pass_to("hero_0")
	fixture.find("hero_0").sheet.equipment.take(Equipment.OFF_HAND)
	fixture.pass_to("orc_1")
	fixture.play(attack, [2])
	check(fixture.last("attacked").roll.disadvantages.is_empty(), "sem escudo, não há como")


func test_sneak_attack_needs_an_opening() -> void:
	var drawing: Array[String] = ["......", "1x2...", "......"]
	var attack := {"do": "attack", "strike": "shortsword", "target": "orc_1"}
	var fixture := _create(["rogue", "warrior"], drawing)
	fixture.play(attack, [15, 1, 4])
	check(fixture.last("talent_used").talent == "sneak_attack", "com um aliado ao lado")
	# 1d6 = 1, Destreza 2 e mais 1d6 = 4.
	check(fixture.last("damaged").amount == 7, "%d" % fixture.last("damaged").amount)
	fixture.facts.clear()
	fixture.find("hero_0").has_action = true
	fixture.play(attack, [15, 1])
	check(not fixture.has("talent_used"), "uma vez por turno")

	fixture = _create(["rogue"], ["......", "1x....", "......"])
	fixture.play(attack, [15, 1])
	check(not fixture.has("talent_used"), "sozinho e sem vantagem, não")
	fixture.find("orc_1").conditions.add(Conditions.RESTRAINED)
	fixture.find("hero_0").has_action = true
	fixture.play(attack, [15, 14, 1, 1])
	check(fixture.has("talent_used"), "com vantagem, sim")

	fixture = _create(["rogue", "warrior"], drawing)
	fixture.find("hero_0").conditions.add(Conditions.POISONED)
	fixture.play(attack, [15, 14, 1])
	check(not fixture.has("talent_used"), "com desvantagem, nunca")


func test_sneak_attack_grows_and_doubles_with_a_critical() -> void:
	var fixture := _create(["rogue", "warrior"], ["......", "1x2...", "......"], 5)
	# 2d6 da espada, e os 3d6 furtivos em dobro.
	fixture.play(
		{"do": "attack", "strike": "shortsword", "target": "orc_1"}, [20, 1, 1, 1, 1, 1, 1, 1, 1]
	)
	var dexterity := fixture.find("hero_0").sheet.get_modifier(Attributes.DEXTERITY)
	check(fixture.last("damaged").amount == 2 + dexterity + 6, "%s" % fixture.last("damaged"))


func test_sneak_attack_works_in_a_reaction() -> void:
	var fixture := _create(["rogue", "warrior"], [".......", "1x2....", "......."])
	fixture.play({"do": "attack", "strike": "shortsword", "target": "orc_1"}, [15, 1, 1])
	fixture.pass_to("orc_1")
	fixture.facts.clear()
	fixture.dice.load_values([15, 1, 1])
	fixture.play({"do": "move", "to": Vector2i(1, 0)})
	fixture.play({"do": "move", "to": Vector2i(4, 0)})
	check(fixture.list("talent_used").size() == 1, "é outro turno")


func test_cunning_action_uses_the_bonus_action() -> void:
	var dash := {"do": "dash", "bonus": true}
	var fixture := _create(["rogue"], ["......", "1....x", "......"], 1)
	check(fixture.play(dash) != "", "no primeiro nível, não")
	fixture = _create(["rogue"], ["......", "1....x", "......"], 2)
	var rogue := fixture.find("hero_0")
	check(fixture.play(dash) == "" and rogue.get_movement_left() == 60, "corre com a bônus")
	check(rogue.has_action, "e ainda age")
	rogue.has_bonus_action = true
	check(fixture.play({"do": "disengage", "bonus": true}) == "", "desengaja")


func test_fast_hands_use_common_items() -> void:
	var fixture := _create(["rogue"], ["......", "1...x.", "......"], 3)
	var rogue := fixture.find("hero_0")
	rogue.pack.add("acid")
	hurt(rogue.vitality, 1)
	var drink := {"do": "use_item", "item": "healing_potion", "target": "hero_0", "bonus": true}
	check(fixture.play(drink) != "", "poções, não")
	var throw := {"do": "use_item", "item": "acid", "target": "orc_1", "bonus": true}
	check(fixture.play(throw, [15, 1]) == "", "um frasco, sim")
	check(rogue.has_action and not rogue.has_bonus_action, "com a ação bônus")


func test_uncanny_dodge_halves_the_damage() -> void:
	var fixture := _create(["rogue"], ["......", "1x....", "......"], 5)
	fixture.pass_to("orc_1")
	fixture.play({"do": "attack", "strike": "greataxe", "target": "hero_0"}, [19, 8])
	# 1d12 = 8 e Força 3.
	check(fixture.last("damaged").amount == 5, "metade de 11")
	check(not fixture.find("hero_0").has_reaction, "gasta a reação")


func test_undead_run_from_the_cleric() -> void:
	var fixture := _create(["cleric"], [
		"..............", "1.s...........", "..............",
	], 2)
	var skeleton := fixture.find("skeleton_1")
	check(fixture.play({"do": "talent", "talent": "turn_undead"}, [2]) == "", "expulsa")
	check(skeleton.vitality.boons.has("turn_undead"), "não resistiu")
	check(not skeleton.can_react(), "sem reações")
	fixture.battle.execute({"do": "end_turn"})
	var attack := {"do": "attack", "strike": "shortbow", "target": "hero_0"}
	check(fixture.play(attack) == "Só consegue pensar em fugir.", "não ataca")
	check(fixture.play({"do": "move", "to": Vector2i(1, 1)}).contains("expulsou"), "nem se aproxima")
	check(fixture.play({"do": "move", "to": Vector2i(8, 1)}) == "", "só se afasta")
	fixture.dice.load_values([1])
	BattleEffects.deal(fixture.battle, skeleton, [Damage.new(1, Damage.FIRE)])
	check(not skeleton.vitality.boons.has("turn_undead"), "o dano quebra o encanto")


## O encanto dura mais do que quem o fez. Sem ninguém de quem fugir, o expulso ainda não ataca.
func test_turned_undead_without_the_cleric() -> void:
	var fixture := _create(["cleric", "warrior"], ["......", "12s...", "......"], 2)
	var skeleton := fixture.find("skeleton_1")
	check(fixture.play({"do": "talent", "talent": "turn_undead"}, [2]) == "", "expulsa")
	fixture.battle.execute({"do": "end_turn"})
	fixture.battle.execute({"do": "end_turn"})
	check(fixture.battle.get_current() == skeleton, "a vez do esqueleto")
	fixture.find("hero_0").has_left = true
	check(BattleTalents.list_turners(fixture.battle, skeleton).is_empty(), "o clérigo se foi")
	check(skeleton.vitality.boons.is_any("turned"), "o encanto, não")
	var brain := BattleBrain.new()
	for _command in 3:
		if fixture.battle.get_current() != skeleton:
			break
		var command := brain.choose(fixture.battle)
		check(fixture.battle.execute(command) == "", "aceito: %s" % command.do)
	check(not fixture.has("attacked"), "e ninguém é atacado")


func test_weak_undead_are_destroyed_at_the_fifth_level() -> void:
	var fixture := _create(["cleric"], ["......", "1.s..x", "......"], 5)
	fixture.play({"do": "talent", "talent": "turn_undead"}, [2])
	check(fixture.find("skeleton_1").vitality.is_dead, "desafio 1/4")
	check(fixture.has("destroyed") and fixture.has("died"), "vira pó")
	check(not fixture.find("orc_1").vitality.boons.is_any("turned"), "os vivos nem percebem")


func test_preserve_life_stops_at_half() -> void:
	var fixture := _create(["cleric", "warrior"], ["......", "12...x", "......"], 2)
	var command := {"do": "talent", "talent": "preserve_life"}
	check(fixture.play(command) != "", "ninguém precisa")
	var warrior := fixture.find("hero_1").vitality
	hurt(warrior, 0)
	hurt(fixture.find("hero_0").vitality, 5)
	check(fixture.play(command) == "", "dez pontos")
	check(warrior.hit_points > 0 and warrior.hit_points * 2 <= warrior.max_hit_points, "até a metade")
	var healed := fixture.list("healed").reduce(
		func(total: int, fact: Dictionary) -> int: return total + fact.amount, 0
	) as int
	check(healed <= 10, "sem passar de cinco por nível: %d" % healed)


func test_life_is_shared_with_the_worst_first() -> void:
	var weak := Vitality.new("Fraco", 20, 1)
	var strong := Vitality.new("Forte", 40, 15)
	check(TalentHealing.share_life(1, [strong, weak]) == [0, 5], "quem está pior")
	check(TalentHealing.share_life(4, [strong, weak]) == [5, 9], "ninguém passa da metade")


func _create_sheet(class_id: String) -> CharacterSheet:
	return create_sheet_as(class_id, "human", {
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
