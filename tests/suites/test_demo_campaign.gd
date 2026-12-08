extends TestSuite
## Joga a campanha de demonstração do menu à narração final, só com os botões: os personagens andam
## de verdade, então um portão fechado ou um caminho bloqueado reprova o teste.
##
## Em algumas partidas, os dados dos testes da história são viciados: todos passam ou todos falham. Em
## outras, são de verdade, com uma semente, e o resultado é misturado. Os das lutas são sempre de
## verdade, e quem perde tenta de novo, como um grupo faria.

const _DEMO_DIRECTORY := "res://campaigns/missing_villager"
## Passo da busca por caminhos e folga em volta dos obstáculos, em pixels.
const _STEP := 16
const _BODY_RADIUS := 9.0
const _ALWAYS_PASS := 20
const _ALWAYS_FAIL := 1
## Dados de verdade também nos testes da história.
const _REAL_DICE := 0
const _SIDES: Array[Vector2i] = [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]

var _world: World
var _story: Story
var _events: Array[GameEvent] = []
## O que foi dito na última conversa, página por página.
var _last_talk: Array[String] = []
## Quem age da próxima vez. Os jogadores se revezam.
var _turn := 0
## Valor dos testes da história.
var _value := 0
## O que comprar e o que vender na próxima loja.
var _orders: Array[String] = []
var _sales: Array[String] = []
## Como acabou cada luta, na ordem, com o encontro e o resultado.
var _fights: Array[Dictionary] = []
## Quantas vezes o grupo confirmou algo na janela de evolução.
var _growths := 0


func _ready() -> void:
	GameEvents.published.connect(_on_event_published)


func _exit_tree() -> void:
	NextAdventure.campaign_directory = _DEMO_DIRECTORY
	BattleStage.is_instant = false
	BattleStage.is_automatic = false
	GrowthWindow.is_automatic = true


func _on_event_published(event: GameEvent) -> void:
	_events.append(event)
	match event.type:
		GameEvent.BATTLE_STARTED:
			_story.dice.source = DiceSource.from_seed(_fights.size() + 1)
		GameEvent.BATTLE_ENDED:
			_fights.append(event.data)
			_load_dice()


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
	await _use("wolf_signs")
	await _use("camp_fire")
	check(_story.is_met([{"rested": "camp_fire", "is": true}]), "o grupo se recupera junto ao fogo")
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
	# Com Vado, ou se assusta ou se negocia: a primeira tentativa já decide.
	var tried := _story.campaign.checks.keys()
	tried.erase("reason_toll")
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


## Quem está ferido dorme na taverna, uma noite em cada parte da história.
func test_tired_party_sleeps_at_the_tavern() -> void:
	await _start([0, 1], _ALWAYS_PASS)
	await _solve_disappearance()
	for player in 2:
		hurt(_story.get_hero(player).vitality, 1)
	await _visit("tavern")
	await _talk("rosa", ["Queremos camas"])
	for player in 2:
		var vitality := _story.get_hero(player).vitality
		check(vitality.hit_points == vitality.max_hit_points, "acordam inteiros")
	await _talk("rosa", ["Fica para a volta."])
	await _leave()
	hurt(_story.get_hero(0).vitality, 1)
	await _visit("tavern")
	await _talk("rosa", ["Cante para nós."])
	check(_story.get_hero(0).vitality.hit_points == 1, "a segunda noite é só no capítulo 3")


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
		check(_story.is_encounter(encounter_id, "over"), "%s superado" % encounter_id)
	check(_get_experience() > 0, "com experiência")
	check(_growths > 0, "níveis escolhidos pela janela")
	for player: int in _story.heroes:
		check(_story.heroes[player].level == 3, "nível %d no fim" % _story.heroes[player].level)


