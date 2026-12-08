extends TestSuite
## Motor de combate: iniciativa, turnos, ações, reações, condições, queda e fim.

const ROW: Array[String] = ["1...w...."]


func test_initiative_orders_the_turns() -> void:
	var fixture := _create(["1.2.w...."], 2)
	fixture.start(["hero_1", "wolf_1", "hero_0"])
	check(fixture.battle.get_current().id == "hero_1", "começa o maior resultado")
	fixture.play({"do": "end_turn"})
	check(fixture.battle.get_current().id == "wolf_1", "depois, o segundo")
	fixture.play({"do": "end_turn"})
	fixture.play({"do": "end_turn"})
	check(fixture.battle.get_current().id == "hero_1", "e volta ao primeiro")
	check(fixture.battle.round_number == 2, "em outra rodada")


func test_initiative_tells_every_roll() -> void:
	var fixture := _create(ROW)
	fixture.battle.start()
	check(fixture.list("initiative_rolled").size() == 2, "uma rolagem por participante")
	check(fixture.facts[2].what == "battle_started", "a ordem vem depois das rolagens")


func test_one_action_per_turn() -> void:
	var fixture := _create(["1w......."])
	fixture.start(["hero_0", "wolf_1"], [2])
	check(fixture.play({"do": "dodge"}).is_empty(), "esquivar é possível")
	check(not fixture.play({"do": "dash"}).is_empty(), "uma segunda ação, não")
	check(not fixture.play(_hit("longsword", "wolf_1")).is_empty(), "nem um ataque")
	fixture.pass_to("wolf_1")
	fixture.pass_to("hero_0")
	check(fixture.play({"do": "dash"}).is_empty(), "a ação volta no próximo turno")


func test_bonus_action_needs_a_reason() -> void:
	var fixture := _create(["1.......g"])
	fixture.start(["goblin_1", "hero_0"])
	check(fixture.play({"do": "disengage", "bonus": true}).is_empty(), "o goblin pode")
	check(fixture.find("goblin_1").has_action, "sem gastar a ação")
	check(
		not fixture.play({"do": "disengage", "bonus": true}).is_empty(), "só uma ação bônus por turno"
	)
	fixture.pass_to("hero_0")
	check(not fixture.play({"do": "disengage", "bonus": true}).is_empty(), "o herói não pode")


func test_movement_can_be_split_around_the_action() -> void:
	var fixture := _create(["1........", "........w"])
	fixture.start(["hero_0", "wolf_1"])
	var hero := fixture.find("hero_0")
	check(hero.get_movement_left() == 30, "deslocamento cheio")
	fixture.play({"do": "move", "to": Vector2i(2, 0)})
	fixture.play({"do": "dodge"})
	fixture.play({"do": "move", "to": Vector2i(6, 0)})
	check(hero.cell == Vector2i(6, 0) and hero.get_movement_left() == 0, "anda antes e depois")
	check(not fixture.play({"do": "move", "to": Vector2i(7, 0)}).is_empty(), "acabou o movimento")
	check(fixture.last("moved").path.size() == 4, "o caminho é contado casa a casa")


func test_dash_doubles_the_movement() -> void:
	var fixture := _create(["1..............g"])
	fixture.start(["hero_0", "goblin_1"])
	fixture.play({"do": "dash"})
	check(fixture.find("hero_0").get_movement_left() == 60, "o deslocamento de novo")
	check(fixture.play({"do": "move", "to": Vector2i(12, 0)}).is_empty(), "doze casas")


func test_cells_cannot_be_shared() -> void:
	var fixture := _create(["12w......"], 2)
	fixture.start(["hero_0", "hero_1", "wolf_1"])
	check(not fixture.play({"do": "move", "to": Vector2i(1, 0)}).is_empty(), "casa de um aliado")
	check(not fixture.play({"do": "move", "to": Vector2i(2, 0)}).is_empty(), "casa de um inimigo")
	check(not fixture.play({"do": "move", "to": Vector2i(3, 0)}).is_empty(), "nem atravessa o inimigo")


