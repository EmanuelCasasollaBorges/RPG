extends TestSuite
## Regras do descanso: escolhas de cada um, limites, comida, hospedagem, noites e mestre.

const _HOUR := Clock.HOUR

var _story: Story
var _events: Array[GameEvent] = []


func _ready() -> void:
	GameEvents.published.connect(func(event: GameEvent) -> void: _events.append(event))


func _exit_tree() -> void:
	CampaignFixture.clear()


func test_short_rest_lets_each_one_choose() -> void:
	_begin(["warrior", "mage"], {}, [3])
	_camp()
	for player in 2:
		hurt(_story.get_hero(player).vitality, 1)
	_story.get_hero(0).talent_uses.spend("second_wind")
	var mage := _story.get_hero(1)
	mage.magic.spend_slot(1)
	var session := _story.resting.open(Hero.SHORT_REST, [0, 1])
	check(session.roll(0).is_empty(), "ninguém rola antes de todos aceitarem")
	session.toggle(0)
	check(session.step == RestSession.Step.CONFIRM and session.has_accepted(0), "espera o outro")
	session.toggle(0)
	check(not session.has_accepted(0), "dá para voltar atrás")
	session.toggle(0)
	check(session.toggle(1).is_empty() and session.step == RestSession.Step.RECOVER, "começa")

	var warrior := _story.get_hero(0)
	var gain := 3 + warrior.sheet.get_modifier(Attributes.CONSTITUTION)
	check(session.roll(0) == {"natural": 3, "amount": gain} and warrior.vitality.hit_points == 1 + gain, "um dado de vida")
	check(warrior.get_hit_dice_left() == 0, "que foi gasto")
	check(session.find_roll_problem(0) == "Os dados de vida acabaram.", session.find_roll_problem(0))
	check(session.roll(0).is_empty() and session.get_healed(0) == gain, "e não há outro")
	check(warrior.talent_uses.find_problem("second_wind").is_empty(), "o fôlego volta")

	check(session.get_picks(1) == [1], "a sugestão já vem marcada")
	check(not session.change_pick(1, 1, 1).is_empty(), "não cabe outro")
	session.change_pick(1, 1, -1)
	check(session.get_picks(1).is_empty() and session.get_budget_left(1) == 1, "dá para tirar")
	session.change_pick(1, 1, 1)
	check(not _story.resting.close(), "não fecha no meio")
	session.finish(1)
	check(mage.magic.get_spent_slots(1) == 0 and mage.vitality.hit_points == 1, "só o espaço")
	check(mage.get_hit_dice_left() == 1, "o dado guardado continua lá")
	check(_count(GameEvent.HEROES_RESTED) == 0, "o guerreiro ainda não terminou")
	session.finish(0)
	check(session.step == RestSession.Step.DONE and _count(GameEvent.HEROES_RESTED) == 1, "acabou")
	check(session.results.map(func(result: Dictionary) -> int: return result.amount) == [gain, 0], "contas")
	check(_story.clock.now == 9 * _HOUR, "passou uma hora")
	check(_story.resting.close() and _story.resting.session == null, "e fecha")


## A Recuperação Arcana é uma por dia, mesmo com outro descanso curto.
func test_arcane_recovery_waits_for_the_night() -> void:
	_begin(["mage"])
	_camp()
	var mage := _story.get_hero(0)
	mage.magic.spend_slot(1)
	_rest(Hero.SHORT_REST)
	check(mage.magic.get_spent_slots(1) == 0, "a primeira")
	mage.magic.spend_slot(1)
	check(_story.resting.find_problem(Hero.SHORT_REST).begins_with("Ninguém"), "sem outra hoje")
	hurt(mage.vitality, 1)
	var session := _accept(Hero.SHORT_REST)
	check(session.get_budget_left(0) == 0, "nada a escolher")
	session.finish(0)
	_story.resting.close()
	check(mage.magic.get_spent_slots(1) == 1, "o espaço continua gasto")
	_rest(Hero.LONG_REST)
	check(mage.magic.get_spent_slots(1) == 0, "a noite devolve")
	mage.magic.spend_slot(1)
	check(mage.get_recovery_budget() == 1, "e a recuperação também")


