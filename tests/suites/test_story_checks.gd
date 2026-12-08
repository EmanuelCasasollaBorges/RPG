extends TestSuite
## Testes na história: quem pode tentar, novas tentativas, consequências, trancas, conversas, o que
## o mestre pode pedir e a garantia de que uma falha não encerra a campanha.

const _CLUE := {
	"kind": "clue", "spot": "plaza_corner", "id": "mud", "name": "Lama", "pages": ["Marcas."],
	"check": "tracks",
}
const _CHEST := {
	"kind": "chest", "spot": "plaza_corner", "id": "box", "name": "Baú", "pages": ["Uma chave."],
	"effects": [{"set_flag": "has_key"}],
	"locked": {"text": "Trancado.", "check": "tracks"},
}
const _NPC := {"kind": "npc", "spot": "plaza_center", "npc": "ana"}

var _story: Story
var _master: GameMaster
var _desk: MasterDesk
var _dice := LoadedDice.new()
var _events: Array[GameEvent] = []
var _problems: Array[String] = []


func _ready() -> void:
	GameEvents.published.connect(func(event: GameEvent) -> void: _events.append(event))


func _exit_tree() -> void:
	CampaignFixture.clear()


func test_consequences_come_from_the_campaign() -> void:
	for is_success: bool in [true, false]:
		_begin(2)
		_story.use_object("mud", 0, _story.heroes[0])
		check(_get_types() == [
			GameEvent.READING_REQUESTED, GameEvent.OBJECT_STATE_CHANGED, GameEvent.OBJECT_USED,
			GameEvent.CHECK_REQUESTED,
		], "primeiro o texto, depois o teste: %s" % [_get_types()])
		var session := _open()
		session.lead(1)
		_dice.load_values([15 if is_success else 3])
		session.roll(1)
		check(_story.get_check_state("tracks") == CheckLog.UNTRIED, "nada muda antes de encerrar")
		check(not _story.has_flag("saw") and not _story.has_flag("lost"), "nem os efeitos")
		_story.close_check()
		check(_story.has_flag("saw") == is_success, "efeitos do sucesso")
		check(_story.has_flag("lost") == not is_success, "efeitos da falha")
		var resolved := _find(GameEvent.CHECK_RESOLVED)
		check(resolved.passed == is_success and resolved.player == 1, "o fato é publicado")
		check(resolved.results[0].total == (15 if is_success else 3), "com a conta")
		var count := _events.size()
		_story.close_check()
		check(_events.size() == count, "encerrar de novo não repete nada")


func test_check_cannot_be_closed_before_the_roll() -> void:
	_begin(1)
	_story.request_check("tracks", 0)
	var session := _open()
	_story.close_check()
	check(_count(GameEvent.CHECK_RESOLVED) == 0, "sem rolar, não há resultado")
	session.roll(0)
	_story.close_check()
	check(_count(GameEvent.CHECK_RESOLVED) == 1, "depois de rolar, sim")


func test_retry_rules() -> void:
	for retry: String in ["never", "each", "always"]:
		_begin(2, {"retry": retry})
		_fail(0)
		var expected: Array[int] = []
		expected.assign({"never": [], "each": [1], "always": [0, 1]}[retry])
		var candidates := _story._checks.list_candidates("tracks", 0)
		check(candidates == expected, "%s: podem tentar %s" % [retry, candidates])
		check(_story.can_attempt("tracks") == not expected.is_empty(), retry)
		if retry == "never":
			_story.use_object("mud", 1, _story.heroes[1])
			check(_count(GameEvent.CHECK_REQUESTED) == 1, "o objeto não pede outra vez")
			continue
		_resolve(1, 18)
		check(_story.get_check_state("tracks") == CheckLog.PASSED, "passou depois")
		check(not _story.can_attempt("tracks"), "e não há mais o que tentar")


func test_who_may_try() -> void:
	_begin(3, {"only": [{"class": "rogue"}]})
	check(not _story.can_attempt("tracks"), "ninguém é ladino")
	_story.heroes[2].character_class = CharacterCatalog.find_class("rogue")
	_story.request_check("tracks", 0)
	var session := _open()
	check(session.leader == 2, "com um só capaz, ele já assume")
	check(session.get_test(0) == null, "os outros não ajudam")

	_begin(3, {"who": "actor"})
	check(not _story.can_attempt("tracks"), "precisa de alguém agindo")
	_story.request_check("tracks", 1)
	check(_open().leader == 1, "rola quem agiu")

	_begin(3, {"who": "group"})
	_story.request_check("tracks", 1)
	session = _open()
	check(session.is_group and session.leader == CheckSession.NOBODY, "todos rolam")
	check(session.get_candidates() == [0, 1, 2], "os três")