func test_halfling_slips_past_larger_creatures() -> void:
	var halfling := _create_sheet("rogue", "halfling")
	var fixture := BattleFixture.new(["1w......."], [halfling])
	fixture.start(["hero_0", "wolf_1"], [2])
	check(fixture.play({"do": "move", "to": Vector2i(2, 0)}).is_empty(), "passa por um lobo")
	check(fixture.find("hero_0").cell == Vector2i(2, 0), "e chega do outro lado")


func test_attack_resolves_to_damage() -> void:
	var fixture := _create(["1w......."])
	fixture.start(["hero_0", "wolf_1"])
	# Força 15 e proficiência: +4 no ataque e +2 no dano.
	fixture.play(_hit("longsword", "wolf_1"), [9, 6])
	var attacked := fixture.last("attacked")
	check(attacked.roll.total == 13 and attacked.armor_class == 13, "iguala a classe de armadura")
	check(attacked.hits and not attacked.is_critical, "e acerta")
	check(fixture.last("damaged").amount == 8, "6 do dado e 2 da Força")
	check(fixture.find("wolf_1").vitality.hit_points == 3, "o lobo tinha 11")


func test_critical_hit_doubles_the_dice() -> void:
	var fixture := _create(["1w......."])
	fixture.start(["hero_0", "wolf_1"])
	fixture.play(_hit("longsword", "wolf_1"), [20, 3, 4])
	check(fixture.last("attacked").is_critical, "20 natural")
	check(fixture.last("damaged").amount == 9, "3 + 4 dos dados e 2 da Força")


func test_natural_one_always_misses() -> void:
	var fixture := _create(["1w......."])
	fixture.start(["hero_0", "wolf_1"])
	fixture.play(_hit("longsword", "wolf_1"), [1])
	check(not fixture.last("attacked").hits and not fixture.has("damaged"), "errou sem dano")


func test_reach_and_range_limit_attacks() -> void:
	var fixture := _create(["1....w..................."])
	fixture.start(["hero_0", "wolf_1"])
	check(not fixture.play(_hit("longsword", "wolf_1")).is_empty(), "a espada não alcança")
	check(_list_disadvantages(fixture, "handaxe_thrown") == ["Alvo distante"], "a 25 pés, longe")
	fixture.play({"do": "move", "to": Vector2i(1, 0)})
	check(_list_disadvantages(fixture, "handaxe_thrown").is_empty(), "a 20 pés, normal")


func test_shooting_next_to_an_enemy_is_harder() -> void:
	var fixture := _create(["1w..w...."])
	fixture.start(["hero_0", "wolf_1", "wolf_2"])
	check(
		_list_disadvantages(fixture, "handaxe_thrown", "wolf_2") == ["Inimigo ao lado"],
		"um inimigo ao lado atrapalha"
	)
	fixture.find("wolf_1").conditions.add(Conditions.STUNNED)
	check(
		_list_disadvantages(fixture, "handaxe_thrown", "wolf_2").is_empty(),
		"um inimigo sem ação não atrapalha"
	)


func test_cover_raises_the_armor_class() -> void:
	for pair: Array in [["o", 2], ["T", 5]]:
		var fixture := _create(["......", "1.%sw.." % pair[0], "......"])
		fixture.start(["hero_0", "wolf_1"])
		var preview := _preview(fixture, "handaxe_thrown")
		check(preview.armor_class == 13 + pair[1], "cobertura atrás de '%s'" % pair[0])
	var blocked := _create(["######", "1.#w..", "######"])
	blocked.start(["hero_0", "wolf_1"])
	check(not blocked.play(_hit("handaxe_thrown", "wolf_1")).is_empty(), "a parede impede o ataque")
	var crowd := _create(["1.2w.."], 2)
	crowd.start(["hero_0", "hero_1", "wolf_1"])
	check(_preview(crowd, "handaxe_thrown").armor_class == 15, "um aliado no meio dá meia cobertura")