func test_absent_hero_follows_the_suggestions() -> void:
	_begin(["warrior", "cleric"], {}, [5])
	_camp()
	for player in 2:
		hurt(_story.get_hero(player).vitality, 1)
	var session := _story.resting.open(Hero.SHORT_REST, [0])
	session.toggle(1)
	check(not session.has_accepted(1), "quem não veio não responde")
	session.toggle(0)
	check(session.is_finished(1) and session.get_healed(1) > 0, "mas se cuida")
	check(not session.is_finished(0) and session.get_healed(0) == 0, "o outro ainda escolhe")
	session.finish(0)
	check(session.step == RestSession.Step.DONE, "ninguém espera por ele")


func test_short_rests_are_limited() -> void:
	_begin(["warrior"])
	_camp()
	for count in 2:
		check(_story.resting.get_short_rests_left() == 2 - count, "restam %d" % (2 - count))
		_spend(0)
		_rest(Hero.SHORT_REST)
	_spend(0)
	check(not _story.resting.find_problem(Hero.SHORT_REST).is_empty(), "não há um terceiro")
	check(_story.resting.open(Hero.SHORT_REST, [0]) == null, "nem pela janela")
	_rest(Hero.LONG_REST)
	_spend(0)
	check(_story.resting.get_short_rests_left() == 2, "a noite devolve os dois")
	check(_story.resting.find_problem(Hero.SHORT_REST).is_empty(), "e dá para parar de novo")


func test_long_rest_recovers_and_feeds() -> void:
	_begin(["cleric", "warrior"])
	_camp()
	for player in 2:
		var hero := _story.get_hero(player)
		hurt(hero.vitality, 2)
		hero.spent_hit_dice = 1
		hero.vitality.conditions.exhaustion = 1
	_story.get_hero(0).magic.spend_slot(1)
	_spend(1)
	_story.clock.now = 19 * _HOUR
	var food := _story.goods.count_food()
	check(_story.resting.get_duration(Hero.LONG_REST) == 11 * _HOUR, "dorme até amanhecer")
	var session := _accept(Hero.LONG_REST)
	check(session.step == RestSession.Step.DONE and session.night.is_empty(), "noite tranquila")
	for player in 2:
		var hero := _story.get_hero(player)
		check(hero.vitality.hit_points == hero.vitality.max_hit_points, "vida inteira")
		check(hero.spent_hit_dice == 0 and hero.vitality.conditions.exhaustion == 0, "e o resto")
	check(_story.get_hero(0).magic.get_spent_slots(1) == 0, "espaços")
	check(_story.get_hero(0).magic.can_change, "e as magias podem mudar")
	check(_story.get_hero(1).talent_uses.find_problem("second_wind").is_empty(), "talentos")
	check(_story.goods.count_food() == food - 2, "uma refeição por pessoa")
	check(_story.clock.get_day() == 2 and _story.clock.get_time_of_day() == 6 * _HOUR, "amanheceu")
	check(_last(GameEvent.HEROES_RESTED).data.source == "clearing", "com o lugar")
	check(_story.is_met([{"rested": "clearing", "is": true}]), "que a história conhece")


func test_one_long_rest_per_day() -> void:
	_begin(["warrior"])
	_camp()
	_rest(Hero.LONG_REST)
	check(_story.clock.now == Clock.DAY + 6 * _HOUR, "até o amanhecer")
	_spend(0)
	var food := _story.goods.count_food()
	check(not _story.resting.find_problem(Hero.LONG_REST).is_empty(), "não duas vezes")
	check(_story.resting.open(Hero.LONG_REST, [0]) == null and _story.goods.count_food() == food, "nada")
	check(_story.resting.get_next_long() == Clock.DAY + 18 * _HOUR, "só depois de 12 horas")
	_story.clock.now = _story.resting.get_next_long()
	check(_story.resting.find_problem(Hero.LONG_REST).is_empty(), "que chega")
	_rest(Hero.LONG_REST)
	check(_story.clock.now == 2 * Clock.DAY + 6 * _HOUR, "um dia entre o fim de um e o do outro")


