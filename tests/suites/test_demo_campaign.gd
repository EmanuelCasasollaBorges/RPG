extends DemoJourney
## Joga a campanha de demonstração do menu à narração final, só com os botões: os personagens andam
## de verdade, então um portão fechado ou um caminho bloqueado reprova o teste.
##
## Em algumas partidas, os dados dos testes da história são viciados: todos passam ou todos falham. Em
## outras, são de verdade, com uma semente, e o resultado é misturado. Os das lutas são sempre de
## verdade, e quem perde tenta de novo, como um grupo faria.


## Um jogador, sem desvios, sem acertar nenhum teste, devolvendo o coração.
func test_one_player_keeps_the_heart() -> void:
	await _start([InputDevice.KEYBOARD], _ALWAYS_FAIL)
	await _use("gate_tracks")
	await _solve_disappearance()
	check(_story.get_check_state("convince_ivo") == CheckLog.FAILED, "Ivo não se convenceu")
	await _talk("ivo")
	check(_heard("segredo nenhum"), "e pede discrição")
	await _follow_trail()
	await _free_teo(["Devolva o coração à pedra."])
	check(_heard("Cof!"), "Téo recebe o grupo na poeira")
	check(_story.get_object_state("altar_flame") == "lit", "a chama voltou")
	await _go_home_and_finish("keep")
	check(_story.get_quest_state("marta_tea") == QuestLog.AVAILABLE, "não aceita, não fracassa")
	_check_all_checks(CheckLog.FAILED, [
		"read_tracks", "convince_ivo", "notice_glade", "falling_stones"
	])
	_check_encounters({"basket_rats": "won", "camp_wolves": "won", "hall_watch": "won"})


## Dois jogadores que aceitam tudo, mas deixam o chá para depois.
func test_two_players_take_the_heart() -> void:
	await _start([0, 1], _ALWAYS_PASS)
	await _solve_disappearance()
	await _accept_side_quests()
	await _follow_trail()
	await _free_teo(["Precisamos conversar antes."])
	check(_story.get_decision("silver_heart").is_empty(), "dá para adiar a decisão")
	await _talk("teo", ["Vamos levar o coração."])
	check(_story.get_object_state("altar_flame") == "unlit", "a chama continua apagada")
	check(_story.has_received("silver_heart"), "o coração vai com o grupo")
	await _go_home_and_finish("take")
	check(_story.get_quest_state("marta_tea") == QuestLog.FAILED, "o chá não chegou a tempo")
	check(_story.get_quest_state("lino_crate") == QuestLog.ACTIVE, "a encomenda ainda espera")
	_check_encounters({"basket_rats": "won", "camp_wolves": "won", "hall_watch": "won"})