## Vai do menu à vila, com heróis salvos, um para cada jogador. Todo dado cai em `value`, a não ser
## com `_REAL_DICE`. Com `party`, cada herói tem a própria classe.
func _start(
	devices: Array[int], value: int, class_id := "warrior", race_id := "human", party := []
) -> void:
	var names: Array[String] = ["Ana", "Bia", "Caio", "Davi"]
	for index in devices.size():
		var sheet := create_sheet_as(class_id if party.is_empty() else party[index], race_id)
		sheet.character_name = names[index]
		sheet.apply_standard_set()
		choose_skills(sheet)
		CharacterStore.save(sheet)
	_turn = 0
	_value = value
	_fights.clear()
	_growths = 0
	BattleStage.is_instant = true
	BattleStage.is_automatic = true
	# Com dados de verdade, cada um sobe de nível pela janela, com os próprios botões.
	GrowthWindow.is_automatic = value != _REAL_DICE
	SceneRouter.go_to_main_menu()
	await wait_frames(3)
	await confirm(devices[0])
	await wait_frames(3)
	for device in devices:
		await confirm(device)
	await _press_start(devices[0])
	check(current_screen() is CharacterCreation, "escolha dos personagens")
	for index in devices.size():
		for _row in index + 1:
			await _press_down(devices[index])
		await confirm(devices[index])
	check(PlayerRoster.is_everyone_ready(), "todos com personagem")
	await _press_start(devices[0])
	_world = current_screen() as World
	check(_world != null, "aventura iniciada")
	_story = _world.get_node("Story")
	_load_dice()
	check(_get_window() == null, "a narração espera a tela clarear")
	await _read()
	check(_story.has_told("opening") and _story.get_journal().size() == 1, "abertura no diário")


## Dados dos testes da história. Com os de verdade, a semente muda a cada luta e a cada grupo.
func _load_dice() -> void:
	if _value == _REAL_DICE:
		_story.dice.source = DiceSource.from_seed(100 * _story.heroes.size() + _fights.size())
	else:
		_story.dice.source = LoadedDice.new([_value])


## Se alguém estiver mal, volta à taverna para dormir, como um grupo prudente.
func _rest_if_needed() -> void:
	var is_hurt := _story.heroes.keys().any(func(player: int) -> bool:
		var vitality := _story.get_hero(player).vitality
		return vitality.hit_points * 2 < vitality.max_hit_points
	)
	if is_hurt:
		await _leave()
		await _visit("tavern")
		await _talk("rosa", ["Queremos camas"])
		await _leave()
		await _visit("forest")


## Capítulo 1: da prefeita ao mapa no baú, e de volta.
func _solve_disappearance() -> void:
	if _story.get_quest_state("missing_teo") == QuestLog.AVAILABLE:
		await _talk("helena", ["Quem é Téo?", "Vamos encontrá-lo."])
	check(_story.get_quest_state("missing_teo") == QuestLog.ACTIVE, "missão recebida")
	await _visit("house")
	await _talk("marta")
	await _leave()
	await _talk("ivo", ["Segredo nenhum vale a vida dele."])
	check(_story.goods.count("teo_key") == 1, "chave do baú")
	await _visit("smithy")
	await _talk("bento")
	await _use("teo_chest")
	check(_story.has_received("forest_map"), "mapa do avô")
	check(_story.goods.count("teo_key") == 0, "a chave fica na fechadura")
	await _leave()
	await _talk("helena", ["Ele seguiu este mapa"])
	check(_story.get_quest_state("missing_teo") == QuestLog.COMPLETED, "capítulo 1")
	check(_story.get_quest_state("charcoal_trail") == QuestLog.ACTIVE, "o mestre abre o capítulo 2")


func _accept_side_quests() -> void:
	await _visit("house")
	await _talk("marta", ["Traremos os cogumelos."])
	await _leave()
	await _visit("shop")
	await _talk("lino", ["O que há na caixa?", "Se estiver no caminho"])
	await _leave()
	for quest_id: String in ["marta_tea", "lino_crate"]:
		check(_story.get_quest_state(quest_id) == QuestLog.ACTIVE, "%s aceita" % quest_id)