## Quem dorme de madrugada acorda mais tarde, e sempre de manhã.
func test_long_rest_ends_in_the_morning() -> void:
	_begin(["warrior"])
	for start in range(0, Clock.DAY, 30):
		_story.clock.now = start
		var duration := _story.resting.get_duration(Hero.LONG_REST)
		check(duration >= 8 * _HOUR and duration <= 32 * _HOUR, "%d: %d minutos" % [start, duration])
		check(Clock.get_period_at(start + duration) == Clock.MORNING, "%d: acorda de manhã" % start)


func test_long_rest_needs_food_and_life() -> void:
	_begin(["warrior", "rogue"])
	_camp()
	while _story.goods.count_food() > 1:
		_story.goods.eat(0)
	check(_story.resting.find_problem(Hero.LONG_REST).begins_with("Falta comida"), "para todos")
	_story.goods.get_bag(PartyGoods.GROUP).add("bread", 1)
	check(_story.resting.find_problem(Hero.LONG_REST).is_empty(), "da bolsa do grupo também serve")
	_story.get_hero(1).vitality.take([Damage.new(100, Damage.FIRE)])
	check("1 ponto de vida" in _story.resting.find_problem(Hero.LONG_REST), "nem quem caiu dorme")


func test_giving_up_costs_nothing() -> void:
	_begin(["warrior", "mage"])
	_camp()
	var before := _story.save()
	var session := _story.resting.open(Hero.LONG_REST, [0, 1])
	session.toggle(0)
	check(_story.resting.close(), "alguém desistiu")
	check(_story.save() == before and _count(GameEvent.REST_STARTED) == 0, "nada mudou")


func test_waiting_only_passes_time() -> void:
	_begin(["warrior"])
	_camp()
	hurt(_story.get_hero(0).vitality, 1)
	check(_story.resting.wait().is_empty() and _story.clock.now == 12 * _HOUR, "até a tarde")
	check(_story.get_hero(0).vitality.hit_points == 1, "sem recuperar nada")
	check(_last(GameEvent.PERIOD_CHANGED).data.period == "afternoon", "e a tarde chega")
	_story.resting.leave()
	check(not _story.resting.wait().is_empty(), "na estrada, não")


func test_place_may_refuse() -> void:
	_begin(["warrior"], {"if": [{"flag": "has_key"}], "closed_text": "Há lobos.", "rests": ["short"]})
	check(_story.resting.enter_camp("clearing") == "Há lobos.", "com o motivo da campanha")
	check(_story.resting.get_place().is_empty() and _count(GameEvent.CAMP_STARTED) == 0, "e não entra")
	_story.apply([{"set_flag": "has_key"}])
	_camp()
	check(_story.setting == "camp" and _count(GameEvent.CAMP_STARTED) == 1, "agora sim")
	check(not _story.resting.find_problem(Hero.LONG_REST).is_empty(), "mas aqui não se dorme")
	_story.resting.leave()
	check(_story.setting == "road" and _count(GameEvent.CAMP_ENDED) == 1, "volta ao mapa")


func test_campfire_opens_the_camp() -> void:
	_begin(["warrior"], {"if": [{"flag": "has_key"}], "closed_text": "Há lobos."})
	_story.use_object("fire", 0, _story.heroes[0])
	check(_count(GameEvent.CAMP_REQUESTED) == 0, "acender ainda não é acampar")
	_story.use_object("fire", 0, _story.heroes[0])
	check(_last(GameEvent.READING_REQUESTED).data.pages == ["Há lobos."], "o motivo")
	_story.apply([{"set_flag": "has_key"}])
	_events.clear()
	_story.use_object("fire", 0, _story.heroes[0])
	check(_last(GameEvent.CAMP_REQUESTED).data == {"camp": "clearing", "player": 0}, "pede o acampamento")
	check(_count(GameEvent.READING_REQUESTED) == 0, "sem texto no meio")
	_story.apply([{"start_encounter": "wolves"}])
	check(_story.get_current_encounter() == "wolves", "lobos chegam")
	check(not _story.resting.enter_camp("clearing").is_empty(), "e ninguém acampa no meio deles")