## Três jogadores que fazem tudo, passam em tudo, não lutam com ninguém e têm uma terceira saída.
func test_three_players_do_everything() -> void:
	await _start([0, 1, 2], _ALWAYS_PASS)
	await _use("gate_tracks")
	await _use("notice_board")
	await _visit("tavern")
	await _talk("rosa")
	await _use("teo_drawings")
	await _leave()
	await _solve_disappearance()
	await _accept_side_quests()
	await _talk("ivo", ["Mais alguma coisa", "Deixe com a gente."])
	check(_story.get_quest_state("forest_toll") == QuestLog.ACTIVE, "o pedágio, para quem quiser")
	await _visit("forest")
	await _use("apple_basket")
	await _talk("vado", ["Quanto isso rende"])
	check(_heard("padaria"), "Vado muda de ramo")
	check(_find_entity("vado") == null, "e vai embora")
	await _use("toll_chest")
	check(_story.has_received("silver_comb"), "o baú fica para o grupo")
	await _use("old_signpost")
	await _use("lost_crate")
	await _use("moon_mushrooms")
	await _use("wolf_grave")
	check(_story.is_objective_done("charcoal_trail", "find_glade"), "clareira encontrada")
	await _use("camp_fire")
	await _use("wolf_signs")
	check(_story.has_told("camp_free"), "os lobos mostram o caminho")
	await _follow_trail()
	await _visit("cave")
	await _use("fallen_watcher")
	await _use("keeper_book")
	await _use("teo_bag")
	await _use("alcove_chest")
	check(_story.has_received("wolf_medal"), "as oferendas, inteiras")
	await _open_grate()
	await _use("wolf_inscription")
	await _use("dark_wall")
	check(_find_entity("wall_paintings") == null, "sem luz, só uma parede escura")
	_story.get_hero(0).pack.add("torch")
	await _use_item(0, "torch")
	await _use("wall_paintings")
	check(_find_entity("dark_wall") == null, "com a tocha, as cores aparecem")
	for player in 3:
		_story.get_hero(player).pack.add("healers_kit")
	await _free_teo(["Deixe eu ver esse pé. (Kit", "Devolva. E a vila inteira"])
	check(_heard("Vocês não são lobos!"), "Téo recebe o grupo sem susto")
	check(_heard("torcido os dois"), "e fica de pé")
	await _leave()
	await _leave()
	await _talk("ivo")
	check(_story.get_quest_state("forest_toll") == QuestLog.COMPLETED, "Ivo paga o combinado")
	await _visit("house")
	await _talk("marta")
	check(_story.get_quest_state("marta_tea") == QuestLog.COMPLETED, "o chá chegou a tempo")
	await _leave()
	await _visit("shop")
	await _talk("lino")
	check(_story.get_quest_state("lino_crate") == QuestLog.COMPLETED, "encomenda entregue")
	await _leave()
	await _go_home_and_finish("share")
	for quest_id in _story.campaign.get_quest_ids():
		check(_story.get_quest_state(quest_id) == QuestLog.COMPLETED, "%s concluída" % quest_id)
		for objective: Dictionary in _story.campaign.find_quest(quest_id).objectives:
			check(_story.is_objective_done(quest_id, objective.id), "%s feito" % objective.id)
	_check_all_checks(CheckLog.PASSED, [
		"read_tracks", "convince_ivo", "notice_glade", "mushroom_spores", "force_alcove",
		"falling_stones", "read_inscription", "distract_rats", "reason_toll", "calm_wolves",
		"dismiss_watch",
	])
	_check_encounters({
		"basket_rats": "avoided", "toll_gang": "avoided", "camp_wolves": "avoided",
		"hall_watch": "avoided",
	})
	check(_fights.is_empty(), "sem nenhuma luta")
	check(_get_experience() == _count_possible_experience(), "e com toda a experiência")


## Quatro jogadores que tentam tudo e falham em tudo. Ainda assim, há saída, e até recompensa.
func test_four_players_fail_every_check() -> void:
	await _start([InputDevice.KEYBOARD, 1, 2, 3], _ALWAYS_FAIL, "rogue")
	await _use("gate_tracks")
	check(_story.get_check_history().size() == 1, "uma tentativa de cada vez")
	for _time in 4:
		await _use("gate_tracks")
	check(_story.get_check_history().size() == 4, "cada um tenta uma vez, e ninguém repete")
	await _talk("helena", ["Vamos encontrá-lo."])
	await _visit("smithy")
	await _talk("bento")
	for _time in 5:
		await _use("teo_chest")
	check(_story.get_object_state("teo_chest") == "closed", "a fechadura resiste aos quatro")
	await _talk("bento")
	check(_heard("Riscaram a fechadura"), "e Bento percebe")
	await _leave()
	await _solve_disappearance()
	await _accept_side_quests()
	await _visit("forest")
	await _use("apple_basket")
	await _use("moon_mushrooms")
	await _talk("vado", ["A guarda da vila"])
	check(_heard("não leram a tabuleta"), "Vado chama Ruga")
	check(_story.is_encounter("toll_gang", "won"), "e o pedágio acaba à força")
	check(_find_entity("vado") == null, "sem Vado no mapa")
	await _use("camp_fire")
	await _use("camp_fire")
	check(not _story.resting.is_camping(), "ninguém dorme com os lobos à espreita")
	await _use("wolf_signs")
	_rests = [Hero.SHORT_REST, Hero.LONG_REST]
	await _use("camp_fire")
	check(_story.is_met([{"rested": "teo_camp", "is": true}]), "o grupo se recupera junto ao fogo")
	check(_story.has_told("camp_morning") and _story.clock.get_day() == 2, "e acorda no outro dia")
	await _follow_trail()
	await _visit("cave")
	await _use("fallen_watcher")
	await _use("alcove_chest")
	check(_story.get_object_state("alcove_chest") == "open", "o baú abre, mas quebra")
	check(not _story.has_received("wolf_medal"), "e a medalha se perde")
	check(_story.get_rewards()[-1].gold == 10, "sobra um pouco de ouro: %d" % _story.get_rewards()[-1].gold)
	await _open_grate()
	for _time in 5:
		await _use("wolf_inscription")
	check(not _story.has_flag("knows_pact"), "ninguém entende a inscrição")
	await _free_teo(["Devolva o coração à pedra."])
	await _go_home_and_finish("keep")
	# Com Vado, ou se assusta ou se negocia: a primeira tentativa já decide. E ninguém cantou.
	var tried := _story.campaign.checks.keys()
	tried.erase("reason_toll")
	tried.erase("haggle_rosa")
	_check_all_checks(CheckLog.FAILED, tried)
	_check_encounters({
		"basket_rats": "won", "toll_gang": "won", "camp_wolves": "won", "hall_watch": "won"
	})