func test_dodge_protects_until_the_next_turn() -> void:
	var fixture := _create(["1w......."])
	fixture.start(["hero_0", "wolf_1"])
	fixture.play({"do": "dodge"})
	fixture.play({"do": "end_turn"})
	check("Alvo: Esquiva" in _preview(fixture, "bite", "hero_0").disadvantages, "durante a rodada")
	fixture.play({"do": "end_turn"})
	check(not fixture.find("hero_0").is_dodging, "acaba no próprio turno")


func test_help_gives_one_attack_to_an_ally() -> void:
	var fixture := _create(["1w2......"], 2)
	fixture.start(["hero_0", "hero_1", "wolf_1"])
	check(fixture.play({"do": "help", "target": "wolf_1"}).is_empty(), "ajuda")
	check("Ajuda" not in _preview(fixture, "longsword").advantages, "não vale para quem ajudou")
	fixture.play({"do": "end_turn"})
	check("Ajuda" in _preview(fixture, "longsword").advantages, "vale para o companheiro")
	fixture.play(_hit("longsword", "wolf_1"), [2, 3])
	check(fixture.last("attacked").roll.dice.size() == 2, "rola dois dados")
	check(fixture.battle.help.is_empty(), "e só uma vez")


func test_help_needs_someone_to_help() -> void:
	var fixture := _create(["1w......."])
	fixture.start(["hero_0", "wolf_1"])
	check(not fixture.play({"do": "help", "target": "wolf_1"}).is_empty(), "sozinho, não faz sentido")


func test_leaving_reach_provokes_an_attack() -> void:
	var fixture := _create(["1w......."])
	fixture.start(["wolf_1", "hero_0"])
	fixture.play({"do": "move", "to": Vector2i(3, 0)}, [2])
	check(fixture.last("attacked").is_reaction, "o herói reage sozinho")
	check(not fixture.find("hero_0").has_reaction, "e gasta a reação")
	check(fixture.facts[0].what == "attacked", "antes de o lobo sair da casa")
	check(fixture.find("wolf_1").cell == Vector2i(3, 0), "que então segue")


func test_disengage_avoids_the_attack() -> void:
	var fixture := _create(["1w......."])
	fixture.start(["wolf_1", "hero_0"])
	fixture.play({"do": "disengage"})
	fixture.play({"do": "move", "to": Vector2i(3, 0)})
	check(not fixture.has("attacked"), "ninguém reage")


func test_moving_inside_reach_does_not_provoke() -> void:
	var fixture := _create([".........", "1w......."])
	fixture.start(["wolf_1", "hero_0"])
	fixture.play({"do": "move", "to": Vector2i(0, 0)})
	check(not fixture.has("attacked"), "continuou ao lado do herói")


func test_one_reaction_per_round() -> void:
	var fixture := _create([".w.......", "1........", ".w......."])
	fixture.start(["wolf_1", "wolf_2", "hero_0"])
	fixture.play({"do": "move", "to": Vector2i(5, 0)}, [2])
	fixture.play({"do": "end_turn"})
	fixture.play({"do": "move", "to": Vector2i(5, 2)})
	check(fixture.list("attacked").size() == 1, "o segundo lobo sai ileso")


func test_player_decides_whether_to_react() -> void:
	for accepts: bool in [true, false]:
		var fixture := _create(["1w......."])
		fixture.find("hero_0").player = 0
		fixture.start(["wolf_1", "hero_0"], [2])
		check(fixture.play({"do": "move", "to": Vector2i(3, 0)}).is_empty(), "o lobo sai")
		check(fixture.battle.phase == Battle.Phase.REACTION, "a luta espera o jogador")
		check(fixture.battle.reaction.combatant == "hero_0", "o dono do herói")
		check(not fixture.play({"do": "end_turn"}).is_empty(), "ninguém age enquanto isso")
		check(fixture.find("wolf_1").cell == Vector2i(1, 0), "o lobo ainda não saiu")
		fixture.battle.answer_reaction(accepts)
		check(fixture.has("attacked") == accepts, "ataca só se quiser")
		check(fixture.find("hero_0").has_reaction != accepts, "recusar guarda a reação")
		check(fixture.find("wolf_1").cell == Vector2i(3, 0), "e o lobo segue")


