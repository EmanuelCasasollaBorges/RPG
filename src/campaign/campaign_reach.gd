class_name CampaignReach
extends RefCounted
## Percorre uma campanha para saber até onde o grupo chega se alguns testes derem sempre errado e se
## ninguém souber magia.
##
## Cada passo acrescenta o que passa a ser possível, até nada mais mudar. Na dúvida, supõe que dá:
## uma marca só precisa poder ser criada, e qualquer personagem pode estar no grupo. Por isso, o que
## aqui for impossível é mesmo impossível, mas uma história ainda pode ter becos que escapem.

## Maior dificuldade que qualquer um alcança um dia, com 20 no dado e -1 de modificador.
const _MAX_SURE_DIFFICULTY := 19

var _definition: Dictionary
## Testes que nunca dão certo nesta análise. Os outros nunca dão errado.
var _failing: Dictionary[String, bool] = {}
## Alguém do grupo conjura e leva uma luz forte.
var _has_magic: bool

## Tudo o que é possível, como `flag/nome`.
var _facts: Dictionary[String, bool] = {}
var _has_changed := false


## Retorna um problema para cada missão principal que uma falha nos dados, ou a falta de magia,
## impediria de concluir. Um teste com `decisive` pode fazer isso: o autor escreveu esse final.
static func find_dead_ends(definition: Dictionary) -> Array[String]:
	var problems: Array[String] = []
	var risky: Array[String] = []
	for check_id: String in definition.checks:
		if not definition.checks[check_id].decisive:
			risky.append(check_id)
	var lucky := CampaignReach.new(definition, [])
	var mundane := CampaignReach.new(definition, [], false)
	var unlucky := CampaignReach.new(definition, risky, false)
	for quest_id: String in definition.quests:
		if definition.quests[quest_id].kind != "main" or not lucky._has_completed(quest_id):
			continue
		if mundane._is_lost(quest_id, lucky):
			problems.append((
				"quests > %s: só se conclui com magia. Ofereça um caminho a quem não conjura nem"
				+ " leva uma luz."
			) % quest_id)
		elif unlucky._is_lost(quest_id, lucky):
			var culprits := risky.filter(func(check_id: String) -> bool:
				return CampaignReach.new(definition, [check_id], false)._is_lost(quest_id, lucky)
			)
			problems.append((
				"checks > %s: uma falha impede concluir a missão principal '%s'. Ofereça outro"
				+ " caminho, permita tentar de novo com 'retry': 'always' ou, se esse for um final,"
				+ " use 'decisive'."
			) % [", ".join(risky if culprits.is_empty() else culprits), quest_id])
	return problems


func _init(definition: Dictionary, failing: Array, has_magic := true) -> void:
	_definition = definition
	_has_magic = has_magic
	for check_id: String in failing:
		_failing[check_id] = true
	_add("map", definition.start.map)
	_has_changed = true
	while _has_changed:
		_has_changed = false
		_advance()


## Verdadeiro se a missão não pode ser concluída ou se fracassa só por causa dos dados.
func _is_lost(quest_id: String, lucky: CampaignReach) -> bool:
	if not _has_completed(quest_id):
		return true
	var key := "failed/%s" % quest_id
	return _facts.has(key) and not lucky._facts.has(key)


func _has_completed(quest_id: String) -> bool:
	return _facts.has("completed/%s" % quest_id)


func _advance() -> void:
	for map_id: String in _definition.maps:
		if not _facts.has("map/%s" % map_id):
			continue
		for entity: Dictionary in _definition.maps[map_id].entities:
			if _can_meet(entity["if"]):
				_visit(entity)
	for narration_id: String in _definition.narrations:
		var narration: Dictionary = _definition.narrations[narration_id]
		if _can_happen(narration.when) and _can_meet(narration["if"]) and narration.after.all(
			func(previous: String) -> bool: return _facts.has("narration/%s" % previous)
		):
			_add("narration", narration_id)
			_apply(narration.effects)
	for check_id: String in _definition.checks:
		if _can_happen(_definition.checks[check_id].when):
			_attempt(check_id)
	for encounter_id: String in _definition.encounters:
		if _can_happen(_definition.encounters[encounter_id].when):
			_fight(encounter_id)
	for quest_id: String in _definition.quests:
		if _facts.has("started/%s" % quest_id):
			_advance_quest(_definition.quests[quest_id])
	_travel_around()