## Com sorte e azar misturados, grupos de qualquer tamanho e classe chegam a um final.
func test_mixed_luck_alone() -> void:
	await _play_with_real_dice(["cleric"])


func test_mixed_luck_in_a_pair() -> void:
	await _play_with_real_dice(["warrior", "mage"])


func test_mixed_luck_for_a_lone_warrior() -> void:
	await _play_with_real_dice(["warrior"])


func test_mixed_luck_for_a_lone_rogue() -> void:
	await _play_with_real_dice(["rogue"])


func test_mixed_luck_for_a_lone_mage() -> void:
	await _play_with_real_dice(["mage"])


func test_mixed_luck_with_warrior_and_cleric() -> void:
	await _play_with_real_dice(["warrior", "cleric"])


func test_mixed_luck_with_rogue_and_mage() -> void:
	await _play_with_real_dice(["rogue", "mage"])


func test_mixed_luck_with_two_warriors() -> void:
	await _play_with_real_dice(["warrior", "warrior"])


func test_mixed_luck_with_two_mages() -> void:
	await _play_with_real_dice(["mage", "mage"])


## A magia abre outros caminhos, mas nenhum que só ela abra.
func test_magic_solves_what_others_fight() -> void:
	await _start([0, 1], _ALWAYS_PASS, "", "human", ["cleric", "mage"])
	var magic := _story.get_hero(1).magic
	magic.cantrips.assign(["light", "mage_hand", "fire_bolt"])
	magic.book.append("detect_magic")
	await _solve_disappearance()
	check(_story.heroes[0].level == 2, "saem da vila no nível 2")
	await _visit("forest")
	await _walk_to(_get_spot("apple_basket"), 60.0)
	await _read()
	await _cast(1, "mage_hand", "Cesta tombada")
	check(_story.is_encounter("basket_rats", "avoided"), "os ratos seguem a mão")
	await _walk_to(_get_spot("toll_stash"), 150.0)
	await _read()
	await _cast(1, "mage_hand", "Baú do pedágio")
	check(_story.is_encounter("toll_gang", "avoided"), "Ruga tem medo de fantasmas")
	await _cast(1, "detect_magic")
	check(_story.magic.is_sensing() and not magic.has_spent_slots(), "um ritual não gasta espaço")
	await _use("toll_chest")
	check(_story.has_received("luckstone"), "e o baú zumbe antes de abrir")
	# Pela clareira, longe dos lobos.
	await _use("wolf_grave")
	await _walk_to(_get_spot("camp_fire"), 120.0)
	await _read()
	await _cast(1, "fire_bolt", "Fogueira do acampamento")
	check(_story.get_object_state("camp_fire") == "lit", "o fogo pega de longe")
	await _use("wolf_signs")
	await _follow_trail()
	check(_story.heroes[1].level == 3, "entram na caverna no nível 3")
	await _visit("cave")
	await _use("fallen_watcher")
	check(not _story.is_met([{"light": true}]), "ninguém leva uma luz")
	await _cast(1, "light")
	await _open_grate()
	await _use("wall_paintings")
	check(_story.has_flag("knows_pact"), "a luz mostra a promessa")
	while _turn % 2 != 0:
		_turn += 1
	var slots := _story.get_hero(0).magic.get_slots_left(1)
	await _free_teo(["Deixe eu ver esse pé. (Curar", "Devolva. E a vila inteira"])
	check(_story.get_hero(0).magic.get_slots_left(1) == slots - 1, "a cura de Téo gasta um espaço")
	await _go_home_and_finish("share")
	check(_fights.is_empty(), "sem nenhuma luta")