func test_killing_blow_stops_the_movement() -> void:
	var fixture := _create(["1w......w"])
	fixture.start(["wolf_1", "hero_0", "wolf_2"])
	fixture.play({"do": "move", "to": Vector2i(3, 0)}, [20, 8, 8])
	check(fixture.find("wolf_1").vitality.is_dead, "18 de dano derrubam o lobo")
	check(fixture.find("wolf_1").cell == Vector2i(1, 0), "que não chega a sair")
	check(fixture.battle.get_current().id == "hero_0", "e a vez passa")


func test_ready_attack_waits_for_the_enemy() -> void:
	var fixture := _create(["1.......w"])
	fixture.start(["hero_0", "wolf_1"])
	check(fixture.play({"do": "ready", "strike": "longsword"}).is_empty(), "prepara")
	fixture.play({"do": "end_turn"})
	fixture.play({"do": "move", "to": Vector2i(1, 0)}, [15, 5])
	var attacked := fixture.last("attacked")
	check(attacked.get("is_reaction", false) and attacked.hits, "ataca quando o lobo chega")
	check(fixture.find("hero_0").readied == null, "uma só vez")


func test_ready_attack_expires() -> void:
	var fixture := _create(["1.......w"])
	fixture.start(["hero_0", "wolf_1"])
	fixture.play({"do": "ready", "strike": "longsword"})
	fixture.pass_to("wolf_1")
	fixture.pass_to("hero_0")
	check(fixture.find("hero_0").readied == null, "acaba no próprio turno")


func test_pack_tactics_needs_an_ally_next_to_the_prey() -> void:
	var fixture := _create(["w1w......"])
	fixture.start(["wolf_1", "wolf_2", "hero_0"])
	check("Matilha" in _preview(fixture, "bite", "hero_0").advantages, "com outro lobo ao lado")
	fixture.find("wolf_2").cell = Vector2i(8, 0)
	check(_preview(fixture, "bite", "hero_0").advantages.is_empty(), "sozinho, não")


func test_bite_knocks_down_who_fails_to_resist() -> void:
	for pair: Array in [[5, true], [15, false]]:
		var fixture := _create(["1w......."])
		fixture.start(["wolf_1", "hero_0"])
		# Ataque, dois dados de dano e a resistência de Força, com +4.
		fixture.play(_hit("bite", "hero_0"), [18, 1, 1, pair[0]])
		check(fixture.has("saved"), "o herói resiste")
		check(
			fixture.find("hero_0").conditions.has(Conditions.PRONE) == pair[1],
			"queda com %d no dado" % pair[0]
		)


func test_standing_up_costs_half_the_speed() -> void:
	var fixture := _create(["1.......w"])
	fixture.start(["hero_0", "wolf_1"])
	var hero := fixture.find("hero_0")
	hero.conditions.add(Conditions.PRONE)
	check(not fixture.play({"do": "move", "to": Vector2i(4, 0)}).is_empty(), "rastejar custa o dobro")
	check(fixture.play({"do": "stand_up"}).is_empty(), "levanta")
	check(hero.get_movement_left() == 15, "com metade do movimento")
	check(not fixture.play({"do": "stand_up"}).is_empty(), "já está de pé")


func test_hiding_needs_cover_and_luck() -> void:
	var open := _create(["1.......w"], 1, "rogue")
	open.start(["hero_0", "wolf_1"])
	check(not open.play({"do": "hide"}).is_empty(), "no aberto, não dá")
	for pair: Array in [[20, true], [2, false]]:
		var fixture := _create([".........", "1T......w", "........."], 1, "rogue")
		fixture.start(["hero_0", "wolf_1"])
		check(fixture.play({"do": "hide"}, [pair[0]]).is_empty(), "atrás do tronco, tenta")
		check(fixture.find("hero_0").is_hidden == pair[1], "com %d no dado" % pair[0])