func test_conditions_decide_advantage() -> void:
	_begin(2, {
		"advantage": [{"text": "Ladino", "if": [{"class": "rogue"}]}, {"text": "Luz"}],
		"disadvantage": [{"text": "Chuva", "if": [{"flag": "lost"}]}],
	})
	_story.heroes[1].character_class = CharacterCatalog.find_class("rogue")
	_story.request_check("tracks", 0)
	var session := _open()
	check(session.get_test(0).get_advantages() == ["Luz"], "para todos")
	check(session.get_test(1).get_advantages() == ["Ladino", "Luz"], "só para o ladino")
	check(session.get_test(0).get_stance() == D20Test.Stance.ADVANTAGE, "vantagem")
	session.lead(0)
	session.roll(0)
	_story.close_check()

	_begin(1, {"disadvantage": [{"text": "Chuva", "if": [{"flag": "lost"}]}]})
	_story.apply([{"set_flag": "lost"}])
	_story.request_check("tracks")
	check(_open().get_test(0).get_disadvantages() == ["Chuva"], "conforme a história")


func test_check_waits_for_its_conditions() -> void:
	_begin(1, {"if": [{"flag": "lost"}]})
	check(not _story.request_check("tracks"), "ainda não é a hora")
	_story.apply([{"set_flag": "lost"}])
	check(_story.request_check("tracks"), "agora, sim")
	check(not _story.request_check("tracks"), "um pedido de cada vez")
	_story.apply([{"clear_flag": "lost"}])
	check(_open() == null, "o que perdeu o sentido não abre")
	_story.apply([{"set_flag": "lost"}])
	check(_story.request_check("tracks") and _open() != null, "e pode ser pedido de novo")


func test_saving_throw_uses_the_class_and_the_race() -> void:
	_begin(2, {"kind": "save", "attribute": "constitution", "skill": null, "against": "poison"})
	_story.heroes[1].race = CharacterCatalog.find_race("dwarf")
	_story.request_check("tracks")
	var session := _open()
	var test := session.get_test(1)
	check(test.title == "Resistência de Constituição", test.title)
	check(test.get_advantages() == ["Anão"], "o anão resiste ao veneno")
	session.lead(0)
	check(not session.can_help(1), "ninguém ajuda outro a resistir")


func test_lock_opens_with_a_check() -> void:
	_begin(2, {"retry": "each"}, [_CHEST])
	_fail(0, "box")
	check(_story.is_object_locked("box"), "continua trancado")
	_story.use_object("box", 1, _story.heroes[1])
	var session := _open()
	check(session.leader == 1, "o outro pode tentar")
	_dice.load_values([20])
	session.roll(1)
	_events.clear()
	_story.close_check()
	check(_story.get_object_state("box") == "open", "abriu")
	check(_story.has_flag("has_key"), "e quem abriu já pegou o que havia")
	check(_find(GameEvent.OBJECT_USED).player == 1, "em nome dele")
	_story.use_object("box", 0, _story.heroes[0])
	check(_count(GameEvent.CHECK_REQUESTED) == 0, "não pede mais nada")


func test_lock_explains_when_nobody_can_try() -> void:
	_begin(1, {}, [_CHEST])
	_fail(0, "box")
	_events.clear()
	_story.use_object("box", 0, _story.heroes[0])
	check(_get_types() == [GameEvent.OBJECT_REFUSED, GameEvent.READING_REQUESTED], "recusado")
	check(_find(GameEvent.READING_REQUESTED).pages == ["Trancado."], "com a explicação")


func test_conversation_follows_the_result() -> void:
	for is_success: bool in [true, false]:
		_begin(2, {"who": "actor"})
		var runner := DialogueRunner.new(
			_story, _story.campaign.find_dialogue("ana"), "ana", 1, _story.heroes[1]
		)
		runner.start()
		check(runner.options == ["Sim.", "Não.", "Insistir."], "opções: %s" % [runner.options])
		runner.choose(2)
		check(runner.is_waiting and not runner.is_finished, "espera o teste")
		var session := _open()
		check(session.leader == 1, "rola quem conversa")
		_dice.load_values([15 if is_success else 2])
		session.roll(1)
		_story.close_check()
		runner.resume()
		check(not runner.is_waiting, "retomada")
		check(runner.text == ("Está bem." if is_success else "De jeito nenhum."), runner.text)
		runner.advance()
		check(runner.is_finished, "e termina")
		runner.start()
		check(runner.options == ["Sim.", "Não."], "a resposta some: não há nova tentativa")