## Capítulo 2: as pistas da floresta até a boca da caverna.
func _follow_trail() -> void:
	await _visit("forest")
	await _use("river_marks")
	await _use("camp_notes")
	await _walk_to(_get_spot("cave_mouth"), 60.0)
	await _read()
	check(_story.get_quest_state("charcoal_trail") == QuestLog.COMPLETED, "capítulo 2")
	check(_story.get_quest_state("wolf_stone") == QuestLog.ACTIVE, "o mestre abre o capítulo 3")


## Capítulo 3: as alavancas, Téo e a decisão.
func _free_teo(answers: Array[String]) -> void:
	await _visit("cave")
	if _story.get_object_state("shrine_grate") == "closed":
		await _open_grate()
	await _talk("teo", answers)
	check(_story.is_objective_done("wolf_stone", "find_teo"), "Téo encontrado")


func _open_grate() -> void:
	for lever: String in ["lever_west", "lever_middle", "lever_east"]:
		await _use(lever)
	check(_story.get_object_state("shrine_grate") == "open", "o mestre abre a grade")
	check(_story.get_check_state("falling_stones") != CheckLog.UNTRIED, "e as pedras caem")
	await wait_physics(60)


## Confere que estes testes, e só eles, foram resolvidos, com este resultado.
func _check_all_checks(state: String, check_ids: Array) -> void:
	for check_id: String in _story.campaign.checks:
		var expected := state if check_id in check_ids else CheckLog.UNTRIED
		var found := _story.get_check_state(check_id)
		check(found == expected, "teste %s: %s" % [check_id, found])


## Verdadeiro se a última conversa passou por uma fala com esse texto.
func _heard(text: String) -> bool:
	return _last_talk.any(func(line: String) -> bool: return text in line)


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


func _go_home_and_finish(decision: String) -> void:
	check(_story.get_decision("silver_heart") == decision, "decisão: %s" % decision)
	for _trip in 3:
		if _story.current_map != "village":
			await _leave()
	check(_find_entity("teo") != null, "Téo já está na praça")
	await _talk("helena")
	check(_story.get_quest_state("wolf_stone") == QuestLog.COMPLETED, "capítulo 3")
	for ending: String in ["keep", "take", "share"]:
		check(_story.has_told("ending_%s" % ending) == (ending == decision), "final %s" % ending)
	check(_story.has_told("epilogue"), "narração de encerramento")
	var told := _events.filter(func(event: GameEvent) -> bool:
		return event.type == GameEvent.NARRATION_ENDED
	)
	check(told[-1].data.narration == "epilogue", "lida até o fim")
	check(not _world.get_node("Party").is_frozen, "e a vila continua aberta")
	await _visit("house")
	check(_find_entity("teo") != null, "Téo voltou para casa")
	await _talk("teo")


## Vai a pé até a entidade, usa o botão e lê tudo o que aparecer.
func _use(object_id: String) -> void:
	await _interact(object_id)
	await _read()


## Conversa com o NPC. Cada resposta é dada, na ordem, quando aparecer; sem nenhuma, vale a
## primeira.
func _talk(npc_id: String, answers: Array[String] = []) -> void:
	await _interact(npc_id)
	check(_get_window() is DialogueBox, "conversa com %s" % npc_id)
	_last_talk.clear()
	var pending := answers.duplicate()
	await _read(pending)
	check(pending.is_empty(), "%s: faltou responder %s" % [npc_id, pending])


## Leva o grupo pela passagem do mapa atual que dá no mapa pedido.
func _visit(map_id: String) -> void:
	if _story.current_map == map_id:
		return
	if map_id == "forest" and _story.get_object_state("forest_gate") == "closed":
		await _use("forest_gate")
		await wait_physics(60)
	for entity: Dictionary in _story.campaign.maps[_story.current_map].entities:
		if entity.get("to") == null or entity.to.map != map_id:
			continue
		if entity.kind == "exit":
			await _walk_to(_get_spot(entity.spot), 4.0)
		else:
			await _interact(entity.id)
		for _tick in 300:
			await wait_physics(1)
			if _story.current_map == map_id and not _is_travelling():
				break
		break
	check(_story.current_map == map_id, "viagem para %s" % map_id)
	await _read()