func test_hidden_attacker_has_advantage_once() -> void:
	var fixture := _create([".........", "1T....w..", "........."], 1, "rogue")
	fixture.start(["hero_0", "wolf_1"])
	fixture.play({"do": "hide"}, [20])
	fixture.pass_to("wolf_1")
	check(not fixture.play(_hit("bite", "hero_0")).is_empty(), "ninguém ataca quem não acha")
	fixture.pass_to("hero_0")
	check("Escondido" in _preview(fixture, "shortbow").advantages, "ataca com vantagem")
	fixture.play(_hit("shortbow", "wolf_1"), [2, 3])
	check(not fixture.find("hero_0").is_hidden and fixture.has("revealed"), "e aparece, mesmo errando")


func test_walking_into_the_open_reveals() -> void:
	var fixture := _create([".........", "1T....w..", "........."], 1, "rogue")
	fixture.start(["hero_0", "wolf_1"])
	fixture.play({"do": "hide"}, [20])
	fixture.play({"do": "move", "to": Vector2i(1, 0)})
	check(not fixture.find("hero_0").is_hidden, "saiu de trás do tronco")


func test_surprised_creature_loses_the_first_turn() -> void:
	var fixture := _create(["1w......."])
	fixture.find("wolf_1").is_surprised = true
	fixture.start(["wolf_1", "hero_0"])
	check(fixture.battle.get_current().id == "hero_0", "o lobo não age")
	check(fixture.find("wolf_1").can_react(), "depois do turno perdido, já reage")
	fixture.play({"do": "end_turn"})
	check(fixture.battle.get_current().id == "wolf_1", "na segunda rodada, age")


func test_surprised_creature_does_not_react() -> void:
	for is_surprised: bool in [true, false]:
		var fixture := _create(["1w......."])
		fixture.find("wolf_1").is_surprised = is_surprised
		fixture.start(["hero_0", "wolf_1"], [2])
		fixture.find("wolf_1").cell = Vector2i(0, 0)
		fixture.find("hero_0").cell = Vector2i(1, 0)
		fixture.play({"do": "move", "to": Vector2i(4, 0)})
		check(fixture.has("attacked") != is_surprised, "antes do primeiro turno, só sem surpresa")


func test_ambush_surprises_who_does_not_notice() -> void:
	# O lobo tem +4 de Furtividade, e o guerreiro, 9 de Percepção passiva.
	for pair: Array in [[4, false], [5, false], [6, true]]:
		var fixture := _create(["1...w...w"])
		fixture.battle.is_ambush = true
		fixture.dice.load_values([pair[0], 20, 10, 10, 10])
		fixture.battle.start()
		check(fixture.has("ambushed") and fixture.list("ambush_rolled").size() == 2, "cada um rola")
		check(
			fixture.last("ambushed").surprised == (["hero_0"] if pair[1] else []),
			"basta notar um: %d no dado" % pair[0]
		)


func test_fallen_hero_rolls_against_death() -> void:
	var fixture := _create(["12w......"], 2)
	fixture.start(["hero_0", "hero_1", "wolf_1"])
	_drop(fixture, "hero_0")
	check(fixture.battle.phase == Battle.Phase.TURN, "a luta continua com um de pé")
	check(not fixture.play({"do": "dodge"}).is_empty(), "quem morre não age")
	check(fixture.play({"do": "death_save"}, [12]).is_empty(), "rola contra a morte")
	check(fixture.last("death_save_rolled").successes == 1, "um sucesso")
	check(fixture.battle.get_current().id == "hero_1", "e o turno acaba sozinho")