func test_conditions_about_checks_and_proficiencies() -> void:
	_begin(2)
	var conditions: Dictionary[String, Array] = {
		CheckLog.UNTRIED: [{"check": "tracks", "is": "untried"}],
		CheckLog.PASSED: [{"check": "tracks", "is": "passed"}],
		CheckLog.FAILED: [{"check": "tracks", "is": "failed"}],
	}
	check(_story.is_met(conditions[CheckLog.UNTRIED]), "sem tentar")
	_fail(0)
	for state in conditions:
		check(_story.is_met(conditions[state]) == (state == CheckLog.FAILED), state)

	var sheet := create_sheet_as("rogue", "elf", {Attributes.WISDOM: 15})
	check(_story.is_met([{"proficient": "perception"}], sheet), "perícia da raça")
	check(_story.is_met([{"proficient": "thieves_tools"}], sheet), "ferramenta da classe")
	check(not _story.is_met([{"proficient": "arcana"}], sheet), "não conhece")
	check(not _story.is_met([{"proficient": "perception"}]), "sem ninguém agindo")

	check(_story.is_met([{"passive": "perception", "min": 14}], sheet), "10 + 2 + 2")
	check(not _story.is_met([{"passive": "perception", "min": 15}], sheet), "não chega a 15")
	check(not _story.is_met([{"passive": "perception", "min": 14}]), "ninguém do grupo alcança")
	_story.heroes[1] = sheet
	check(_story.is_met([{"passive": "perception", "min": 14}]), "basta um do grupo")


func test_master_requests_but_never_decides() -> void:
	_begin(2, {"when": {"event": "map_entered", "map": "village"}})
	GameEvents.publish(GameEvent.MAP_ENTERED, {"map": "village", "entry": "start"})
	check(_find(GameEvent.CHECK_REQUESTED).player == -1, "o mestre pede em nome de ninguém")
	check(not _desk.request_check("tracks"), "sem repetir")
	check(not _desk.request_check("nada"), "só testes da campanha")
	check(not _desk.act([{"set_flag": "saw"}]).is_empty(), "não dá a consequência do sucesso")
	check(not _desk.act([{"set_flag": "lost"}]).is_empty(), "nem a da falha")
	check(not _story.has_flag("saw") and not _story.has_flag("lost"), "nada mudou")
	var session := _open()
	session.lead(0)
	_dice.load_values([2])
	session.roll(0)
	_story.close_check()
	check(_desk.get_snapshot().checks == {"tracks": "failed"}, "ele vê o resultado")
	check(PlainData.is_plain(_desk.get_snapshot()), "em dados simples")
	var names := _desk.get_method_list().map(
		func(method: Dictionary) -> String: return method.name
	)
	for forbidden: String in ["roll", "open_check", "close_check", "record"]:
		check(forbidden not in names, "a mesa não tem '%s'" % forbidden)


func test_effect_requests_a_check() -> void:
	_begin(1, {}, [_CLUE, _NPC], func(files: Dictionary) -> void:
		files["dialogues/ana.json"].nodes[0].options[0].effects = [
			{"start_quest": "rescue"}, {"check": "tracks"}
		]
	)
	_story.apply([{"check": "tracks"}])
	check(_open().leader == 0, "qualquer efeito pode pedir")
	check(_desk.act([{"check": "tracks"}]).is_empty(), "o mestre também")


func test_history_keeps_every_check() -> void:
	_begin(2, {"retry": "always"})
	_fail(0)
	_resolve(1, 19)
	var history := _story.get_check_history()
	check(history.size() == 2, "os dois")
	check(not history[0].passed and history[0].player == 0, "o primeiro falhou")
	check(history[1].passed and history[1].results[0].character == "B", "o segundo passou")
	check(history[0].results[0].id != history[1].results[0].id, "cada rolagem tem a sua identidade")
	check(history[0].is_read_only(), "ninguém reescreve o passado")