func test_inn_charges_once() -> void:
	_begin(["warrior", "mage"])
	_story.goods.purse.add(500)
	check(_story.resting.enter_inn("tavern").is_empty() and _story.resting.is_at_inn(), "entra")
	check(_story.resting.get_price() == 150 and _story.resting.get_cost() == 300, "por pessoa")
	var food := _story.goods.count_food()
	var session := _story.resting.open(Hero.LONG_REST, [0, 1])
	session.toggle(0)
	check(_story.goods.purse.copper == 500, "ninguém paga antes de todos aceitarem")
	session.toggle(1)
	session.toggle(1)
	session.toggle(0)
	check(_story.goods.purse.copper == 200 and _count(GameEvent.HEROES_RESTED) == 1, "uma cobrança")
	check(_story.goods.count_food() == food, "com jantar")
	_story.resting.close()
	_story.goods.purse.add(500)
	check(_story.resting.open(Hero.LONG_REST, [0, 1]) == null, "não dá para dormir de novo")
	check(_story.goods.purse.copper == 700, "nem para pagar de novo")


func test_inn_price_may_change() -> void:
	_begin(["warrior"])
	_story.goods.purse.add(100)
	_story.resting.enter_inn("tavern")
	check(_story.resting.find_problem(Hero.LONG_REST) == "Falta ouro: a noite custa 1,50 PO.", "caro")
	check(_story.resting.find_problem(Hero.SHORT_REST).begins_with("Ninguém"), "parar é de graça")
	_story.apply([{"set_flag": "bargain"}])
	check(_story.resting.get_price() == 75, "metade, pela conversa")
	check(_story.resting.list_price_rules()[0].text == "Boa conversa", "com o motivo")
	check(_story.resting.find_problem(Hero.LONG_REST).is_empty(), "agora dá")
	_story.apply([{"set_flag": "has_key"}])
	check(_story.resting.is_free() and _story.resting.get_cost() == 0, "por conta da casa")
	_rest(Hero.LONG_REST)
	check(_story.goods.purse.copper == 100, "ninguém pagou")


func test_quiet_night_events_happen_once() -> void:
	_begin(["warrior"], {"nights": [
		{"id": "owl", "text": "Uma coruja.", "effects": [{"journal": "A coruja."}]},
	]})
	_camp()
	_story.clock.now = 21 * _HOUR + Clock.DAY
	var session := _accept(Hero.LONG_REST)
	check(session.step == RestSession.Step.NIGHT and session.night.text == "Uma coruja.", "a coruja")
	check(_story.get_journal() == ["A coruja."] and not session.is_interrupted(), "sem acordar ninguém")
	check(session.results.size() == 1, "o descanso valeu")
	session.wake_up()
	check(session.step == RestSession.Step.DONE, "amanhece")
	_story.resting.close()
	_story.clock.now = 21 * _HOUR + 2 * Clock.DAY
	check(_accept(Hero.LONG_REST).step == RestSession.Step.DONE, "outra noite, sem coruja")


func test_interrupted_night_gives_and_costs_nothing() -> void:
	_begin(["warrior"], {"nights": [
		{"id": "wolves", "text": "Lobos!", "interrupts": true, "effects": [{"start_encounter": "wolves"}]},
	]})
	_camp()
	hurt(_story.get_hero(0).vitality, 1)
	var food := _story.goods.count_food()
	_story.clock.now = 20 * _HOUR
	var session := _accept(Hero.LONG_REST)
	check(session.is_interrupted() and session.results.is_empty(), "acordados")
	check(_story.get_hero(0).vitality.hit_points == 1, "sem descanso")
	check(_story.goods.count_food() == food, "sem gastar comida")
	check(_story.clock.now == 26 * _HOUR and _count(GameEvent.HEROES_RESTED) == 0, "no meio da noite")
	check(_story.get_current_encounter() == "wolves", "há uma luta")
	_story.resting.leave()
	_story.close_encounter("won")
	_camp()
	check(_story.resting.find_problem(Hero.LONG_REST).is_empty(), "depois, dá para dormir")
	check(_accept(Hero.LONG_REST).step == RestSession.Step.DONE, "e a noite acaba em paz")