## Pelo mapa da região, o grupo vai de um lugar onde esteve a outro que conhece, por uma estrada
## conhecida. O que pode acontecer no caminho, acontece.
func _travel_around() -> void:
	for road_id: String in _definition.roads:
		var road: Dictionary = _definition.roads[road_id]
		if not _can_meet(road.known_if):
			continue
		var ends: Array[Dictionary] = [_definition.places[road.from], _definition.places[road.to]]
		for index in 2:
			var start := ends[index]
			var finish := ends[1 - index]
			if not _has_been_at(start) or not _knows(finish):
				continue
			for event: Dictionary in road.events:
				if _can_meet(event["if"]) and not _facts.has("road_event/%s" % event.id):
					_add("road_event", event.id)
					_apply(event.effects)
			_add("map", finish.map)


func _has_been_at(place: Dictionary) -> bool:
	return _facts.has("map/%s" % place.map) or place.inside.any(func(map_id: String) -> bool:
		return _facts.has("map/%s" % map_id)
	)


func _knows(place: Dictionary) -> bool:
	return _has_been_at(place) or (place.known_if != null and _can_meet(place.known_if))


func _visit(entity: Dictionary) -> void:
	match entity.kind:
		"npc":
			_add("npc", entity.npc)
			_talk(_definition.npcs[entity.npc].dialogue)
			return
		"region":
			_add("region", entity.id)
			return
	_add("object", "%s/%s" % [entity.id, _get_first_state(entity)])
	if _has_magic and entity.aura != null:
		_apply(entity.aura.effects)
	var is_open := _has_magic and _enchant(entity)
	if entity.locked != null and not is_open and not _can_unlock(entity.locked):
		_add("refused", entity.id)
		return
	_add("used", entity.id)
	_add("object", "%s/%s" % [entity.id, CampaignSchema.OBJECT_STATES[entity.kind][1]])
	_apply(entity.effects)
	if entity.kind == "lever":
		_apply(entity.effects_off)
	if entity.get("loot") != null:
		_receive(entity.loot)
	if not entity.get("rest", "").is_empty():
		_add("rest", entity.id)
	for camp: Dictionary in _definition.camps.values():
		if camp.object == entity.id:
			_rest_at(camp)
	if not entity.check.is_empty():
		_attempt(entity.check)
	if entity.get("to") != null:
		_add("map", entity.to.map)


## Verdadeiro se alguma magia usa o objeto, mesmo trancado.
func _enchant(entity: Dictionary) -> bool:
	var is_open: bool = entity.locked != null and not entity.locked.check.is_empty()
	for reaction: Dictionary in entity.spells:
		if _can_meet(reaction["if"]):
			_apply(reaction.effects)
			is_open = is_open or reaction.use
	return is_open


func _can_unlock(lock: Dictionary) -> bool:
	if lock["if"].any(_can_be_false):
		return true
	if lock.check.is_empty():
		return false
	_attempt(lock.check)
	return _facts.has("passed/%s" % lock.check)


func _talk(dialogue_id: String) -> void:
	var dialogue: Dictionary = _definition.dialogues[dialogue_id]
	_add("dialogue", dialogue_id)
	var nodes: Dictionary[String, Dictionary] = {}
	for node: Dictionary in dialogue.nodes:
		nodes[node.id] = node
	var pending: Array[String] = []
	for start: Dictionary in dialogue.starts:
		if _can_meet(start["if"]):
			pending.append(start.node)
	var seen: Dictionary[String, bool] = {}
	while not pending.is_empty():
		var node_id: String = pending.pop_back()
		if node_id.is_empty() or seen.has(node_id):
			continue
		seen[node_id] = true
		_apply(nodes[node_id].effects)
		pending.append(nodes[node_id].next)
		for option: Dictionary in nodes[node_id].options:
			if _can_meet(option["if"]):
				pending.append_array(_choose(option))


## Falas a que a resposta pode levar.
func _choose(option: Dictionary) -> Array[String]:
	_apply(option.effects)
	if option.check == null:
		return [option.next]
	_attempt(option.check.id)
	var next: Array[String] = []
	if _facts.has("passed/%s" % option.check.id):
		next.append(option.check.success)
	if _facts.has("missed/%s" % option.check.id):
		next.append(option.check.failure)
	return next


