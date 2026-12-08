extends TestSuite
## Armas, munição, escudo, poções e frascos durante a luta. Sem janelas.

const _STRONG := {Attributes.STRENGTH: 15, Attributes.DEXTERITY: 13, Attributes.CONSTITUTION: 14}


func test_warrior_attacks_with_what_is_in_hand() -> void:
	var fixture := _create("warrior", [".....", "1w...", "....."])
	var hero := fixture.find("hero_0")
	check(
		_get_strikes(hero) == ["longsword", "handaxe", "handaxe_thrown"], "%s" % [_get_strikes(hero)]
	)
	check(hero.get_strikes()[0].get_damage_text() == "1d8+3 cortante", "com o escudo, uma mão")
	check(hero.get_melee_strike().id == "longsword", "reage com a espada")
	hero.sheet.equipment.take(Equipment.OFF_HAND)
	check(hero.get_strikes()[0].get_damage_text() == "1d10+3 cortante", "sem escudo, as duas")


func test_drawing_another_weapon_uses_the_free_interaction() -> void:
	var fixture := _create("mage", ["........", "1w......", "........"])
	var hero := fixture.find("hero_0")
	check(_attack(fixture, "light_crossbow") == "", "saca a besta e atira")
	check(hero.sheet.equipment.get_item(Equipment.MAIN_HAND).id == "light_crossbow", "na mão")
	check(hero.pack.has("quarterstaff"), "o bordão foi guardado")
	check(fixture.has("geared"), "e a tela fica sabendo")
	check(not hero.has_interaction, "gastou a interação")
	check(hero.get_melee_strike().id == Weapons.UNARMED, "com a besta, só reage desarmado")
	hero.has_action = true
	check(_attack(fixture, "quarterstaff") == "Já trocou de arma neste turno.", "só uma troca")
	fixture.pass_to("wolf_1")
	fixture.pass_to("hero_0")
	check(_attack(fixture, "quarterstaff") == "", "no turno seguinte, sim")


func test_ammunition_runs_out() -> void:
	var fixture := _create("rogue", ["........", "1....w..", "........"])
	var hero := fixture.find("hero_0")
	hero.pack.remove("arrow", 19)
	check(_attack(fixture, "shortbow", [1]) == "", "a última flecha")
	check(hero.pack.count("arrow") == 0, "foi embora")
	hero.has_action = true
	check(_attack(fixture, "shortbow") == "Acabou a munição.", "sem flechas")


func test_half_of_the_ammunition_is_recovered() -> void:
	var fixture := _create("rogue", ["........", "1....w..", "........"])
	var hero := fixture.find("hero_0")
	for shot in 5:
		hero.has_action = true
		_attack(fixture, "shortbow", [1])
	check(hero.pack.count("arrow") == 15, "cinco a menos")
	fixture.battle.outcome = Battle.VICTORY
	Arsenal.leave(fixture.battle)
	check(hero.pack.count("arrow") == 17, "metade de cinco são duas: %d" % hero.pack.count("arrow"))
	check(hero.sheet.equipment.get_item(Equipment.MAIN_HAND).id == "shortsword", "espada na mão")
	check(hero.sheet.equipment.get_item(Equipment.OFF_HAND).id == "dagger", "e a adaga na outra")
	check(not hero.pack.has("shortsword"), "nada se repetiu")
	Arsenal.leave(fixture.battle)
	check(hero.pack.count("arrow") == 17, "recolher de novo não rende mais")


func test_thrown_weapons_come_back_only_after_a_victory() -> void:
	for outcome: String in [Battle.VICTORY, Battle.RETREAT]:
		var fixture := _create("warrior", ["........", "1...w...", "........"])
		var hero := fixture.find("hero_0")
		check(_attack(fixture, "handaxe_thrown", [1]) == "", "arremessa")
		check(hero.pack.count("handaxe") == 1, "uma a menos")
		check(hero.sheet.equipment.get_item(Equipment.MAIN_HAND).id == "longsword", "espada na mão")
		hero.has_action = true
		check(_attack(fixture, "handaxe_thrown") != "", "pegar outra exige outra interação")
		fixture.battle.outcome = outcome
		Arsenal.leave(fixture.battle)
		var left := 2 if outcome == Battle.VICTORY else 1
		check(hero.pack.count("handaxe") == left, "%s: %d" % [outcome, hero.pack.count("handaxe")])