func test_natural_twenty_brings_the_hero_back_in_the_same_turn() -> void:
	var fixture := _create(["12.w....."], 2)
	fixture.start(["hero_0", "hero_1", "wolf_1"])
	_drop(fixture, "hero_0")
	fixture.play({"do": "death_save"}, [20])
	check(fixture.battle.get_current().id == "hero_0", "continua na vez")
	check(fixture.find("hero_0").vitality.hit_points == 1, "com 1 ponto")
	check(fixture.play({"do": "stand_up"}).is_empty(), "e pode se levantar")


func test_three_failures_kill() -> void:
	var fixture := _create(["12.....w."], 2)
	fixture.start(["hero_0", "hero_1", "wolf_1"])
	_drop(fixture, "hero_0")
	for round_left: int in [3, 2, 1]:
		fixture.play({"do": "death_save"}, [5])
		check(fixture.find("hero_0").vitality.is_dead == (round_left == 1), "falha")
		fixture.pass_to("wolf_1")
		fixture.play({"do": "end_turn"})
	check(fixture.has("died"), "a morte é contada")
	check(fixture.battle.get_current().id == "hero_1", "e os outros continuam")


func test_companion_can_stabilize() -> void:
	var fixture := _create(["12.....w."], 2)
	fixture.start(["hero_1", "hero_0", "wolf_1"])
	_drop(fixture, "hero_0")
	fixture.play({"do": "stabilize", "target": "hero_0"}, [3])
	check(not fixture.find("hero_0").vitality.is_stable, "pode falhar")
	fixture.pass_to("wolf_1")
	fixture.pass_to("hero_1")
	fixture.play({"do": "stabilize", "target": "hero_0"}, [18])
	check(fixture.find("hero_0").vitality.is_stable, "ou dar certo")
	fixture.pass_to("wolf_1")
	fixture.play({"do": "end_turn"})
	check(fixture.battle.get_current().id == "hero_1", "o estável não precisa rolar")


func test_critical_on_the_fallen_counts_twice() -> void:
	var fixture := _create(["12w......"], 2)
	fixture.start(["wolf_1", "hero_0", "hero_1"])
	_drop(fixture, "hero_1")
	fixture.play(_hit("bite", "hero_1"), [15, 15, 1, 1, 1, 1])
	check(fixture.last("attacked").is_critical, "de perto, quem está caído sofre um crítico")
	check(fixture.find("hero_1").vitality.death_failures == 2, "que vale por duas falhas")


func test_victory_when_no_enemy_is_left() -> void:
	var fixture := _create(["1w......."])
	fixture.start(["hero_0", "wolf_1"])
	fixture.play(_hit("longsword", "wolf_1"), [20, 8, 8])
	check(fixture.battle.outcome == Battle.VICTORY, "vitória")
	check(fixture.last("battle_ended").experience == 50, "com a experiência do lobo")
	check(not fixture.play({"do": "end_turn"}).is_empty(), "nada mais acontece")


func test_defeat_when_nobody_stands() -> void:
	var fixture := _create(["12w......"], 2)
	fixture.start(["wolf_1", "hero_0", "hero_1"])
	_drop(fixture, "hero_0")
	check(fixture.battle.outcome.is_empty(), "um caído não encerra")
	fixture.find("hero_1").vitality.take([Damage.new(11, Damage.SLASHING)])
	fixture.play(_hit("bite", "hero_1"), [18, 4, 4])
	check(fixture.battle.outcome == Battle.DEFEAT, "todos caídos, derrota")


func test_heroes_can_retreat_by_the_edge() -> void:
	var fixture := _create(["........", ".1......", "......w.", "........"])
	fixture.start(["hero_0", "wolf_1"])
	check(not fixture.play({"do": "flee"}).is_empty(), "no meio da arena, não")
	fixture.play({"do": "move", "to": Vector2i(0, 1)})
	fixture.battle.can_retreat = false
	check(not fixture.play({"do": "flee"}).is_empty(), "o encontro pode proibir")
	fixture.battle.can_retreat = true
	check(fixture.play({"do": "flee"}).is_empty(), "pela borda, sim")
	check(fixture.battle.outcome == Battle.RETREAT, "todos saíram")