func test_talks_by_the_fire() -> void:
	_begin(["warrior", "mage"], {"talks": [
		{"id": "stars", "name": "As estrelas", "pages": ["{hero} aponta o céu."],
			"if": [{"class": "mage"}], "effects": [{"journal": "As estrelas."}]},
		{"id": "key", "name": "A chave", "pages": ["A chave."], "if": [{"flag": "has_key"}]},
	]})
	_story.heroes[1].character_name = "Lia"
	_camp()
	var names := _story.resting.list_talks()
	check(names == [{"id": "stars", "name": "As estrelas", "is_new": true}], "conversas: %s" % [names])
	_story.resting.hear("stars", 0)
	_story.resting.hear("stars", 0)
	_story.resting.hear("key", 0)
	check(_last(GameEvent.READING_REQUESTED).data.pages == ["Lia aponta o céu."], "quem puxa o assunto")
	check(_count(GameEvent.READING_REQUESTED) == 2, "dá para ouvir de novo")
	check(_story.get_journal() == ["As estrelas."], "com efeitos só na primeira")
	check(not _story.resting.list_talks()[0].is_new, "e a janela sabe")


func test_master_may_choose_the_night() -> void:
	_begin(["warrior"], {"nights": [
		{"id": "owl", "text": "Uma coruja."}, {"id": "dream", "text": "Um sonho.", "asked": true},
	]})
	_camp()
	var desk := MasterDesk.new(_story)
	_story.clock.now = 21 * _HOUR
	check(not desk.request_night("dream"), "antes da noite, não")
	var answers: Array[bool] = []
	var dream := func(event: GameEvent) -> void:
		if event.type == GameEvent.REST_STARTED:
			answers.assign([
				desk.request_night("ghost"), desk.request_night("dream"), desk.request_night("owl")
			])
	GameEvents.published.connect(dream)
	var session := _accept(Hero.LONG_REST)
	GameEvents.published.disconnect(dream)
	check(answers == [false, true, false], "um só, e entre os da campanha: %s" % [answers])
	check(session.night.id == "dream", "o sonho")
	check(not desk.request_night("owl"), "e depois, não")


func test_master_may_allow_one_more_rest() -> void:
	_begin(["warrior"])
	_camp()
	var desk := MasterDesk.new(_story)
	_rest(Hero.LONG_REST)
	check(not desk.find_rest_problem(Hero.LONG_REST).is_empty(), "já dormiu")
	check(not desk.allow_rest("nap") and desk.allow_rest(Hero.LONG_REST), "libera um")
	check(not desk.allow_rest(Hero.SHORT_REST), "um por dia")
	check(desk.find_rest_problem(Hero.LONG_REST).is_empty(), "agora pode")
	_rest(Hero.LONG_REST)
	check(not desk.find_rest_problem(Hero.LONG_REST).is_empty(), "e a licença acaba")


## O mestre do jogo segue a campanha: as noites na ordem e, depois, as que só ele pode pedir.
func test_scripted_master_runs_the_nights() -> void:
	_begin(["warrior"], {"nights": [
		{"id": "dream", "text": "Um sonho.", "asked": true}, {"id": "owl", "text": "Uma coruja."},
	]})
	_camp()
	var master := ScriptedGameMaster.new()
	master.setup(MasterDesk.new(_story))
	var watch := func(event: GameEvent) -> void: master.observe(event)
	GameEvents.published.connect(watch)
	var nights: Array[String] = []
	for day in 3:
		_story.clock.now = day * Clock.DAY + 21 * _HOUR
		var session := _accept(Hero.LONG_REST)
		nights.append(session.night.get("id", ""))
		if session.step == RestSession.Step.NIGHT:
			session.wake_up()
		_story.resting.close()
	check(nights == ["owl", "dream", ""], "noites: %s" % [nights])
	_story.resting.leave()
	_events.clear()
	_camp()
	check(_count(GameEvent.SAVE_REQUESTED) == 1, "junto ao fogo, pede para salvar")
	_story.resting.wait()
	check(_count(GameEvent.SAVE_REQUESTED) == 2, "e quando o dia muda")
	GameEvents.published.disconnect(watch)
	master.free()