func test_last_weapon_thrown_leaves_the_hand_empty() -> void:
	var fixture := _create("warrior", ["........", "1...w...", "........"])
	var hero := fixture.find("hero_0")
	hero.pack.clear()
	hero.sheet.equipment.put(Equipment.MAIN_HAND, Inventory.create_stack("handaxe"))
	check(_attack(fixture, "handaxe_thrown", [1]) == "", "arremessa a da mão")
	check(hero.sheet.equipment.get_item(Equipment.MAIN_HAND) == null, "mão vazia")
	check(_get_strikes(hero) == [Weapons.UNARMED], "só resta o punho: %s" % [_get_strikes(hero)])


func test_second_weapon_attacks_with_the_bonus_action() -> void:
	var fixture := _create("rogue", [".....", "1w...", "....."])
	var hero := fixture.find("hero_0")
	check("dagger_off" in _get_strikes(hero), "%s" % [_get_strikes(hero)])
	check(hero.find_strike("dagger_off").get_damage_text() == "1d4 perfurante", "sem o atributo")
	check(_attack(fixture, "dagger_off") != "", "antes, o ataque principal")
	check(_attack(fixture, "shortsword", [1]) == "", "espada curta")
	check(_attack(fixture, "dagger_off", [1]) == "", "e a adaga")
	check(not hero.has_bonus_action and not hero.has_action, "ação e ação bônus")
	check(_attack(fixture, "dagger_off") == "Já usou a ação bônus deste turno.", "uma só")

	var heavy := _create("warrior", [".....", "1w...", "....."])
	var warrior := heavy.find("hero_0")
	warrior.sheet.equipment.put(Equipment.OFF_HAND, Inventory.create_stack("dagger"))
	_attack(heavy, "longsword", [1])
	check(_attack(heavy, "dagger_off") != "", "a espada longa não é leve")


func test_bow_and_pair_of_blades_take_turns() -> void:
	var fixture := _create("rogue", [".....", "1w...", "....."])
	var hero := fixture.find("hero_0")
	_attack(fixture, "shortbow", [1])
	check(hero.sheet.equipment.get_item(Equipment.OFF_HAND) == null, "o arco ocupa as duas mãos")
	check(hero.pack.count("dagger") == 2, "a adaga foi para a mochila")
	fixture.pass_to("wolf_1")
	fixture.pass_to("hero_0")
	_attack(fixture, "shortsword", [1])
	check(hero.sheet.equipment.get_item(Equipment.OFF_HAND).id == "dagger", "o par volta junto")
	check(hero.pack.count("dagger") == 1, "sem repetir nada")


func test_shield_takes_an_action_and_a_hand() -> void:
	var fixture := _create("warrior", [".....", "1w...", "....."])
	var hero := fixture.find("hero_0")
	hero.pack.add("greatsword")
	check(_attack(fixture, "greatsword") == "O escudo ocupa uma das mãos.", "com escudo, não")
	check(hero.get_armor_class() == 18, "malha e escudo")
	check(fixture.play({"do": "swap_shield"}) == "", "tira")
	check(hero.get_armor_class() == 16 and not hero.has_action, "perde 2 e a ação")
	check(fixture.play({"do": "swap_shield"}) != "", "sem ação")
	fixture.pass_to("wolf_1")
	fixture.pass_to("hero_0")
	check(_attack(fixture, "greatsword", [1]) == "", "agora cabe")
	fixture.pass_to("wolf_1")
	fixture.pass_to("hero_0")
	check(fixture.play({"do": "swap_shield"}) == "", "põe de volta")
	check(hero.sheet.equipment.get_item(Equipment.MAIN_HAND) == null, "a espada grande foi guardada")
	check(hero.pack.has("greatsword") and hero.get_armor_class() == 18, "nada sumiu")