func _attempt(check_id: String) -> void:
	var check: Dictionary = _definition.checks[check_id]
	if not _can_meet(check["if"]):
		return
	if _failing.has(check_id):
		_add("missed", check_id)
		_apply(check.on_failure)
	if not _failing.has(check_id) or _is_sure(check):
		_add("passed", check_id)
		_apply(check.on_success)


## Uma derrota volta para antes da luta, então vencê-la é só questão de insistir.
func _fight(encounter_id: String) -> void:
	var encounter: Dictionary = _definition.encounters[encounter_id]
	if not _can_meet(encounter["if"]) or not _facts.has("map/%s" % encounter.map):
		return
	_finish_encounter(encounter, "won", encounter.on_victory)
	if encounter.flee_at > 0:
		_add("encounter", "%s/surrendered" % encounter_id)
	if encounter.retreat:
		_add("encounter", "%s/fled" % encounter_id)
		_apply(encounter.on_retreat)


func _finish_encounter(encounter: Dictionary, outcome: String, effects: Array) -> void:
	_add("encounter", "%s/%s" % [encounter.id, outcome])
	_add("encounter", "%s/over" % encounter.id)
	if encounter.reward != null:
		_receive(encounter.reward)
	_apply(effects)


## Com tentativas livres e uma dificuldade alcançável, é só questão de insistir.
func _is_sure(check: Dictionary) -> bool:
	return (
		check.retry == "always" and check.only.is_empty()
		and check.difficulty <= _MAX_SURE_DIFFICULTY
	)


func _advance_quest(quest: Dictionary) -> void:
	for objective: Dictionary in quest.objectives:
		var key := "%s/%s" % [quest.id, objective.id]
		if objective.hidden and not _facts.has("revealed/%s" % key):
			continue
		if not objective.after.all(
			func(previous: String) -> bool: return _facts.has("done/%s/%s" % [quest.id, previous])
		):
			continue
		_add("open", key)
		if (
			_facts.has("forced/%s" % key) or _can_happen(objective.done_when)
			or _can_reach(objective.goal)
		):
			_add("done", key)
			_apply(objective.effects)
	if quest.objectives.all(func(objective: Dictionary) -> bool:
		return objective.optional or _facts.has("done/%s/%s" % [quest.id, objective.id])
	):
		_add("completed", quest.id)
		if quest.reward != null:
			_receive(quest.reward)
		_apply(quest.on_complete)


func _can_reach(goal: Dictionary) -> bool:
	if goal.is_empty():
		return false
	var kind: String = goal.keys()[0]
	var target: String = goal[kind]
	match kind:
		"talk", "return":
			return _facts.has("npc/%s" % target)
		"visit":
			return _facts.has("map/%s" % target)
		"reach":
			return _facts.has("region/%s" % target)
		"find":
			return _facts.has("item/%s" % target)
		"decide":
			return _facts.has("decision/%s" % target)
		"overcome":
			return _facts.has("encounter/%s/over" % target)
	return _facts.has("used/%s" % target)


func _apply(effects: Array) -> void:
	for effect: Dictionary in effects:
		if effect.has("set_flag"):
			_add("flag", effect.set_flag)
		elif effect.has("decide"):
			_add("decision", effect.decide)
			_add("choice", "%s/%s" % [effect.decide, effect["as"]])
		elif effect.has("start_quest"):
			if _can_meet(_definition.quests[effect.start_quest].requires):
				_add("started", effect.start_quest)
		elif effect.has("fail_quest"):
			_add("failed", effect.fail_quest)
			if _facts.has("started/%s" % effect.fail_quest):
				_apply(_definition.quests[effect.fail_quest].on_fail)
		elif effect.has("complete_objective"):
			_add("forced", "%s/%s" % [effect.of, effect.complete_objective])
		elif effect.has("reveal_objective"):
			_add("revealed", "%s/%s" % [effect.of, effect.reveal_objective])
		elif effect.has("reward"):
			_receive(effect.reward)
		elif effect.has("set_object"):
			_add("object", "%s/%s" % [effect.set_object, effect.to])
		elif effect.has("travel"):
			_add("map", effect.travel.map)
		elif effect.has("check"):
			_attempt(effect.check)
		elif effect.has("start_encounter"):
			_fight(effect.start_encounter)
		elif effect.has("avoid_encounter"):
			var encounter: Dictionary = _definition.encounters[effect.avoid_encounter]
			_finish_encounter(encounter, "avoided", encounter.on_avoid)
		elif effect.has("rest"):
			_add("rest", effect.id)
		elif effect.has("open_shop"):
			_visit_shop(_definition.shops[effect.open_shop])
		elif effect.has("open_inn"):
			_rest_at(_definition.inns[effect.open_inn])