## Sai do mapa pela passagem que volta.
func _leave() -> void:
	var parents := {"cave": "forest"}
	await _visit(parents.get(_story.current_map, "village"))


func _interact(id: String) -> void:
	var entity := _find_entity(id)
	check(entity != null, "%s está no mapa" % id)
	if entity == null:
		return
	var interactable: Interactable = entity.get_node("Interactable")
	await _walk_to(interactable.global_position, 30.0)
	await _read()
	var characters := get_characters(_world)
	var character := characters[_turn % characters.size()]
	_turn += 1
	check(
		character.interactor.target == interactable,
		"%s ao alcance de %s" % [id, character.slot.get_label()]
	)
	await confirm(character.slot.device_id)
	await wait_physics(2)


## Passa por todas as janelas, com o botão de quem comanda cada uma. Antes, espera a viagem em
## curso.
func _read(answers: Array[String] = []) -> void:
	for _tick in 300:
		if not _is_travelling() or _is_fighting():
			break
		await wait_physics(1)
	for _press in 200:
		await _fight()
		var window := _get_window()
		if window == null:
			await wait_physics(2)
			if _is_fighting() or _get_window() != null:
				continue
			break
		if window is CheckWindow:
			await _roll(window)
			continue
		if window is GrowthWindow:
			_growths += 1
			for slot in PlayerRoster.get_occupied_slots():
				await confirm(slot.device_id)
			continue
		var device := PlayerRoster.get_occupied_slots()[0].device_id
		if window._slot != null:
			device = window._slot.device_id
		if window is DialogueBox:
			_last_talk.append(window.get_node("%TextLabel").text)
			await _choose(window, device, answers)
		if window is ShopWindow:
			await _trade(window, device)
			await _go_back(device)
			continue
		if window is LootWindow:
			# Cada coisa para uma pessoa diferente.
			await wait_frames(26)
			for _step in 1 + window._cursor % _story.heroes.size():
				await _press_right(device)
		await confirm(device)
		# Uma página nova da narração ignora os botões por um instante.
		await wait_frames(26 if window is NarrationWindow else 1)
	check(_get_window() == null, "todas as janelas fecham")
	await wait_physics(2)


## Espera a luta acabar e escolhe no resumo a primeira opção: seguir ou, na derrota, tentar de novo.
func _fight() -> void:
	var summary: BattleSummary = _world.get_node("EncounterKeeper").get_summary()
	for _frame in 20000:
		if not _is_fighting():
			break
		if summary.visible:
			await wait_frames(40)
			await confirm(PlayerRoster.get_occupied_slots()[0].device_id)
		await wait_frames(1)
	check(not _is_fighting(), "a luta acaba")


## Todos apertam, cada um na sua vez: alguém assume, rola e fecha, ou o grupo inteiro rola.
func _roll(window: CheckWindow) -> void:
	await wait_frames(26)
	for slot in PlayerRoster.get_occupied_slots():
		if _get_window() != window:
			return
		await confirm(slot.device_id)


## Seleciona a próxima resposta pedida, se ela estiver na tela.
func _choose(box: DialogueBox, device: int, answers: Array[String]) -> void:
	if answers.is_empty():
		return
	var titles := box.get_node("%Options").get_children().map(
		func(row: MenuRow) -> String: return row.get_node("%TitleLabel").text
	)
	var index := titles.find_custom(
		func(title: String) -> bool: return title.begins_with(answers[0])
	)
	if index < 0:
		return
	answers.pop_front()
	for _row in index:
		await _press_down(device)


## Vende e compra o combinado, só com os botões.
func _trade(window: ShopWindow, device: int) -> void:
	for tab: ShopWindow.Tab in [ShopWindow.Tab.SELL, ShopWindow.Tab.BUY]:
		var wanted := _sales if tab == ShopWindow.Tab.SELL else _orders
		if window._tab != tab:
			await press(device, JOY_BUTTON_RIGHT_SHOULDER)
		while not wanted.is_empty():
			var item_id: String = wanted.pop_front()
			await _find_entry(window, device, item_id)
			await confirm(device)
			await confirm(device)