func test_mistakes_are_reported() -> void:
	var cases: Array[Array] = [
		[{"skill": null}, "precisa de 'attribute' ou de 'skill'"],
		[{"skill": "cooking"}, "não existe a perícia 'cooking'"],
		[{"attribute": "luck"}, "não existe o atributo 'luck'"],
		[{"tool": "thieves_tools"}, "use 'skill' ou 'tool'"],
		[{"skill": null, "attribute": "dexterity", "tool": "lute"}, "não existe a ferramenta"],
		[{"against": "poison"}, "'against' só vale"],
		[{"kind": "save"}, "precisa de 'attribute'"],
		[{"kind": "save", "attribute": "wisdom"}, "não usa 'skill'"],
		[
			{"kind": "save", "attribute": "wisdom", "skill": null, "against": "boredom"},
			"'against' deve ser",
		],
		[{"kind": "attack"}, "deve ser ability, save"],
		[{"difficulty": 31}, "entre 1 e 30"],
		[{"difficulty": 0}, "entre 1 e 30"],
		[{"who": "me"}, "deve ser actor, anyone, group"],
		[{"who": "group", "retry": "each"}, "todos já tentam"],
		[{"who": "actor", "when": {"event": "map_entered"}}, "o mestre não age por ninguém"],
		[{"if": [{"class": "rogue"}]}, "para isso, use 'only'"],
		[{"if": [{"check": "nada", "is": "passed"}]}, "não existe 'nada' em checks"],
		[{"only": [{"proficient": "cooking"}]}, "não existe a perícia 'cooking'"],
		[{"text": "a".repeat(201)}, "o máximo é 200"],
		[{"advantage": [{"text": "a".repeat(31)}]}, "o máximo é 30"],
		[{"advantage": [{"text": "a"}, {"text": "b"}, {"text": "c"}, {"text": "d"}]}, "é 3"],
		[{"on_success": [{"set_object": "nada", "to": "open"}]}, "não existe o objeto 'nada'"],
		[{"on_failure": [{"check": "nada"}]}, "não existe 'nada' em checks"],
		[{"success_text": null}, "falta o campo 'success_text'"],
	]
	for case in cases:
		_expect_problem(case[0], [_CLUE, _NPC], case[1])
	_expect_problem({}, [_NPC], "nada pede este teste", true)
	check(_load({}, [_NPC]) != null, "uma resposta basta para pedir: %s" % [_problems])
	_expect_problem(
		{"who": "actor", "on_failure": [{"check": "tracks"}]}, [_CLUE, _NPC], "não age por ninguém"
	)
	_expect_problem({}, [_CLUE.merged({"check": "nada"}, true), _NPC], "não existe 'nada'")
	var door := {
		"kind": "door", "spot": "forest_gate", "id": "gate", "name": "Portão",
		"to": {"map": "village", "entry": "start"}, "check": "tracks",
	}
	_expect_problem({}, [door, _NPC], "uma passagem não pede 'check'")


func test_conversation_always_has_a_way_out() -> void:
	_load({}, [_CLUE, _NPC], func(files: Dictionary) -> void:
		var node: Dictionary = files["dialogues/ana.json"].nodes[0]
		node.options = [node.options[2]]
	)
	check(_has_problem("para ninguém ficar preso"), "só com teste, não: %s" % [_problems])
	_load({}, [_CLUE, _NPC], func(files: Dictionary) -> void:
		files["dialogues/ana.json"].nodes[0].options[2].next = "bye"
	)
	check(_has_problem("use 'check' ou 'next'"), "um destino só: %s" % [_problems])


## A missão principal depende de uma marca que só o teste cria.
func test_failure_must_not_end_the_story() -> void:
	var needs_flag := func(files: Dictionary) -> void:
		files["quests/rescue.json"].objectives[0].done_when = {
			"event": "flag_changed", "flag": "saw", "value": true
		}
	for case: Array in [
		[{}, false], [{"retry": "each"}, false], [{"retry": "always"}, true],
		[{"retry": "always", "difficulty": 20}, false],
		[{"retry": "always", "only": [{"class": "rogue"}]}, false], [{"decisive": true}, true],
		[{"on_failure": [{"set_flag": "saw"}]}, true],
	]:
		var campaign := _load(case[0], [_CLUE, _NPC], needs_flag)
		check((campaign != null) == case[1], "%s: %s" % [case[0], _problems])
		if not case[1]:
			check(_has_problem("impede concluir a missão principal 'rescue'"), "%s" % [_problems])


func test_another_way_makes_failure_safe() -> void:
	var lock := {"locked": {"text": "Trancado.", "check": "tracks"}}
	var goal := func(files: Dictionary) -> void:
		files["quests/rescue.json"].objectives[0].erase("done_when")
		files["quests/rescue.json"].objectives[0].goal = {"open": "box"}
	check(_load({}, [_CHEST.merged(lock, true), _NPC], goal) == null, "só o teste abre o baú")
	lock.locked["if"] = [{"flag": "lost", "is": false}]
	check(
		_load({}, [_CHEST.merged(lock, true), _NPC], goal) != null,
		"a falha cria outro caminho: %s" % [_problems]
	)