func test_group_goal_ends_the_battle() -> void:
	var fixture := _create(["1w.....g."])
	fixture.find("wolf_1").group = "leader"
	fixture.battle.target_group = "leader"
	fixture.start(["hero_0", "wolf_1", "goblin_1"])
	fixture.play(_hit("longsword", "wolf_1"), [20, 8, 8])
	check(fixture.battle.outcome == Battle.VICTORY, "basta vencer o grupo pedido")


func test_survival_goal_counts_rounds() -> void:
	var fixture := _create(ROW)
	fixture.battle.rounds_to_survive = 2
	fixture.start(["hero_0", "wolf_1"])
	for _turn in 3:
		fixture.play({"do": "end_turn"})
	check(fixture.battle.outcome.is_empty(), "ainda na segunda rodada")
	fixture.play({"do": "end_turn"})
	check(fixture.battle.outcome == Battle.VICTORY, "aguentou as duas")


func test_reinforcements_join_the_order() -> void:
	var fixture := _create(ROW)
	var late := Combatant.from_creature("wolf", 2)
	late.cell = Vector2i(4, 0)
	fixture.battle.add_reinforcement(2, late)
	fixture.start(["hero_0", "wolf_1"])
	check(fixture.find("wolf_2") == null, "ainda não chegou")
	fixture.play({"do": "end_turn"})
	fixture.play({"do": "end_turn"}, [20])
	check(fixture.find("wolf_2") != null, "chega na segunda rodada")
	check(late.cell != Vector2i(4, 0), "em uma casa livre")
	check(fixture.battle.get_order()[0].id == "wolf_2", "e age conforme a iniciativa")
	check(fixture.battle.get_current().id == "wolf_2", "na mesma rodada")


func test_timed_condition_ends() -> void:
	var fixture := _create(ROW)
	fixture.start(["hero_0", "wolf_1"])
	var hero := fixture.find("hero_0")
	var wolf := fixture.find("wolf_1")
	BattleEffects.add_timed_condition(
		fixture.battle, wolf, Conditions.POISONED, hero, "Veneno", 2, hero, "start"
	)
	fixture.pass_to("wolf_1")
	fixture.pass_to("hero_0")
	check(wolf.conditions.has(Conditions.POISONED), "dura a primeira rodada")
	fixture.pass_to("wolf_1")
	fixture.pass_to("hero_0")
	check(not wolf.conditions.has(Conditions.POISONED), "e acaba na segunda")
	check(fixture.battle.effects.is_empty(), "sem sobrar nada")


func test_condition_can_be_shaken_off() -> void:
	var fixture := _create(ROW)
	fixture.start(["hero_0", "wolf_1"])
	var hero := fixture.find("hero_0")
	var wolf := fixture.find("wolf_1")
	var save := {"attribute": Attributes.WISDOM, "difficulty": 15}
	BattleEffects.add_timed_condition(
		fixture.battle, wolf, Conditions.PARALYZED, hero, "Teste", 10, hero, "end", save
	)
	fixture.dice.load_values([5])
	fixture.play({"do": "end_turn"})
	check(wolf.conditions.has(Conditions.PARALYZED), "falhou no fim do turno perdido")
	check(fixture.battle.get_current().id == "hero_0", "paralisado, não age")
	fixture.dice.load_values([19])
	fixture.play({"do": "end_turn"})
	check(not wolf.conditions.has(Conditions.PARALYZED), "passou e se livrou")


func test_immune_creature_ignores_the_condition() -> void:
	var fixture := _create(["1s......."])
	fixture.start(["hero_0", "skeleton_1"])
	var skeleton := fixture.find("skeleton_1")
	check(
		not BattleEffects.add_condition(fixture.battle, skeleton, Conditions.POISONED),
		"um esqueleto não se envenena"
	)