func test_mixed_luck_with_three() -> void:
	await _play_with_real_dice(["rogue", "mage", "cleric"])


func test_mixed_luck_with_four() -> void:
	await _play_with_real_dice(["warrior", "rogue", "mage", "cleric"])


## Quem está ferido dorme na taverna: de graça na primeira noite, pagando nas outras.
func test_tired_party_sleeps_at_the_tavern() -> void:
	await _start([0, 1], _ALWAYS_PASS)
	await _solve_disappearance()
	_hurt_everyone()
	var gold := _story.goods.purse.copper
	await _visit("tavern")
	_rests = [Hero.LONG_REST]
	await _talk("rosa", ["Queremos camas"])
	check(_is_everyone_fine() and _story.clock.get_day() == 2, "acordam inteiros, no dia seguinte")
	check(_story.goods.purse.copper == gold and _story.has_told("inn_morning"), "por conta da vila")

	_hurt_everyone()
	_rests = [Hero.LONG_REST]
	await _talk("rosa", ["Outra noite aqui", "Combinado."])
	check(not _is_everyone_fine() and _story.goods.purse.copper == gold, "de manhã, ninguém dorme de novo")

	_story.pass_time(12 * Clock.HOUR)
	_rests = [Hero.LONG_REST]
	await _talk("rosa", ["Outra noite aqui", "Combinado."])
	check(_is_everyone_fine() and _story.clock.get_day() == 3, "outra noite")
	check(_story.goods.purse.copper == gold - 100, "cinco de prata por pessoa")

	_hurt_everyone()
	_story.pass_time(12 * Clock.HOUR)
	_rests = [Hero.LONG_REST]
	await _talk("rosa", ["Outra noite aqui", "E se a gente cantar"])
	check(_heard("três jarras") and _is_everyone_fine(), "quem canta negocia")
	check(_story.goods.purse.copper == gold - 160, "e paga três")

	_hurt_everyone()
	_story.pass_time(12 * Clock.HOUR)
	_story.goods.purse.pay(_story.goods.purse.copper)
	_rests = [Hero.LONG_REST]
	await _talk("rosa", ["Outra noite aqui", "Estamos sem moedas."])
	check(_is_everyone_fine(), "e quem não tem nada lava a louça")


## Os ratos que escaparam de dia seguem o cheiro da comida até as barracas.
func test_rats_raid_the_camp_at_night() -> void:
	await _start([0, 1], _ALWAYS_PASS)
	await _solve_disappearance()
	await _visit("forest")
	_story.apply([{"avoid_encounter": "camp_wolves"}])
	await _read()
	_place_group("camp_fire")
	await _use("camp_fire")
	_story.pass_time(21 * Clock.HOUR - _story.clock.get_time_of_day())
	await _read()
	_hurt_everyone()
	var food := _story.goods.count_food()
	_rests = [Hero.LONG_REST]
	await _use("camp_fire")
	check(_story.is_encounter("night_rats", "won"), "a luta no meio da noite")
	check(_story.goods.count_food() == food and not _is_everyone_fine(), "o descanso não valeu")
	_hurt_everyone()
	_rests = [Hero.LONG_REST]
	await _use("camp_fire")
	check(_is_everyone_fine() and _story.goods.count_food() == food - 2, "e depois dormem em paz")


## Antes da caverna, o mestre deixa o grupo parar além do limite do dia.
func test_one_more_stop_before_the_cave() -> void:
	await _start([0, 1], _ALWAYS_PASS)
	await _solve_disappearance()
	await _visit("forest")
	await _use("camp_fire")
	await _use("wolf_signs")
	for _time in 2:
		_story.get_hero(0).talent_uses.spend("second_wind")
		_rests = [Hero.SHORT_REST]
		await _use("camp_fire")
		check(_story.get_hero(0).talent_uses.find_problem("second_wind").is_empty(), "voltou")
	_story.get_hero(0).talent_uses.spend("second_wind")
	check(_story.resting.find_limit(Hero.SHORT_REST).begins_with("O grupo já parou"), "chega por hoje")
	await _follow_trail()
	check(_story.has_told("breath_before_the_cave"), "o mestre libera")
	_rests = [Hero.SHORT_REST]
	await _use("camp_fire")
	check(_story.get_hero(0).talent_uses.find_problem("second_wind").is_empty(), "mais uma pausa")