## Supõe que o grupo sempre tem o que o descanso custa. Uma noite que o mestre precisa pedir pode
## nunca acontecer.
func _rest_at(place: Dictionary) -> void:
	if not _can_meet(place["if"]):
		return
	_add("rest", place.id)
	for talk: Dictionary in place.talks:
		if _can_meet(talk["if"]):
			_apply(talk.effects)
	for night: Dictionary in place.nights:
		if not night.asked and _can_meet(night["if"]):
			_add("night", "%s/%s" % [place.id, night.id])
			_apply(night.effects)


## Supõe que o grupo sempre junta o ouro.
func _visit_shop(shop: Dictionary) -> void:
	for good: Dictionary in shop.stock:
		if _can_meet(good["if"]):
			_add("item", good.item)


func _receive(reward: Dictionary) -> void:
	for item: Dictionary in reward.items:
		_add("item", item.id)


## Verdadeiro se o acontecimento é possível. Um padrão vazio não espera nada.
func _can_happen(pattern: Dictionary) -> bool:
	match pattern.get("event", ""):
		"":
			return false
		GameEvent.MAP_ENTERED:
			return not pattern.has("map") or _facts.has("map/%s" % pattern.map)
		GameEvent.REGION_ENTERED:
			return not pattern.has("region") or _facts.has("region/%s" % pattern.region)
		GameEvent.OBJECT_USED:
			return not pattern.has("object") or _facts.has("used/%s" % pattern.object)
		GameEvent.OBJECT_STATE_CHANGED:
			if not pattern.has("object") or not pattern.has("state"):
				return true
			return _facts.has("object/%s/%s" % [pattern.object, pattern.state])
		GameEvent.DIALOGUE_STARTED, GameEvent.DIALOGUE_ENDED, GameEvent.DIALOGUE_OPTION_CHOSEN:
			if pattern.has("npc"):
				return _facts.has("npc/%s" % pattern.npc)
			return not pattern.has("dialogue") or _facts.has("dialogue/%s" % pattern.dialogue)
		GameEvent.FLAG_CHANGED:
			return not pattern.has("flag") or _facts.has("flag/%s" % pattern.flag)
		GameEvent.DECISION_MADE:
			if pattern.has("choice"):
				return _facts.has("choice/%s/%s" % [pattern.decision, pattern.choice])
			return not pattern.has("decision") or _facts.has("decision/%s" % pattern.decision)
		GameEvent.QUEST_STARTED:
			return not pattern.has("quest") or _facts.has("started/%s" % pattern.quest)
		GameEvent.QUEST_COMPLETED:
			return not pattern.has("quest") or _has_completed(pattern.quest)
		GameEvent.QUEST_FAILED:
			return not pattern.has("quest") or _facts.has("failed/%s" % pattern.quest)
		GameEvent.OBJECTIVE_COMPLETED:
			if not pattern.has("objective"):
				return true
			return _facts.has("done/%s/%s" % [pattern.quest, pattern.objective])
		GameEvent.HEROES_RESTED, GameEvent.REST_STARTED:
			return not pattern.has("source") or _facts.has("rest/%s" % pattern.source)
		GameEvent.NIGHT_DISTURBED:
			return not pattern.has("night") or _facts.has(
				"night/%s/%s" % [pattern.source, pattern.night]
			)
		GameEvent.CAMP_STARTED, GameEvent.CAMP_ENDED:
			return not pattern.has("camp") or _facts.has("rest/%s" % pattern.camp)
		GameEvent.NARRATION_STARTED, GameEvent.NARRATION_ENDED:
			return not pattern.has("narration") or _facts.has("narration/%s" % pattern.narration)
		GameEvent.CHECK_RESOLVED:
			return not pattern.has("check") or _can_resolve(pattern)
		GameEvent.ENCOUNTER_RESOLVED:
			if not pattern.has("encounter"):
				return true
			if not pattern.has("outcome"):
				return _has_met(pattern.encounter)
			return _facts.has("encounter/%s/%s" % [pattern.encounter, pattern.outcome])
	return true