func test_slow_weapons_fire_once_per_action() -> void:
	var fixture := _create("mage", ["........", "1....w..", "........"])
	var hero := fixture.find("hero_0")
	_attack(fixture, "light_crossbow", [1])
	# Como quem tem dois ataques por ação.
	hero.attacks_left = 1
	check(_attack(fixture, "light_crossbow") == "Precisa recarregar.", "a besta")
	hero.attacks_left = 0
	hero.has_action = true
	check(_attack(fixture, "light_crossbow", [1]) == "", "outra ação, outro tiro")


func test_readied_attack_draws_at_once() -> void:
	var fixture := _create("mage", ["............", "1..........w", "............"])
	var hero := fixture.find("hero_0")
	check(fixture.play({"do": "ready", "strike": "light_crossbow"}) == "", "prepara")
	check(hero.sheet.equipment.get_item(Equipment.MAIN_HAND).id == "light_crossbow", "já na mão")
	check(not hero.readied.needs_draw or not hero.has_interaction, "e a troca já foi paga")


func test_potion_heals_oneself_or_a_friend() -> void:
	var fixture := _create("warrior", [".....", "12.w.", "....."], 2)
	var hero := fixture.find("hero_0")
	var friend := fixture.find("hero_1")
	check(
		_use(fixture, "healing_potion", "hero_0") == "Não faria efeito agora.", "com a vida cheia"
	)
	check(hero.pack.has("healing_potion") and hero.has_action, "nada se gastou")
	hurt(friend.vitality, 0)
	check(_use(fixture, "healing_potion", "hero_1", [3, 2]) == "", "na boca do caído")
	check(friend.vitality.hit_points == 7, "2d4+2: %d" % friend.vitality.hit_points)
	check(fixture.last("healed").woke_up, "acorda")
	check(not hero.pack.has("healing_potion") and not hero.has_action, "poção e ação gastas")
	hero.has_action = true
	hurt(hero.vitality, 3)
	check(_use(fixture, "healing_potion", "hero_0") == "Não há isso na mochila.", "era a única")


func test_potion_needs_to_be_within_reach() -> void:
	var fixture := _create("warrior", [".....", "1.2.w", "....."], 2)
	hurt(fixture.find("hero_1").vitality, 1)
	check(_use(fixture, "healing_potion", "hero_1") == "É preciso estar ao lado.", "longe")
	hurt(fixture.find("wolf_1").vitality, 1)
	check(_use(fixture, "healing_potion", "wolf_1") != "", "nem no inimigo")
	check(_use(fixture, "torch", "hero_0") != "", "tocha não serve")


func test_healers_kit_saves_without_a_roll() -> void:
	var fixture := _create("cleric", [".....", "12.w.", "....."], 2)
	var friend := fixture.find("hero_1")
	fixture.find("hero_0").pack.add("healers_kit")
	hurt(friend.vitality, 0)
	check(_use(fixture, "healers_kit", "hero_1", [1]) == "", "socorre")
	check(friend.vitality.is_stable and not fixture.has("checked"), "sem teste")
	var pack := fixture.find("hero_0").pack
	check(pack.peek(pack.find("healers_kit")).charges == 9, "gastou um dos dez usos")