func _hurt_everyone() -> void:
	for player: int in _story.heroes:
		hurt(_story.get_hero(player).vitality, 1)


func _is_everyone_fine() -> bool:
	return _story.heroes.keys().all(func(player: int) -> bool:
		var vitality := _story.get_hero(player).vitality
		return vitality.hit_points == vitality.max_hit_points
	)


func _place_group(spot: String) -> void:
	var center := _get_spot(spot)
	for character in get_characters(_world):
		character.global_position = center + Vector2(40.0 * character.slot.index - 20.0, 50.0)


## Um par que vende, compra, equipa, bebe, divide o tesouro e paga o pedágio.
func test_pair_trades_along_the_way() -> void:
	await _start([0, 1], _ALWAYS_PASS)
	check(_story.goods.purse.copper == 2000, "dez moedas de cada um")
	await _solve_disappearance()
	check(
		_story.goods.count("healing_potion") == 4 and _story.get_hero(0).pack.count("healing_potion") < 4,
		"as poções da prefeita foram divididas"
	)
	_orders = ["crowbar", "healers_kit"]
	await _visit("shop")
	await _talk("lino", ["O que há nas prateleiras?"])
	check(_orders.is_empty() and _story.goods.count("crowbar") == 1, "um pé de cabra")
	check(_story.goods.purse.copper == 1300, "por 2, e o kit por 5")
	await _leave()
	_sales = ["healing_potion"]
	await _visit("tavern")
	await _talk("quiteria", ["Vamos ver os frascos."])
	check(_story.goods.purse.copper == 3800, "uma poção volta para a prateleira")
	await _leave()
	await _visit("forest")
	await _talk("vado", ["Trinta moedas"])
	check(_heard("padaria"), "Vado aceita")
	check(_story.is_encounter("toll_gang", "avoided"), "sem luta")
	check(_story.goods.purse.copper == 800, "e o grupo fica com o troco")
	await _use("toll_chest")
	check(_story.goods.purse.copper == 4800, "o baú compensa")
	var owner := 0 if _story.get_hero(0).pack.has("luckstone") else 1
	var hero := _story.get_hero(owner)
	check(hero.pack.has("luckstone"), "alguém ficou com a pedra da sorte")
	await _use_item(owner, "luckstone")
	check(hero.sheet.equipment.get_item(Equipment.AMULET).id == "luckstone", "e a pôs no pescoço")
	_story.dice.source = LoadedDice.new([4])
	var drinker := 0 if _story.get_hero(0).pack.has("healing_potion") else 1
	hurt(_story.get_hero(drinker).vitality, 1)
	await _use_item(drinker, "healing_potion")
	check(_story.get_hero(drinker).vitality.hit_points > 1, "a poção funciona fora da luta")
	for slot in PlayerRoster.get_occupied_slots():
		check(slot.sheet.equipment.get_item(Equipment.AMULET) == null, "a ficha original não muda")


## Vencido o pedágio antes do pedido, Ivo já sabe e paga na primeira conversa.
func test_toll_can_be_solved_before_it_is_asked() -> void:
	await _start([0, 1], _ALWAYS_PASS)
	await _solve_disappearance()
	await _visit("forest")
	await _talk("vado", ["A guarda da vila"])
	await _leave()
	await _talk("ivo")
	check(_heard("Foram vocês?"), "Ivo ouviu falar")
	check(_story.get_quest_state("forest_toll") == QuestLog.COMPLETED, "missão concluída na hora")