## Desce até o item na lista ou na grade aberta.
func _find_entry(window: ShelfWindow, device: int, item_id: String) -> void:
	var target := window._entries.find_custom(
		func(entry: Dictionary) -> bool: return entry.item == item_id
	)
	check(target >= 0, "%s na lista" % item_id)
	var columns: int = window._get_grid().x
	@warning_ignore("integer_division")
	for _row in target / columns - window._cursor / columns:
		await _press_down(device)
	if columns > 1:
		for _column in target - window._cursor:
			await _press_right(device)
	check(window._cursor == target, "cursor em %s" % item_id)


## Abre a mochila do jogador e confirma a primeira ação do item.
func _use_item(device: int, item_id: String) -> void:
	await press(device, JOY_BUTTON_X)
	var window: InventoryWindow = _world.get_node("AdventureUi/InventoryWindow")
	check(window.visible, "a mochila abre")
	await _find_entry(window, device, item_id)
	await confirm(device)
	await confirm(device)
	await _go_back(device)
	check(not window.visible, "e fecha")


## Abre o grimório do jogador e conjura, no objeto com esse nome ou no primeiro alvo.
func _cast(player: int, spell_id: String, object_name := "") -> void:
	var device := PlayerRoster.get_slots()[player].device_id
	await press(device, JOY_BUTTON_LEFT_SHOULDER)
	var window: GrimoireWindow = _world.get_node("AdventureUi/GrimoireWindow")
	check(window.visible, "o grimório abre")
	var target := window._entries.find_custom(
		func(entry: Dictionary) -> bool: return entry.spell.id == spell_id
	)
	check(target >= 0, "%s está no grimório" % spell_id)
	await press(device, JOY_BUTTON_DPAD_DOWN, target)
	await confirm(device)
	if not object_name.is_empty():
		check(window._actions.size() == 2, "há onde conjurar %s" % spell_id)
		if window._actions.size() < 2:
			return
		var choice := window._actions[1].options.find(object_name)
		check(choice >= 0, "%s ao alcance: %s" % [object_name, window._actions[1].options])
		await press(device, JOY_BUTTON_DPAD_DOWN)
		await press(device, JOY_BUTTON_DPAD_RIGHT, choice)
		await press(device, JOY_BUTTON_DPAD_UP)
	await confirm(device)
	if window.visible:
		await _go_back(device)
	# O gesto e o que voa até o objeto.
	for _tick in 200:
		await wait_physics(1)
		if not _world._is_casting:
			break
	await _read()


func _go_back(device: int) -> void:
	if device == InputDevice.KEYBOARD:
		await press_key(KEY_ESCAPE)
	else:
		await press(device, JOY_BUTTON_B)


func _press_right(device: int) -> void:
	if device == InputDevice.KEYBOARD:
		await press_key(KEY_RIGHT)
	else:
		await press(device, JOY_BUTTON_DPAD_RIGHT)


func _press_down(device: int) -> void:
	if device == InputDevice.KEYBOARD:
		await press_key(KEY_DOWN)
	else:
		await press(device, JOY_BUTTON_DPAD_DOWN)


func _press_start(device: int) -> void:
	if device == InputDevice.KEYBOARD:
		await press_key(KEY_ENTER)
	else:
		await press(device, JOY_BUTTON_START)
	await wait_frames(3)


func _is_fighting() -> bool:
	return _world.get_node("EncounterKeeper").is_fighting


func _is_travelling() -> bool:
	return _world.get_node("AdventureUi").is_on_hold


func _get_window() -> AdventureWindow:
	return _world.get_node("AdventureUi")._window


func _get_spot(spot: String) -> Vector2:
	return _world.get_node("Map").get_spot_position(spot)