func test_antitoxin_cures_and_protects() -> void:
	var fixture := _create("warrior", [".....", "1w...", "....."])
	var hero := fixture.find("hero_0")
	hero.pack.add("antitoxin", 2)
	BattleEffects.add_timed_condition(
		fixture.battle, hero, Conditions.POISONED, fixture.find("wolf_1"), "Veneno", 10, hero
	)
	check(_use(fixture, "antitoxin", "hero_0") == "", "bebe")
	check(not hero.conditions.has(Conditions.POISONED), "curado")
	check(fixture.battle.effects.is_empty(), "e o efeito acabou junto")
	var save := hero.create_save(Attributes.CONSTITUTION, "poison")
	check(not save.get_advantages().is_empty(), "vantagem contra veneno")
	check(hero.create_save(Attributes.CONSTITUTION).get_advantages().is_empty(), "e só contra ele")
	hero.has_action = true
	check(_use(fixture, "antitoxin", "hero_0") == "Não faria efeito agora.", "outra não soma")


func test_flasks_are_thrown_at_enemies() -> void:
	var fixture := _create("rogue", [".......", "1...s.w", "......."])
	var hero := fixture.find("hero_0")
	hero.pack.add("acid")
	hero.pack.add("holy_water", 2)
	var skeleton := fixture.find("skeleton_1")
	check(_use(fixture, "acid", "wolf_1") == "Fora do alcance.", "6 m, sem distância longa")
	var before := skeleton.vitality.hit_points
	check(_use(fixture, "holy_water", "skeleton_1", [15, 4, 3]) == "", "água benta")
	check(skeleton.vitality.hit_points == before - 7, "2d6, sem atributo")
	check(hero.pack.count("holy_water") == 1 and not hero.has_action, "frasco e ação")
	var strike := Strike.from_splash(hero.sheet, ItemCatalog.find("acid"))
	check(
		strike.create_attack().test.get_total_modifier()
		== hero.sheet.get_modifier(Attributes.DEXTERITY), "sem proficiência"
	)


func test_holy_water_does_nothing_to_the_living() -> void:
	var fixture := _create("rogue", [".....", "1.w..", "....."])
	var wolf := fixture.find("wolf_1")
	fixture.find("hero_0").pack.add("holy_water")
	var before := wolf.vitality.hit_points
	_use(fixture, "holy_water", "wolf_1", [20])
	check(wolf.vitality.hit_points == before and fixture.has("unaffected"), "molhou o lobo")


func test_fire_burns_until_it_is_put_out() -> void:
	var fixture := _create("rogue", ["......", "1.x...", "......"])
	var orc := fixture.find("orc_1")
	fixture.find("hero_0").pack.add("alchemist_fire", 2)
	var before := orc.vitality.hit_points
	_use(fixture, "alchemist_fire", "orc_1", [15])
	check(orc.vitality.hit_points == before and fixture.has("ignited"), "ainda não queimou")
	fixture.dice.load_values([3])
	fixture.play({"do": "end_turn"})
	check(orc.vitality.hit_points == before - 3, "no começo do turno dele")
	check(fixture.play({"do": "extinguish"}, [2]) == "", "tenta apagar")
	check(not BattleEffects.list_burns(fixture.battle, orc).is_empty(), "e falha")
	fixture.play({"do": "end_turn"})
	fixture.dice.load_values([2])
	fixture.play({"do": "end_turn"})
	check(orc.vitality.hit_points == before - 5, "continua queimando")
	check(fixture.play({"do": "extinguish"}, [15]) == "", "tenta de novo")
	check(BattleEffects.list_burns(fixture.battle, orc).is_empty(), "apagou")
	check(fixture.play({"do": "extinguish"}) != "", "nada mais a apagar")


func test_fire_can_end_the_fight() -> void:
	var fixture := _create("rogue", ["......", "1.w...", "......"])
	var wolf := fixture.find("wolf_1")
	fixture.find("hero_0").pack.add("alchemist_fire")
	_use(fixture, "alchemist_fire", "wolf_1", [15])
	hurt(wolf.vitality, 1)
	fixture.dice.load_values([4])
	fixture.play({"do": "end_turn"})
	check(fixture.battle.outcome == Battle.VICTORY, "o lobo não chega a agir")