## Um ladino abre o baú antes de falar com Ivo. A história muda, mas continua.
func test_rogue_opens_the_chest_without_the_key() -> void:
	await _start([0, 1], _ALWAYS_PASS, "rogue")
	await _visit("smithy")
	await _use("teo_chest")
	check(_story.get_check_history().is_empty(), "sem a missão, ninguém mexe no baú alheio")
	await _leave()
	await _talk("helena", ["Vamos encontrá-lo."])
	await _visit("smithy")
	await _talk("bento")
	await _use("teo_chest")
	check(_story.has_received("forest_map"), "o mapa, sem a chave")
	await _talk("bento")
	check(_heard("Abriram sem a chave?"), "Bento se espanta")
	await _leave()
	await _talk("ivo", ["A fechadura não resistiu"])
	check(_story.is_objective_done("missing_teo", "ask_guard"), "Ivo conta o que viu")
	check(_story.is_objective_done("missing_teo", "search_chest"), "e o baú já conta")
	check(_story.goods.count("teo_key") == 0, "a chave fica com ele")
	await _talk("ivo")
	check(_heard("outra tranca"), "desconfiado")
	await _visit("house")
	await _talk("marta")
	await _leave()
	await _talk("helena", ["Ele seguiu este mapa"])
	check(_story.get_quest_state("missing_teo") == QuestLog.COMPLETED, "capítulo 1")


## Quem tem a Percepção passiva alta nota o caminho sem rolar.
func test_sharp_eyes_need_no_dice() -> void:
	await _start([0], _ALWAYS_FAIL, "cleric", "elf")
	var test := D20Test.for_skill(_story.heroes[0], Skills.PERCEPTION)
	check(test.get_passive_score() == 14, "atento: 10 + 2 + 2")
	await _solve_disappearance()
	await _follow_trail()
	check(_story.has_told("glade_noticed"), "o mestre conta")
	check(_story.get_check_state("notice_glade") == CheckLog.UNTRIED, "sem pedir teste")
	check(_story.get_journal().any(
		func(entry: String) -> bool: return entry.begins_with("A leste da encruzilhada")
	), "e anota no diário")


## O que está fechado barra de verdade, e tentar antes da hora não estraga a história.
func test_closed_ways_stay_closed_until_their_time() -> void:
	await _start([0, 1], _ALWAYS_PASS)
	check(not _can_walk_to("forest_path"), "o portão fecha a trilha")
	await _use("forest_gate")
	check(_story.get_object_state("forest_gate") == "closed", "trancado")
	await _talk("ivo")
	check(_story.goods.count("teo_key") == 0, "sem a missão, Ivo não entrega a chave")
	await _visit("smithy")
	await _use("teo_chest")
	check(_story.get_object_state("teo_chest") == "closed", "baú trancado")
	await _leave()
	await _solve_disappearance()
	await _visit("forest")
	await _use("cave_mouth")
	check(_story.current_map == "forest", "sem pistas, ninguém entra na caverna")
	await _follow_trail()
	await _visit("cave")
	check(not _can_walk_to("altar"), "a grade fecha o santuário")
	await _use("shrine_grate")
	await _use("lever_west")
	await _use("lever_east")
	check(_story.get_object_state("shrine_grate") == "closed", "falta baixar a do meio")
	await _use("lever_west")
	await _use("lever_middle")
	check(_story.get_object_state("shrine_grate") == "closed", "e a ordem não importa")
	await _use("lever_west")
	check(_story.get_object_state("shrine_grate") == "open", "combinação certa")
	await wait_physics(60)
	check(_can_walk_to("altar"), "passagem livre")


## Ninguém fica fora dos mapas nem repete a mesma fala a história toda.
func test_everyone_appears_and_changes_with_the_story() -> void:
	var campaign := CampaignLoader.new().load_from(_DEMO_DIRECTORY)
	var speakers: Dictionary[String, bool] = {}
	for map_id: String in campaign.maps:
		for entity: Dictionary in campaign.maps[map_id].entities:
			if entity.kind == "npc":
				speakers[entity.npc] = true
	check(speakers.size() == campaign.npcs.size(), "todos aparecem em algum mapa")
	for npc_id: String in campaign.npcs:
		var dialogue := campaign.find_dialogue(campaign.npcs[npc_id].dialogue)
		check(dialogue.starts.size() >= 4, "%s muda com a história" % npc_id)