## NPC ou objeto que está no mapa agora.
func _find_entity(id: String) -> MapEntity:
	var definitions: Array = _story.campaign.maps[_story.current_map].entities
	for index: int in _world._entities:
		if definitions[index].get("id", definitions[index].get("npc")) == id:
			return _world._entities[index]
	return null


func _can_walk_to(spot: String) -> bool:
	var steps := _measure_steps(_get_spot(spot), 24.0)
	return steps.has(_get_cell(get_characters(_world)[0].global_position))


## O grupo anda junto até perto da posição, cada um com seu controle. Uma janela ou uma viagem
## interrompe a caminhada.
func _walk_to(target: Vector2, reach: float) -> void:
	var steps := _measure_steps(target, reach)
	var characters := get_characters(_world)
	for character in characters:
		if not steps.has(_get_cell(character.global_position)):
			check(false, "%s: sem caminho até %s" % [_story.current_map, target])
			return
	for _tick in 3000:
		var is_moving := false
		for character in characters:
			var direction := _get_direction(character.global_position, target, reach, steps)
			_steer(character.slot.device_id, direction)
			is_moving = is_moving or direction != Vector2.ZERO
		if _is_travelling() and not _is_fighting():
			break
		if _get_window() != null or _is_fighting():
			for character in characters:
				_steer(character.slot.device_id, Vector2.ZERO)
			await _read()
		elif not is_moving:
			break
		await wait_physics(1)
	for character in characters:
		_steer(character.slot.device_id, Vector2.ZERO)
	await wait_physics(3)


func _get_direction(
	position: Vector2, target: Vector2, reach: float, steps: Dictionary[Vector2i, int]
) -> Vector2:
	if position.distance_to(target) <= reach:
		return Vector2.ZERO
	var cell := _get_cell(position)
	if steps.get(cell, 0) == 0:
		return position.direction_to(target)
	for side in _SIDES:
		if steps.get(cell + side, steps[cell]) < steps[cell]:
			# Antes de virar, alinha com a casa, para não raspar nas quinas.
			var offset := Vector2(cell * _STEP) - position
			var drift := offset - offset.project(Vector2(side))
			return (Vector2(side) * 4.0 + drift).normalized()
	return Vector2.ZERO


## No teclado só há oito direções.
func _steer(device: int, direction: Vector2) -> void:
	if device != InputDevice.KEYBOARD:
		tilt(device, direction)
		return
	set_key(KEY_LEFT, direction.x < -0.35)
	set_key(KEY_RIGHT, direction.x > 0.35)
	set_key(KEY_UP, direction.y < -0.35)
	set_key(KEY_DOWN, direction.y > 0.35)


func _get_cell(position: Vector2) -> Vector2i:
	return Vector2i((position / _STEP).round())


## Distância, em passos, de cada casa livre até o alvo. Onde não há caminho, não há casa.
func _measure_steps(target: Vector2, reach: float) -> Dictionary[Vector2i, int]:
	var steps: Dictionary[Vector2i, int] = {}
	var pending: Array[Vector2i] = []
	var bounds: Rect2 = _world.get_node("Map").get_bounds()
	var center := _get_cell(target)
	var span := ceili(reach / _STEP) + 1
	for x in range(-span, span + 1):
		for y in range(-span, span + 1):
			var cell := center + Vector2i(x, y)
			if Vector2(cell * _STEP).distance_to(target) <= maxf(reach, _STEP) and _is_free(cell):
				steps[cell] = 0
				pending.append(cell)
	while not pending.is_empty():
		var cell: Vector2i = pending.pop_front()
		for side in _SIDES:
			var next := cell + side
			if steps.has(next) or not bounds.has_point(next * _STEP) or not _is_free(next):
				continue
			steps[next] = steps[cell] + 1
			pending.append(next)
	return steps


func _is_free(cell: Vector2i) -> bool:
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = CircleShape2D.new()
	query.shape.radius = _BODY_RADIUS
	query.transform.origin = Vector2(cell * _STEP)
	query.collision_mask = 1
	return _world.get_world_2d().direct_space_state.intersect_shape(query, 1).is_empty()