func test_menu_lists_what_the_pack_has() -> void:
	var fixture := _create("cleric", [".....", "1.s..", "....."])
	var hero := fixture.find("hero_0")
	hero.pack.add("holy_water", 3)
	hero.pack.add("healers_kit")
	var options := BattleMenu.create(fixture.battle)
	var items: Array = options.filter(
		func(option: Dictionary) -> bool: return option.icon == "items"
	)[0].options
	var names: Array = items.map(
		func(option: Dictionary) -> String: return option.name
	)
	check(
		names == ["Poção de cura ×1", "Água benta ×3", "Kit de curandeiro: 10 usos"], "%s" % [names]
	)
	check(not items[0].problem.is_empty(), "com a vida cheia, a poção espera")
	for option: Dictionary in options[1].options + items:
		check(ResourceLoader.exists(CommandOption.get_icon_path(option.icon)), option.icon)


func test_random_fights_never_create_or_lose_items() -> void:
	for seed_value in 12:
		var fixture := _create(
			["rogue", "warrior", "mage", "cleric"][seed_value % 4],
			["..........", "1...w...g.", "2....r....", ".........."], 2
		)
		var totals := _count_all(fixture)
		fixture.battle.roller = DiceRoller.new(DiceSource.from_seed(seed_value))
		var brain := BattleBrain.new()
		for _command in 900:
			if fixture.battle.phase == Battle.Phase.ENDED:
				break
			var problem := fixture.battle.execute(brain.choose(fixture.battle))
			if not problem.is_empty():
				fixture.battle.execute({"do": "end_turn"})
		check(fixture.battle.phase == Battle.Phase.ENDED, "a luta %d acaba" % seed_value)
		for hero_id: String in ["hero_0", "hero_1"]:
			var hero := fixture.find(hero_id)
			for item_id: String in totals[hero_id]:
				var gone: int = hero.spent_ammunition.get(item_id, 0)
				gone += hero.thrown_weapons.get(item_id, 0)
				gone += fixture.list("item_used").filter(func(fact: Dictionary) -> bool:
					return fact.combatant == hero_id and fact.item == item_id
				).size()
				check(
					_count(hero).get(item_id, 0) + gone == totals[hero_id][item_id],
					"%s de %s na luta %d" % [item_id, hero_id, seed_value]
				)


func _count_all(fixture: BattleFixture) -> Dictionary:
	return {
		"hero_0": _count(fixture.find("hero_0")), "hero_1": _count(fixture.find("hero_1"))
	}


func _count(hero: Combatant) -> Dictionary:
	var counts := {}
	for stack in hero.pack.get_stacks():
		counts[stack.item] = counts.get(stack.item, 0) + stack.count
	for item in hero.sheet.equipment.get_items():
		counts[item.id] = counts.get(item.id, 0) + 1
	return counts


func _create(class_id: String, drawing: Array[String], count := 1) -> BattleFixture:
	var sheets: Array[CharacterSheet] = []
	for index in count:
		sheets.append(create_sheet_as(class_id, "human", _STRONG))
		sheets[index].character_name = ["Bia", "Caio"][index]
	var fixture := BattleFixture.new(drawing, sheets)
	var order: Array[String] = []
	for combatant in fixture.battle.get_all():
		if combatant.is_hero():
			order.push_back(combatant.id)
	for combatant in fixture.battle.get_all():
		if not combatant.is_hero():
			order.push_back(combatant.id)
	fixture.start(order)
	return fixture


func _get_strikes(hero: Combatant) -> Array:
	return hero.get_strikes().map(func(strike: Strike) -> String: return strike.id)


func _attack(fixture: BattleFixture, strike: String, dice: Array[int] = [1]) -> String:
	var target := fixture.battle.get_opponents(fixture.find("hero_0"))[0]
	return fixture.play({"do": "attack", "strike": strike, "target": target.id}, dice)


func _use(
	fixture: BattleFixture, item: String, target: String, dice: Array[int] = [1]
) -> String:
	return fixture.play({"do": "use_item", "item": item, "target": target}, dice)