func _can_resolve(pattern: Dictionary) -> bool:
	var has_passed := _facts.has("passed/%s" % pattern.check)
	var has_missed := _facts.has("missed/%s" % pattern.check)
	if not pattern.has("passed"):
		return has_passed or has_missed
	return has_passed if pattern.passed else has_missed


func _has_met(encounter_id: String) -> bool:
	return CampaignSchema.ENCOUNTER_OUTCOMES.any(func(outcome: String) -> bool:
		return _facts.has("encounter/%s/%s" % [encounter_id, outcome])
	)


func _can_meet(conditions: Array) -> bool:
	return conditions.all(_can_be_true)


func _can_be_true(condition: Dictionary) -> bool:
	if condition.has("flag"):
		return not condition["is"] or _facts.has("flag/%s" % condition.flag)
	if condition.has("quest"):
		match condition["is"]:
			"active":
				return _facts.has("started/%s" % condition.quest)
			"completed", "failed":
				return _facts.has("%s/%s" % [condition["is"], condition.quest])
			"available":
				return _can_meet(_definition.quests[condition.quest].requires)
		return true
	if condition.has("objective"):
		return not condition["is"] or _facts.has("done/%s/%s" % [condition.of, condition.objective])
	if condition.has("object"):
		return _facts.has("object/%s/%s" % [condition.object, condition["is"]])
	if condition.has("decision"):
		return _facts.has("choice/%s/%s" % [condition.decision, condition["is"]])
	if condition.has("check"):
		match condition["is"]:
			"passed":
				return _facts.has("passed/%s" % condition.check)
			"failed":
				return _facts.has("missed/%s" % condition.check)
		return true
	if condition.has("rested"):
		return not condition["is"] or _facts.has("rest/%s" % condition.rested)
	if condition.has("item"):
		# Os itens comuns podem vir de qualquer lugar, como o equipamento inicial.
		return (
			not condition["is"] or not _definition.items.has(condition.item)
			or _facts.has("item/%s" % condition.item)
		)
	if condition.has("encounter") and condition["is"] != "pending":
		return _facts.has("encounter/%s/%s" % [condition.encounter, condition["is"]])
	if condition.has("can_cast"):
		return _has_magic
	if condition.has("light"):
		return _has_magic or not condition.light
	if condition.has("any"):
		return condition.any.any(_can_be_true)
	if condition.has("not"):
		return _can_be_false(condition["not"])
	return true


func _can_be_false(condition: Dictionary) -> bool:
	if condition.has("flag"):
		return condition["is"] or _facts.has("flag/%s" % condition.flag)
	if condition.has("quest") and condition["is"] in ["inactive", "available"]:
		return _facts.has("started/%s" % condition.quest)
	if condition.has("objective"):
		return condition["is"] or _facts.has("done/%s/%s" % [condition.of, condition.objective])
	if condition.has("object"):
		var prefix := "object/%s/" % condition.object
		return _facts.keys().any(func(fact: String) -> bool:
			return fact.begins_with(prefix) and fact != prefix + condition["is"]
		)
	if condition.has("check") and condition["is"] == "untried":
		return _can_resolve({"check": condition.check})
	if condition.has("rested"):
		return condition["is"] or _facts.has("rest/%s" % condition.rested)
	if condition.has("item"):
		return (
			condition["is"] or not _definition.items.has(condition.item)
			or _facts.has("item/%s" % condition.item)
		)
	if condition.has("encounter") and condition["is"] == "pending":
		return _has_met(condition.encounter)
	if condition.has("any"):
		return condition.any.all(_can_be_false)
	if condition.has("not"):
		return _can_be_true(condition["not"])
	return true


func _get_first_state(object: Dictionary) -> String:
	if object.state.is_empty():
		return CampaignSchema.OBJECT_STATES[object.kind][0]
	return object.state


func _add(kind: String, name: String) -> void:
	var fact := "%s/%s" % [kind, name]
	if not _facts.has(fact):
		_facts[fact] = true
		_has_changed = true