func test_failure_may_not_fail_the_main_quest() -> void:
	var fails := {"on_failure": [{"set_flag": "lost"}, {"fail_quest": "rescue"}]}
	check(_load(fails, [_CLUE, _NPC]) == null, "fracassar pelos dados, não")
	check(_load(fails.merged({"decisive": true}), [_CLUE, _NPC]) != null, "salvo se for um final")
	check(_load(fails, [_CLUE, _NPC], func(files: Dictionary) -> void:
		files["quests/rescue.json"].kind = "side"
	) != null, "uma missão secundária pode")


## Começa uma partida com `count` magos humanos, de nome A a D, e um só teste de Investigação.
func _begin(
	count: int, check_changes := {}, entities := [_CLUE, _NPC], change := Callable()
) -> void:
	if _story != null:
		GameEvents.published.disconnect(_master.observe)
		_story.free()
		_master.free()
	var campaign := _load(check_changes, entities, change)
	check(campaign != null, "campanha de teste: %s" % [_problems])
	_story = Story.new()
	_story.campaign = campaign
	_story.dice = DiceRoller.new(_dice)
	for player in count:
		var sheet := create_sheet_as("mage", "human", {Attributes.INTELLIGENCE: 9})
		sheet.character_name = "ABCD"[player]
		_story.heroes[player] = sheet
	add_child(_story)
	_desk = MasterDesk.new(_story)
	_master = ScriptedGameMaster.new()
	add_child(_master)
	_master.setup(_desk)
	GameEvents.published.connect(_master.observe)
	_events.clear()


## Um campo `null` em `check_changes` sai do teste.
func _load(check_changes: Dictionary, entities: Array, change := Callable()) -> Campaign:
	var files := CampaignFixture.create_files()
	var tracks := {
		"id": "tracks", "name": "Rastros", "text": "Há marcas na lama.", "skill": "investigation",
		"difficulty": 10, "success_text": "Você entende.", "failure_text": "Só lama.",
		"on_success": [{"set_flag": "saw"}], "on_failure": [{"set_flag": "lost"}],
	}.merged(check_changes, true)
	for field: String in check_changes:
		if check_changes[field] == null:
			tracks.erase(field)
	files["checks/all.json"] = [tracks]
	files["maps/village.json"].entities = entities
	files["encounters/wolves.json"] = null
	files["narrations/all.json"] = null
	var dialogue: Dictionary = files["dialogues/ana.json"]
	dialogue.nodes[0].options.append({
		"text": "Insistir.", "check": {"id": "tracks", "success": "yes", "failure": "no"}
	})
	dialogue.nodes.append_array([
		{"id": "yes", "text": "Está bem."}, {"id": "no", "text": "De jeito nenhum."}
	])
	if change.is_valid():
		change.call(files)
	CampaignFixture.save(files)
	var loader := CampaignLoader.new()
	var campaign := loader.load_from(CampaignFixture.DIRECTORY)
	_problems = loader.problems
	return campaign


func _expect_problem(
	changes: Dictionary, entities: Array, expected: String, is_silent := false
) -> void:
	_load(changes, entities, func(files: Dictionary) -> void:
		if is_silent:
			files["dialogues/ana.json"] = CampaignFixture.create_files()["dialogues/ana.json"]
	)
	check(_has_problem(expected), "%s → %s; veio %s" % [changes, expected, _problems])


func _has_problem(expected: String) -> bool:
	return _problems.any(func(problem: String) -> bool: return expected in problem)


## Abre o último teste pedido, como faz a interface.
func _open() -> CheckSession:
	return _story.open_check(_find(GameEvent.CHECK_REQUESTED))


func _fail(player: int, object_id := "mud") -> void:
	_resolve(player, 2, object_id)


## O jogador usa o objeto e rola o valor.
func _resolve(player: int, value: int, object_id := "mud") -> void:
	_story.use_object(object_id, player, _story.heroes[player])
	var session := _open()
	session.lead(player)
	_dice.load_values([value])
	session.roll(player)
	_story.close_check()


func _get_types() -> Array:
	return _events.map(func(event: GameEvent) -> String: return event.type)


func _count(type: String) -> int:
	return _get_types().count(type)


## Dados do último evento do tipo.
func _find(type: String) -> Dictionary:
	for index in range(_events.size() - 1, -1, -1):
		if _events[index].type == type:
			return _events[index].data
	return {}
