class_name CheckLog
extends RefCounted
## Testes da partida: quem já tentou cada um, o que saiu e quem ainda pode tentar.
##
## Monta os testes a partir da campanha e das fichas. Não aplica consequências: isso é da `Story`.

const UNTRIED := "untried"
const PASSED := "passed"
const FAILED := "failed"

var _story: Story
var _states: Dictionary[String, String] = {}
## Vagas de quem já rolou em cada teste.
var _attempts: Dictionary[String, Array] = {}
var _history: Array[Dictionary] = []


func _init(story: Story) -> void:
	_story = story


## Resultado da última tentativa, ou `UNTRIED`.
func get_state(check_id: String) -> String:
	return _states.get(check_id, UNTRIED)


## Todos os testes resolvidos, do mais antigo para o mais novo.
func get_history() -> Array[Dictionary]:
	return _history.duplicate()


## Vagas de quem pode rolar agora. `player` é quem provocou o teste, ou `CheckSession.NOBODY`.
func list_candidates(check_id: String, player: int) -> Array[int]:
	var candidates: Array[int] = []
	var check: Dictionary = _story.campaign.checks[check_id]
	var state := get_state(check_id)
	if state == PASSED or (state == FAILED and check.retry == "never"):
		return candidates
	if not _story.is_met(check["if"]):
		return candidates
	var tried: Array = _attempts.get(check_id, []) if check.retry == "each" else []
	for hero in _list_able(check):
		if hero not in tried and (check.who != "actor" or hero == player):
			candidates.append(hero)
	return candidates


## Abre uma tentativa, ou retorna `null` se ninguém puder fazê-la agora.
func create_session(check_id: String, player: int) -> CheckSession:
	var candidates := list_candidates(check_id, player)
	if candidates.is_empty():
		return null
	var check: Dictionary = _story.campaign.checks[check_id]
	var tests: Dictionary[int, D20Test] = {}
	for hero in _list_able(check):
		tests[hero] = _create_test(check, _story.get_hero(hero))
		var vitality := _story.get_hero(hero).vitality
		if check.kind == "save":
			vitality.conditions.affect_save(tests[hero], check.attribute)
			vitality.boons.affect_save(tests[hero], check.attribute)
		else:
			vitality.conditions.affect_check(tests[hero])
			vitality.boons.affect_check(tests[hero])
	var number := _history.size() + 1
	var session := CheckSession.new(
		"%s/%d" % [check_id, number], _story.dice, tests, candidates, check.difficulty
	)
	session.is_group = check.who == "group"
	# Ninguém ajuda outro a resistir.
	session.allows_help = check.help and check.kind == "ability"
	if not session.is_group and candidates.size() == 1:
		session.lead(candidates[0])
	return session


## Guarda o que saiu de uma tentativa encerrada e retorna a anotação do histórico.
func record(check_id: String, session: CheckSession) -> Dictionary:
	_states[check_id] = PASSED if session.is_success() else FAILED
	var results := session.get_results()
	for result in results:
		_attempts.get_or_add(check_id, []).append(result.player)
	var entry: Dictionary = PlainData.copy_read_only({
		"check": check_id,
		"passed": session.is_success(),
		"player": session.leader,
		"results": results.map(func(result: D20Result) -> Dictionary: return result.to_dict()),
	})
	_history.append(entry)
	return entry


func to_dict() -> Dictionary:
	return {
		"states": _states.duplicate(),
		"attempts": _attempts.duplicate(true),
		"history": _history.duplicate(true),
	}


func load_dict(data: Dictionary) -> void:
	_states.assign(data.states)
	_attempts.assign(data.attempts.duplicate(true))
	_history.assign(data.history)


## Vagas de quem conseguiria tentar, mesmo que já tenha gastado a chance.
func _list_able(check: Dictionary) -> Array[int]:
	var able: Array[int] = []
	for hero in _story.heroes:
		if _story.is_met(check.only, _story.heroes[hero]):
			able.append(hero)
	return able


func _create_test(check: Dictionary, hero: Hero) -> D20Test:
	var test: D20Test
	var sheet := hero.sheet
	if check.kind == "save":
		test = D20Test.for_save(sheet, check.attribute, check.against)
		if check.against in hero.vitality.wards:
			test.add_advantage("Proteção")
	else:
		var attribute: String = check.attribute
		if attribute.is_empty():
			attribute = Skills.get_attribute(check.skill)
		# Saber usar uma ferramenta só ajuda quem está com ela.
		var tool: String = check.tool if hero.has_tool(check.tool) else ""
		test = D20Test.for_ability(sheet, attribute, check.skill, tool)
	for reason: Dictionary in check.advantage:
		if _story.is_met(reason["if"], sheet):
			test.add_advantage(reason.text)
	for reason: Dictionary in check.disadvantage:
		if _story.is_met(reason["if"], sheet):
			test.add_disadvantage(reason.text)
	return test