func test_campaign_may_allow_one_more_rest() -> void:
	_begin(["warrior"])
	_camp()
	for _time in 2:
		hurt(_story.get_hero(0).vitality, 1)
		_rest(Hero.SHORT_REST)
	_spend(0)
	check(not _story.resting.find_problem(Hero.SHORT_REST).is_empty(), "acabaram")
	_story.apply([{"allow_rest": "short"}])
	check(_story.resting.find_problem(Hero.SHORT_REST).is_empty(), "a história libera mais um")
	check(MasterDesk.new(_story).act([{"allow_rest": "nap"}]).size() == 1, "só descansos de verdade")


func test_master_reminds_a_tired_party() -> void:
	_begin(["warrior"])
	var master := ScriptedGameMaster.new()
	master.setup(MasterDesk.new(_story))
	var done := GameEvent.new(GameEvent.ENCOUNTER_RESOLVED, {"encounter": "wolves", "outcome": "won"})
	master.observe(done)
	check(_count(GameEvent.REST_ADVISED) == 0, "ninguém está cansado")
	hurt(_story.get_hero(0).vitality, 1)
	master.observe(done)
	master.observe(done)
	check(_count(GameEvent.REST_ADVISED) == 1, "uma vez por dia")
	check(_last(GameEvent.REST_ADVISED).data == {"name": "Clareira", "kind": "long"}, "onde e como")
	var other := ScriptedGameMaster.new()
	other.setup(MasterDesk.new(_story))
	other.load_state(JSON.parse_string(JSON.stringify(master.save_state())))
	other.observe(done)
	check(_count(GameEvent.REST_ADVISED) == 1, "e lembra disso depois de carregar")
	master.free()
	other.free()


func test_limits_survive_a_save() -> void:
	_begin(["warrior"], {"nights": [{"id": "owl", "text": "Uma coruja."}]})
	_camp()
	_story.clock.now = 21 * _HOUR
	_rest(Hero.LONG_REST)
	_spend(0)
	_rest(Hero.SHORT_REST)
	var saved := _story.save()
	var problems := []
	for kind in Hero.RESTS:
		problems.append(_story.resting.find_limit(kind))
	_story.clock.now += 3 * Clock.DAY
	_story.resting.leave()
	_story.restore(JSON.parse_string(JSON.stringify(saved)))
	check(_story.resting.get_place().is_empty(), "acorda fora do acampamento")
	check(problems == Hero.RESTS.map(_story.resting.find_limit), "com os mesmos limites")
	check(_story.resting.get_short_rests_left() == 1, "e as paradas contadas")
	_camp()
	_story.clock.now += Clock.DAY
	check(_accept(Hero.LONG_REST).night.is_empty(), "a coruja não volta")


## Um descanso escrito na história também gasta o tempo e a vez do dia.
func test_story_rest_counts() -> void:
	_begin(["warrior"])
	hurt(_story.get_hero(0).vitality, 1)
	_story.apply([{"rest": "long", "id": "gift", "meal": true}])
	check(_story.clock.now == Clock.DAY + 6 * _HOUR, "o tempo passou")
	_spend(0)
	check(not _story.resting.find_limit(Hero.LONG_REST).is_empty(), "e já dormiram")