## Joga a campanha inteira tentando a saída sem luta de cada encontro, com dados de verdade.
func _play_with_real_dice(party: Array) -> void:
	var devices: Array[int] = []
	devices.assign(range(party.size()))
	await _start(devices, _REAL_DICE, "", "human", party)
	await _use("gate_tracks")
	await _solve_disappearance()
	await _accept_side_quests()
	await _visit("forest")
	await _use("apple_basket")
	await _talk("vado", ["A guarda da vila"])
	check(_find_entity("vado") == null, "Vado vai embora, com ou sem luta")
	await _rest_if_needed()
	await _use("camp_fire")
	await _use("wolf_signs")
	_rests = [Hero.SHORT_REST, Hero.LONG_REST]
	await _use("camp_fire")
	await _use("moon_mushrooms")
	await _follow_trail()
	await _visit("cave")
	await _use("fallen_watcher")
	await _use("alcove_chest")
	await _open_grate()
	await _use("wolf_inscription")
	await _free_teo(["Devolva o coração à pedra."])
	await _go_home_and_finish("keep")
	var results := _story.campaign.checks.keys().map(_story.get_check_state)
	check(results.has(CheckLog.PASSED) and results.has(CheckLog.FAILED), "sorte misturada")
	for encounter_id: String in _story.campaign.encounters:
		# Os ratos só vêm à noite se escaparam de dia e se nenhum lobo guarda o fogo.
		if encounter_id != "night_rats":
			check(_story.is_encounter(encounter_id, "over"), "%s superado" % encounter_id)
	check(_get_experience() > 0, "com experiência")
	check(_growths > 0, "níveis escolhidos pela janela")
	for player: int in _story.heroes:
		check(_story.heroes[player].level == 3, "nível %d no fim" % _story.heroes[player].level)


## Confere que estes testes, e só eles, foram resolvidos, com este resultado.
func _check_all_checks(state: String, check_ids: Array) -> void:
	for check_id: String in _story.campaign.checks:
		var expected := state if check_id in check_ids else CheckLog.UNTRIED
		var found := _story.get_check_state(check_id)
		check(found == expected, "teste %s: %s" % [check_id, found])


## Confere como acabou cada encontro citado, e que os outros nem aconteceram. As lutas perdidas
## foram repetidas, então a última de cada encontro é uma vitória.
func _check_encounters(outcomes: Dictionary) -> void:
	for encounter_id: String in _story.campaign.encounters:
		var expected: String = outcomes.get(encounter_id, "pending")
		check(_story.is_encounter(encounter_id, expected), "%s: %s" % [encounter_id, expected])
		var fights := _fights.filter(
			func(fight: Dictionary) -> bool: return fight.encounter == encounter_id
		)
		var has_won: bool = not fights.is_empty() and fights[-1].outcome == Battle.VICTORY
		check(has_won == (expected == "won"), "%s: %d lutas" % [encounter_id, fights.size()])


func _get_experience() -> int:
	return _story.get_rewards().reduce(
		func(sum: int, reward: Dictionary) -> int: return sum + reward.experience, 0
	)


## Toda a experiência das missões, dos encontros e das descobertas, para este grupo.
func _count_possible_experience() -> int:
	var found: Dictionary[String, int] = {}
	for part: Dictionary in [_story.campaign.maps, _story.campaign.checks]:
		_find_rewards(part, found)
	_find_rewards(_story.campaign.find_dialogue("teo").find_node("explain"), found)
	var total: int = found.values().reduce(func(sum: int, one: int) -> int: return sum + one, 0)
	for quest_id in _story.campaign.get_quest_ids():
		total += _story.campaign.find_quest(quest_id).reward.experience
	for encounter_id: String in _story.campaign.encounters:
		# Os ratos só vêm à noite se escaparam de dia e se nenhum lobo guarda o fogo.
		if encounter_id != "night_rats":
			total += _story.get_encounter_reward(encounter_id).experience
	return total


## Junta, pelo identificador, a experiência de cada recompensa entre os efeitos.
func _find_rewards(data: Variant, found: Dictionary[String, int]) -> void:
	if data is Array:
		for part: Variant in data:
			_find_rewards(part, found)
	elif data is Dictionary:
		if data.get("reward") is Dictionary and data.has("id") and data.reward.has("experience"):
			found[data.id] = data.reward.experience
		for part: Variant in data.values():
			_find_rewards(part, found)