func test_defenses_change_the_damage() -> void:
	var fixture := _create(["1s......."], 1, "cleric")
	fixture.start(["hero_0", "skeleton_1"])
	fixture.play(_hit("mace", "skeleton_1"), [18, 4])
	var damaged := fixture.last("damaged")
	check(damaged.amount == damaged.rolled * 2, "a maça quebra ossos em dobro")


func test_scenery_can_be_used_as_a_weapon() -> void:
	var fixture := _create(["1.w....."])
	fixture.battle.features = [{
		"id": "logs", "name": "Toras", "cell": Vector2i(1, 0), "uses": 1,
		"effect": {
			"damage": "2d6", "type": "bludgeoning", "save": "dexterity", "difficulty": 12,
			"radius": 5, "condition": "prone",
		},
	}]
	fixture.start(["hero_0", "wolf_1"])
	check(
		fixture.play({"do": "use_object", "object": "logs"}, [3, 2, 4]).is_empty(), "derruba as toras"
	)
	check(fixture.last("damaged").amount == 5, "o lobo não escapou")
	check(fixture.find("wolf_1").conditions.has(Conditions.PRONE), "e caiu")
	check(fixture.find("hero_0").vitality.hit_points == 12, "quem usou não se fere")
	fixture.pass_to("wolf_1")
	fixture.pass_to("hero_0")
	check(not fixture.play({"do": "use_object", "object": "logs"}).is_empty(), "só uma vez")


func test_refused_command_changes_nothing() -> void:
	var fixture := _create(ROW)
	fixture.start(["hero_0", "wolf_1"])
	var count := fixture.dice.count
	for command: Dictionary in [
		{"do": "fly"}, _hit("longsword", "wolf_1"), _hit("bite", "wolf_1"), _hit("longsword", "ninguém"),
		{"do": "move", "to": Vector2i(99, 0)}, {"do": "stabilize", "target": "wolf_1"},
		{"do": "use_object", "object": "nada"}, {"do": "death_save"}, {"do": "search"},
	]:
		check(not fixture.play(command).is_empty(), "recusa %s" % command)
	check(fixture.facts.is_empty() and fixture.dice.count == count, "sem dados nem fatos")


func test_every_roll_has_its_own_request() -> void:
	var fixture := _create(["1w......."])
	fixture.start(["hero_0", "wolf_1"])
	fixture.play(_hit("longsword", "wolf_1"), [15, 1])
	fixture.pass_to("wolf_1")
	fixture.pass_to("hero_0")
	fixture.play(_hit("longsword", "wolf_1"), [4])
	check(not fixture.last("attacked").hits, "o segundo ataque não repete o primeiro")


func _create(drawing: Array[String], count := 1, class_id := "warrior") -> BattleFixture:
	var heroes: Array[CharacterSheet] = []
	for index in count:
		heroes.append(_create_sheet(class_id))
	return BattleFixture.new(drawing, heroes)


## Humano com 14 + 1 em Força e Constituição e 13 + 1 em Destreza.
func _create_sheet(class_id: String, race_id := "human") -> CharacterSheet:
	var sheet := create_sheet_as(class_id, race_id, {
		"strength": 14, "dexterity": 13, "constitution": 14
	})
	sheet.character_name = "Teste"
	return sheet


func _hit(strike: String, target: String) -> Dictionary:
	return {"do": "attack", "strike": strike, "target": target}


func _preview(fixture: BattleFixture, strike: String, target := "wolf_1") -> Dictionary:
	var actor := fixture.battle.get_current()
	return BattleAttacks.preview(
		fixture.battle, actor, actor.find_strike(strike), fixture.find(target)
	)


func _list_disadvantages(
	fixture: BattleFixture, strike: String, target := "wolf_1"
) -> Array:
	return _preview(fixture, strike, target).disadvantages


## Leva alguém a 0, sem matar.
func _drop(fixture: BattleFixture, id: String) -> void:
	var fallen := fixture.find(id)
	BattleEffects.deal(
		fixture.battle, fallen, [Damage.new(fallen.vitality.hit_points, Damage.SLASHING)]
	)