func test_campaign_checks_the_places() -> void:
	var mistakes: Array[Array] = [
		["não é uma fogueira", func(files: Dictionary) -> void:
			files["camps/clearing.json"].object = "box"],
		["já tem um acampamento", func(files: Dictionary) -> void:
			files["camps/other.json"] = {"id": "other", "name": "Outro", "object": "fire"}],
		["também 'rest'", func(files: Dictionary) -> void:
			files["maps/village.json"].entities[-1].rest = "short"],
		["não existe 'den'", func(files: Dictionary) -> void:
			files["dialogues/ana.json"].nodes[1].effects = [{"open_inn": "den"}]],
		["já há um descanso", func(files: Dictionary) -> void:
			files["inns/tavern.json"].id = "clearing"],
		["o preço é do grupo", func(files: Dictionary) -> void:
			files["inns/tavern.json"].prices[0]["if"] = [{"class": "mage"}]],
		["identificador repetido 'owl'", func(files: Dictionary) -> void:
			files["camps/clearing.json"].nights = [
				{"id": "owl", "text": "Uma."}, {"id": "owl", "text": "Duas."}
			]],
		["'kind' deve ser", func(files: Dictionary) -> void:
			files["narrations/all.json"][0].when = {"event": "heroes_rested", "kind": "door"}],
		["não tem a noite 'owl'", func(files: Dictionary) -> void:
			files["narrations/all.json"][0].when = {
				"event": "night_disturbed", "source": "clearing", "night": "owl"
			}],
	]
	for mistake in mistakes:
		var files := _create_files({})
		mistake[1].call(files)
		CampaignFixture.save(files)
		var loader := CampaignLoader.new()
		var campaign := loader.load_from(CampaignFixture.DIRECTORY)
		check(
			campaign == null and mistake[0] in "\n".join(loader.problems),
			"%s: %s" % [mistake[0], loader.problems]
		)


## Gasta o fôlego do guerreiro, que qualquer descanso devolve.
func _spend(player: int) -> void:
	_story.get_hero(player).talent_uses.spend("second_wind")


func _camp() -> void:
	check(_story.resting.enter_camp("clearing").is_empty(), "o grupo acampa")


func _accept(kind: String) -> RestSession:
	var present: Array[int] = []
	present.assign(_story.heroes.keys())
	var session := _story.resting.open(kind, present)
	if session == null:
		check(false, "descanso recusado: %s" % _story.resting.find_problem(kind))
		return null
	for player in present:
		session.toggle(player)
	return session


## Um descanso inteiro, com as escolhas já marcadas.
func _rest(kind: String) -> void:
	var session := _accept(kind)
	for player in _story.heroes:
		session.finish(player)
	check(_story.resting.close(), "descanso encerrado")


func _count(type: String) -> int:
	return _events.filter(func(event: GameEvent) -> bool: return event.type == type).size()


func _last(type: String) -> GameEvent:
	return _events.filter(func(event: GameEvent) -> bool: return event.type == type).back()


func _create_files(camp: Dictionary) -> Dictionary:
	var files := CampaignFixture.create_files()
	files["maps/village.json"].entities.append({
		"kind": "campfire", "spot": "notice_board", "id": "fire", "name": "Fogueira",
	})
	files["maps/village.json"].entities[1].effects.append({"set_flag": "bargain"})
	files["camps/clearing.json"] = {
		"id": "clearing", "name": "Clareira", "object": "fire"
	}.merged(camp, true)
	files["inns/tavern.json"] = {
		"id": "tavern", "name": "Taverna", "price": 150, "free_if": [{"flag": "has_key"}],
		"prices": [{"text": "Boa conversa", "percent": -50, "if": [{"flag": "bargain"}]}],
	}
	return files


## Grupo com as classes dadas, às 8h do primeiro dia, com três rações por pessoa. `rolls` são os
## próximos dados.
func _begin(classes: Array, camp := {}, rolls: Array[int] = [4]) -> void:
	if is_instance_valid(_story):
		_story.free()
	var files := _create_files(camp)
	CampaignFixture.save(files)
	var loader := CampaignLoader.new()
	_story = Story.new()
	_story.campaign = loader.load_from(CampaignFixture.DIRECTORY)
	check(loader.problems.is_empty(), "campanha: %s" % [loader.problems])
	_story.dice = DiceRoller.new(LoadedDice.new(rolls))
	for player in classes.size():
		_story.heroes[player] = create_hero_sheet(classes[player])
		_story.heroes[player].character_name = "Herói %d" % player
	add_child(_story)
	GameEvents.publish(GameEvent.MAP_ENTERED, {"map": "village", "entry": "start"})
	_story.grow_alone()
	for player in classes.size():
		while _story.goods.get_bag(player).count("rations") > 0:
			_story.goods.get_bag(player).remove("rations")
		_story.goods.get_bag(player).add("rations", 3)
	_events.clear()
