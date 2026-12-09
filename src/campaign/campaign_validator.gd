class_name CampaignValidator
extends RefCounted
## Confere as ligações entre os elementos de uma campanha já lida pelo `CampaignReader`.
##
## Percorre tudo duas vezes: primeiro anota o que os efeitos provocam, depois confere cada
## referência. Assim uma condição sobre algo que nunca acontece também é um problema.

const _EFFECT_FIELDS: Array[String] = [
	"effects", "effects_off", "on_complete", "on_fail", "on_success", "on_failure", "on_victory",
	"on_retreat", "on_avoid",
]
const _CONDITION_FIELDS: Array[String] = [
	"if", "requires", "only", "surprised_if", "free_if", "known_if"
]
## Condições sobre a ficha de quem age.
const _CHARACTER_CONDITIONS: Array[String] = [
	"race", "class", "attribute", "proficient", "can_cast",
]
const _REWARD_FIELDS: Array[String] = ["loot", "reward"]
const _PATTERN_FIELDS: Array[String] = ["when", "done_when"]
const _REST_EVENTS: Array[String] = [
	GameEvent.REST_STARTED, GameEvent.NIGHT_DISTURBED, GameEvent.HEROES_RESTED,
]

var problems: Array[String] = []

var _definition: Dictionary
## Tipo de cada objeto e região de todos os mapas, pelo identificador.
var _object_kinds: Dictionary[String, String] = {}
var _set_flags: Dictionary[String, bool] = {}
var _started_quests: Dictionary[String, bool] = {}
## Objetivos concluídos por efeitos, como `missão/objetivo`.
var _completed_objectives: Dictionary[String, bool] = {}
## Objetivos revelados por efeitos, do mesmo jeito.
var _revealed_objectives: Dictionary[String, bool] = {}
## Escolhas possíveis de cada decisão.
var _choices: Dictionary[String, Array] = {}
## Itens que alguma recompensa entrega.
var _items: Dictionary[String, bool] = {}
## Testes que um objeto ou uma resposta pede, em nome de quem age.
var _acted_checks: Dictionary[String, bool] = {}
## Testes que algum efeito pede, em nome de ninguém.
var _effect_checks: Dictionary[String, bool] = {}
## Encontros que algum efeito começa ou evita.
var _started_encounters: Dictionary[String, bool] = {}
## Descansos que a campanha permite, pelo identificador.
var _rests: Dictionary[String, bool] = {}
## Caminhos dos nós de cada cenário já consultado.
var _scene_nodes: Dictionary[String, Dictionary] = {}


## Retorna os problemas da definição, ou uma lista vazia se ela estiver completa.
func find_problems(definition: Dictionary) -> Array[String]:
	_definition = definition
	_collect_outcomes(definition)
	for map_id: String in definition.maps:
		_collect_objects(map_id)
	_collect_rest_places()

	_check_place(definition.start, "start")
	_check_chapters()
	for map_id: String in definition.maps:
		_check_map(definition.maps[map_id], "maps > %s" % map_id)
	for npc_id: String in definition.npcs:
		_check_npc(definition.npcs[npc_id], "npcs > %s" % npc_id)
	for dialogue_id: String in definition.dialogues:
		_check_dialogue(definition.dialogues[dialogue_id], "dialogues > %s" % dialogue_id)
	for quest_id: String in definition.quests:
		_check_quest(definition.quests[quest_id], "quests > %s" % quest_id)
	for encounter_id: String in definition.encounters:
		_check_encounter(definition.encounters[encounter_id], "encounters > %s" % encounter_id)
	for narration_id: String in definition.narrations:
		_check_narration(definition.narrations[narration_id], "narrations > %s" % narration_id)
	for shop_id: String in definition.shops:
		_check_shop(definition.shops[shop_id], "shops > %s" % shop_id)
	for check_id: String in definition.checks:
		_check_check(definition.checks[check_id], "checks > %s" % check_id)
	_check_rest_places()
	_check_items()
	_check_region_map()
	for collection in CampaignSchema.COLLECTIONS:
		for id: String in definition[collection]:
			_check_rules(definition[collection][id], "%s > %s" % [collection, id])
	# Só com as ligações certas dá para percorrer a história.
	if problems.is_empty():
		problems = CampaignReach.find_dead_ends(definition)
	return problems


## Retorna os problemas de efeitos que não estão na definição. Eles só podem citar o que ela já tem:
## uma marca que nenhuma condição espera não serviria para nada.
func find_effect_problems(definition: Dictionary, effects: Array) -> Array[String]:
	_definition = definition
	_collect_outcomes(definition)
	for map_id: String in definition.maps:
		_collect_objects(map_id)
	_collect_rest_places()
	for effect: Dictionary in effects:
		_check_effect(effect, "efeito")
		if effect.has("set_flag"):
			_check_flag(effect.set_flag, "efeito")
	return problems


## Anota o que cada efeito provoca, onde quer que ele esteja.
func _collect_outcomes(value: Variant) -> void:
	if value is Array:
		for item: Variant in value:
			_collect_outcomes(item)
	elif value is Dictionary:
		for field: String in value:
			if field in _EFFECT_FIELDS:
				for effect: Dictionary in value[field]:
					_collect_effect(effect)
			elif field in _REWARD_FIELDS and value[field] != null:
				_collect_items(value[field])
			else:
				_collect_outcomes(value[field])


func _collect_effect(effect: Dictionary) -> void:
	if effect.has("set_flag"):
		_set_flags[effect.set_flag] = true
	elif effect.has("start_quest"):
		_started_quests[effect.start_quest] = true
	elif effect.has("complete_objective"):
		_completed_objectives["%s/%s" % [effect.of, effect.complete_objective]] = true
	elif effect.has("reveal_objective"):
		_revealed_objectives["%s/%s" % [effect.of, effect.reveal_objective]] = true
	elif effect.has("decide"):
		_choices.get_or_add(effect.decide, []).append(effect["as"])
	elif effect.has("reward"):
		_collect_items(effect.reward)
	elif effect.has("check"):
		_effect_checks[effect.check] = true
	elif effect.has("start_encounter"):
		_started_encounters[effect.start_encounter] = true
	elif effect.has("rest"):
		_rests[effect.id] = true


func _collect_items(reward: Dictionary) -> void:
	for item: Dictionary in reward.items:
		_items[item.id] = true


func _check_shop(shop: Dictionary, path: String) -> void:
	_check_reference("npcs", shop.npc, path)
	var known: Dictionary[String, bool] = {}
	for good: Dictionary in shop.stock:
		if not _check_item(good.item, path):
			continue
		var item := _find_item(good.item)
		if known.has(good.item):
			_report(path, "'%s' aparece duas vezes" % good.item)
		known[good.item] = true
		if item.value == 0 and good.price == 0:
			_report(path, "'%s' precisa de 'price'" % good.item)
		if good["if"].any(_is_about_character):
			_report(path, "'if' não pode citar um personagem: a loja atende o grupo")
	for category: String in shop.buys:
		if category in ItemSchema.ESSENTIAL:
			_report(path, "ninguém vende itens do tipo '%s'" % category)
	for rule: Dictionary in shop.prices:
		if rule["if"].any(_is_about_character):
			_report(path, "'prices' não pode citar um personagem: o preço é do grupo")


func _collect_rest_places() -> void:
	for collection: String in ["camps", "inns"]:
		for id: String in _definition[collection]:
			if _rests.has(id):
				_report("%s > %s" % [collection, id], "já há um descanso com esse identificador")
			_rests[id] = true


func _check_rest_places() -> void:
	var fires: Dictionary[String, bool] = {}
	for camp_id: String in _definition.camps:
		var camp: Dictionary = _definition.camps[camp_id]
		var path := "camps > %s" % camp_id
		if _object_kinds.get(camp.object) != "campfire":
			_report(path, "'%s' não é uma fogueira" % camp.object)
		elif fires.has(camp.object):
			_report(path, "a fogueira '%s' já tem um acampamento" % camp.object)
		elif _rests.has(camp.object):
			_report(path, "a fogueira '%s' não pode ter também 'rest'" % camp.object)
		fires[camp.object] = true
		if not ResourceLoader.exists(Campaign.get_camp_scene_path(camp.scene)):
			_report(path, "não existe o cenário de acampamento '%s'" % camp.scene)
		_check_scene_sounds(camp.sounds, path)
		_check_rest_place(camp, path)
	for inn_id: String in _definition.inns:
		var inn: Dictionary = _definition.inns[inn_id]
		var path := "inns > %s" % inn_id
		_check_rest_place(inn, path)
		if inn.free_if.any(_is_about_character):
			_report(path, "'free_if' não pode citar um personagem: a noite é do grupo")
		for rule: Dictionary in inn.prices:
			if rule["if"].any(_is_about_character):
				_report(path, "'prices' não pode citar um personagem: o preço é do grupo")


func _check_rest_place(place: Dictionary, path: String) -> void:
	_check_unique_ids(place.talks, path)
	_check_unique_ids(place.nights, path)
	if place["if"].any(_is_about_character):
		_report(path, "'if' não pode citar um personagem: o grupo descansa junto")
	if Hero.LONG_REST not in place.rests and not place.nights.is_empty():
		_report(path, "'nights' só acontecem em um descanso longo")
	for night: Dictionary in place.nights:
		if night["if"].any(_is_about_character):
			_report("%s > %s" % [path, night.id], "'if' não pode citar um personagem: é do grupo")


## Pagar ou conjurar exige que a própria resposta confira se dá. Os efeitos de outros lugares não têm
## como recusar.
func _check_payment(option: Dictionary, path: String) -> void:
	for effect: Dictionary in option.effects:
		if effect.has("cast") and not option["if"].any(
			func(condition: Dictionary) -> bool: return condition.get("can_cast") == effect["cast"]
		):
			_report(path, "uma resposta que usa 'cast' precisa exigir 'can_cast' em 'if'")
		if effect.has("pay") and not option["if"].any(
			func(condition: Dictionary) -> bool: return condition.get("gold", 0) >= effect.pay
		):
			_report(path, "uma resposta que usa 'pay' precisa exigir 'gold' em 'if'")


func _collect_objects(map_id: String) -> void:
	for entity: Dictionary in _definition.maps[map_id].entities:
		if not entity.has("id"):
			continue
		if _object_kinds.has(entity.id):
			_report("maps > %s" % map_id, "identificador de objeto repetido '%s'" % entity.id)
		_object_kinds[entity.id] = entity.kind
		if entity.kind == "region":
			continue
		_acted_checks[entity.check] = true
		if not entity.get("rest", "").is_empty():
			_rests[entity.id] = true
		if entity.locked != null:
			_acted_checks[entity.locked.check] = true


func _check_chapters() -> void:
	_check_unique_ids(_definition.chapters, "chapters")
	var chapter_of_quest: Dictionary[String, String] = {}
	for chapter: Dictionary in _definition.chapters:
		var path := "chapters > %s" % chapter.id
		for quest_id: String in chapter.quests:
			_check_reference("quests", quest_id, path)
			if chapter_of_quest.has(quest_id):
				_report(path, "a missão '%s' já está em '%s'" % [
					quest_id, chapter_of_quest[quest_id]
				])
			chapter_of_quest[quest_id] = chapter.id
	for quest_id: String in _definition.quests:
		if not chapter_of_quest.has(quest_id):
			_report("quests > %s" % quest_id, "não está em nenhum capítulo")


func _check_map(map: Dictionary, path: String) -> void:
	if map.scene.is_empty() == map.layout.is_empty():
		_report(path, "use 'scene', um cenário do jogo, ou 'layout', um mapa da campanha, e só um deles")
		return
	if not map.layout.is_empty():
		if not _definition.get("layouts", {}).has(map.layout):
			_report(path, "o mapa '%s' não pôde ser lido" % map.layout)
			return
	elif not ResourceLoader.exists(Campaign.get_scene_path(map.scene)):
		_report(path, "não existe o cenário '%s'" % map.scene)
		return
	_check_scene_sounds(map.sounds, path)
	for index: int in map.entities.size():
		var entity: Dictionary = map.entities[index]
		var entity_path := "%s > %s" % [path, entity.get("id", "entities[%d]" % index)]
		_check_spot(map.id, entity.spot, entity_path)
		if entity["if"].any(_is_about_character):
			_report(entity_path, "'if' não pode citar um personagem: o grupo chega junto")
		if entity.kind == "npc":
			_check_reference("npcs", entity.npc, entity_path)
			continue
		if entity.kind == "region":
			continue
		_check_object(entity, entity_path)
		if entity.get("to") != null:
			_check_place(entity.to, entity_path)
		elif entity.kind == "door" and entity.locked == null:
			_report(entity_path, "uma porta sem 'to' precisa de 'locked'")


func _check_object(object: Dictionary, path: String) -> void:
	if not object.state.is_empty():
		_check_object_state(object.id, object.state, path)
	if not object.check.is_empty():
		_check_reference("checks", object.check, path)
		if object.get("to") != null:
			_report(path, "uma passagem não pede 'check'; use o 'check' de 'locked'")
	if object.locked != null and not object.locked.check.is_empty():
		_check_reference("checks", object.locked.check, path)
	for reaction: Dictionary in object.spells:
		var spell := SpellCatalog.find(reaction.spell)
		if _check_spell(reaction.spell, path) and SpellSchema.OBJECT not in spell.world:
			_report(path, "'%s' não se conjura em um objeto" % reaction.spell)
	if not ResourceLoader.exists(Campaign.get_look_path(object)):
		_report(path, "não existe a aparência '%s' para '%s'" % [object.look, object.kind])


## Verdadeiro se a condição depende da ficha de quem age.
func _is_about_character(condition: Dictionary) -> bool:
	if condition.has("any"):
		return condition.any.any(_is_about_character)
	if condition.has("not"):
		return _is_about_character(condition["not"])
	return _CHARACTER_CONDITIONS.any(func(kind: String) -> bool: return condition.has(kind))


func _check_npc(npc: Dictionary, path: String) -> void:
	_check_reference("dialogues", npc.dialogue, path)
	_check_race(npc.race, path)
	_check_class(npc["class"], path)
	for slot: String in npc.equipment:
		if not _check_item(npc.equipment[slot], path):
			continue
		if slot not in Equipment.list_slots(_find_item(npc.equipment[slot])):
			_report(path, "'%s' não serve em '%s'" % [npc.equipment[slot], slot])


func _check_dialogue(dialogue: Dictionary, path: String) -> void:
	_check_unique_ids(dialogue.nodes, path)
	if not dialogue.starts[-1]["if"].is_empty():
		_report(path, "o último começo não pode ter 'if', para sempre haver uma fala")

	var links: Dictionary[String, Array] = {}
	for node: Dictionary in dialogue.nodes:
		var node_path := "%s > %s" % [path, node.id]
		links[node.id] = _get_links(node)
		if node.options.is_empty():
			continue
		if not node.next.is_empty():
			_report(node_path, "use 'options' ou 'next', não os dois")
		var has_way_out := false
		for option: Dictionary in node.options:
			has_way_out = has_way_out or (option["if"].is_empty() and option.check == null)
			_check_payment(option, node_path)
			if option.check != null:
				_acted_checks[option.check.id] = true
				_check_reference("checks", option.check.id, node_path)
				if not option.next.is_empty():
					_report(node_path, "use 'check' ou 'next', não os dois")
		if not has_way_out:
			_report(
				node_path,
				"ao menos uma opção não pode ter 'if' nem 'check', para ninguém ficar preso"
			)

	var pending: Array = dialogue.starts.map(func(start: Dictionary) -> String: return start.node)
	var reached: Dictionary[String, bool] = {}
	while not pending.is_empty():
		var node_id: String = pending.pop_back()
		if reached.has(node_id):
			continue
		reached[node_id] = true
		if links.has(node_id):
			pending.append_array(links[node_id])
		else:
			_report(path, "não existe a fala '%s'" % node_id)
	for node_id in links:
		if not reached.has(node_id):
			_report(path, "nada leva à fala '%s'" % node_id)


## Falas para onde uma fala pode levar.
func _get_links(node: Dictionary) -> Array:
	var links: Array = node.options.map(func(option: Dictionary) -> String: return option.next)
	links.append(node.next)
	for option: Dictionary in node.options:
		if option.check != null:
			links.append_array([option.check.success, option.check.failure])
	return links.filter(func(node_id: String) -> bool: return not node_id.is_empty())


func _check_quest(quest: Dictionary, path: String) -> void:
	_check_unique_ids(quest.objectives, path)
	if not _started_quests.has(quest.id):
		_report(path, "nenhum efeito 'start_quest' inicia esta missão")
	if quest.requires.any(_is_about_character):
		_report(path, "'requires' não pode citar um personagem: a missão é do grupo")
	if _find_required_quests(quest.id).has(quest.id):
		_report(path, "'requires' depende da própria missão")
	if quest.objectives.all(func(objective: Dictionary) -> bool: return objective.optional):
		_report(path, "ao menos um objetivo deve ser obrigatório")

	var earlier: Array[String] = []
	for objective: Dictionary in quest.objectives:
		var objective_path := "%s > %s" % [path, objective.id]
		for previous: String in objective.after:
			# Exigir a ordem do arquivo impede que dois objetivos esperem um pelo outro.
			if previous not in earlier:
				_report(objective_path, "'after' deve citar um objetivo anterior, não '%s'" % previous)
		earlier.append(objective.id)
		var key := "%s/%s" % [quest.id, objective.id]
		if not objective.done_when.is_empty() and not objective.goal.is_empty():
			_report(objective_path, "use 'goal' ou 'done_when', não os dois")
		elif not objective.goal.is_empty():
			_check_goal(objective.goal, objective_path)
		elif objective.done_when.is_empty() and not _completed_objectives.has(key):
			_report(objective_path, "nada conclui este objetivo")
		if objective.hidden and not _revealed_objectives.has(key):
			_report(objective_path, "nenhum efeito 'reveal_objective' revela este objetivo")


## Lugares e estradas do mapa da região. Um mapa fica em um só lugar, para o grupo saber onde está.
func _check_region_map() -> void:
	var owners: Dictionary[String, String] = {}
	if _definition.region == null and not _definition.places.is_empty():
		_report("places", "falta 'region' em campaign.json, com o nome do mapa da região")
	for place_id: String in _definition.places:
		var place: Dictionary = _definition.places[place_id]
		var path := "places > %s" % place_id
		_check_region_point(place.at, path)
		if place.map.is_empty() != place.entry.is_empty():
			_report(path, "'map' e 'entry' vêm juntos: o grupo chega ao mapa por uma entrada")
		elif not place.map.is_empty():
			_check_place({"map": place.map, "entry": place.entry}, path)
		for map_id: String in ([place.map] if not place.map.is_empty() else []) + place.inside:
			if _check_reference("maps", map_id, path):
				if owners.has(map_id):
					_report(path, "o mapa '%s' já é do lugar '%s'" % [map_id, owners[map_id]])
				owners[map_id] = place_id
	var pairs: Dictionary[String, String] = {}
	var events: Dictionary[String, String] = {}
	for road_id: String in _definition.roads:
		var road: Dictionary = _definition.roads[road_id]
		var path := "roads > %s" % road_id
		for end: String in [road.from, road.to]:
			if not _definition.places.has(end):
				_report(path, "não existe o lugar '%s'" % end)
			elif _definition.places[end].map.is_empty():
				_report(path, "o lugar '%s' não tem 'map': não dá para chegar a ele" % end)
		if road.from == road.to:
			_report(path, "uma estrada liga dois lugares diferentes")
		var ends := [road.from, road.to]
		ends.sort()
		var pair := "/".join(ends)
		if pairs.has(pair):
			_report(path, "repete a estrada '%s'" % pairs[pair])
		pairs[pair] = road_id
		for point: Array in road.points:
			_check_region_point(point, path)
		# A história guarda o que já aconteceu pelo identificador, então ele vale para todas as estradas.
		for event: Dictionary in road.events:
			if events.has(event.id):
				_report(path, "o acontecimento '%s' já existe na estrada '%s'" % [event.id, events[event.id]])
			events[event.id] = road_id
	for quest_id: String in _definition.quests:
		for objective: Dictionary in _definition.quests[quest_id].objectives:
			if not objective.place.is_empty():
				_check_reference(
					"places", objective.place, "quests > %s > %s" % [quest_id, objective.id]
				)


func _check_region_point(point: Array, path: String) -> void:
	var size := CampaignSchema.REGION_SIZE
	if point[0] >= size.x or point[1] >= size.y:
		_report(path, "o ponto [%d, %d] fica fora do mapa da região, de %d por %d" % [
			point[0], point[1], size.x, size.y
		])


func _check_goal(goal: Dictionary, path: String) -> void:
	var kind: String = goal.keys()[0]
	var target: String = goal[kind]
	match kind:
		"talk", "return":
			_check_reference("npcs", target, path)
		"visit":
			_check_reference("maps", target, path)
		"find":
			if not _items.has(target):
				_report(path, "nenhuma recompensa entrega o item '%s'" % target)
		"decide":
			_check_decision(target, path)
		"overcome":
			_check_reference("encounters", target, path)
		"reach":
			_check_region(target, path)
		_:
			if not _check_object_exists(target, path):
				return
			var kinds := CampaignSchema.GOAL_OBJECT_KINDS[kind]
			if _object_kinds[target] not in kinds:
				_report(path, "'%s' precisa de um objeto do tipo %s, e '%s' é %s" % [
					kind, " ou ".join(PackedStringArray(kinds)), target, _object_kinds[target]
				])


## Missões de que esta depende, direta ou indiretamente.
func _find_required_quests(quest_id: String) -> Dictionary[String, bool]:
	var found: Dictionary[String, bool] = {}
	var pending: Array[String] = [quest_id]
	while not pending.is_empty():
		var quest: Dictionary = _definition.quests.get(pending.pop_back(), {})
		for required in _list_cited_quests(quest.get("requires", [])):
			if not found.has(required):
				found[required] = true
				pending.append(required)
	return found


func _list_cited_quests(conditions: Array) -> Array[String]:
	var quest_ids: Array[String] = []
	for condition: Dictionary in conditions:
		if condition.has("quest"):
			quest_ids.append(condition.quest)
		elif condition.has("objective"):
			quest_ids.append(condition.of)
		elif condition.has("any"):
			quest_ids.append_array(_list_cited_quests(condition.any))
		elif condition.has("not"):
			quest_ids.append_array(_list_cited_quests([condition["not"]]))
	return quest_ids


func _check_narration(narration: Dictionary, path: String) -> void:
	if narration.text.is_empty() and narration.effects.is_empty():
		_report(path, "precisa de 'text' ou de 'effects'")
	# Um efeito repetido poderia provocar a própria narração, sem fim.
	if narration.repeat and (narration.record or not narration.effects.is_empty()):
		_report(path, "com 'repeat', não pode ter 'effects' nem 'record'")
	if narration.repeat and narration.when.event.begins_with("narration_"):
		_report(path, "com 'repeat', não pode esperar outra narração")
	var pending: Array = narration.after.duplicate()
	var earlier: Dictionary[String, bool] = {}
	while not pending.is_empty():
		var previous: String = pending.pop_back()
		if earlier.has(previous) or not _check_reference("narrations", previous, path):
			continue
		earlier[previous] = true
		pending.append_array(_definition.narrations[previous].after)
	if earlier.has(narration.id):
		_report(path, "'after' depende da própria narração")
	_check_telling(narration, path)


## Como a narração aparece: a voz, a cena e o encerramento.
func _check_telling(narration: Dictionary, path: String) -> void:
	var is_cinematic: bool = not narration.shots.is_empty()
	if not narration.wait:
		for field: String in ["music", "then"]:
			if not narration[field].is_empty():
				_report(path, "'%s' só vale com 'wait' ou 'shots'" % field)
		if narration.closing != null:
			_report(path, "'closing' só vale com 'wait' ou 'shots'")
	if is_cinematic and narration.repeat:
		_report(path, "uma cena não pode ter 'repeat'")
	if not is_cinematic:
		_check_voice(narration.voice, narration.text, path)
	_check_sound("music", narration.music, path)
	for index: int in narration.shots.size():
		_check_shot(narration.shots[index], "%s > shots[%d]" % [path, index])
	if narration.closing != null:
		for consequence: Dictionary in narration.closing.consequences:
			if consequence["if"].any(_is_about_character):
				_report(path, "as condições de 'consequences' não podem citar um personagem")


func _check_shot(shot: Dictionary, path: String) -> void:
	if shot.image.is_empty() and shot.text.is_empty() and shot.title.is_empty() and shot.chapter.is_empty():
		_report(path, "precisa de 'image', 'text', 'title' ou 'chapter'")
	if not shot.chapter.is_empty():
		if not shot.title.is_empty():
			_report(path, "'chapter' já traz o título")
		if not _definition.chapters.any(func(chapter: Dictionary) -> bool: return chapter.id == shot.chapter):
			_report(path, "o capítulo '%s' não existe" % shot.chapter)
	elif shot.title.is_empty() and not shot.subtitle.is_empty():
		_report(path, "'subtitle' precisa de 'title'")
	_check_voice(shot.voice, shot.text, path)
	_check_sound("music", shot.music, path)
	_check_sound("sound", shot.sound, path)


## As legendas de uma gravação própria são o texto inteiro, dividido em partes.
func _check_voice(voice: Dictionary, text: String, path: String) -> void:
	if voice.subtitles.is_empty():
		return
	if voice.file.is_empty():
		_report(path, "'subtitles' só vale com 'file': a voz gerada já tem as marcas")
	var rest := text
	var previous := -1
	for subtitle: Dictionary in voice.subtitles:
		if subtitle.at <= previous:
			_report(path, "'subtitles' deve estar na ordem em que é dito")
		previous = subtitle.at
		if not rest.strip_edges().begins_with(subtitle.text):
			_report(path, "'subtitles' não segue o texto em '%s'" % subtitle.text)
			return
		rest = rest.strip_edges().substr(subtitle.text.length())
	if not rest.strip_edges().is_empty():
		_report(path, "'subtitles' não chega ao fim do texto")


func _check_check(check: Dictionary, path: String) -> void:
	if check.kind == "save":
		if check.attribute.is_empty():
			_report(path, "um teste de resistência precisa de 'attribute'")
		if not check.skill.is_empty() or not check.tool.is_empty():
			_report(path, "um teste de resistência não usa 'skill' nem 'tool'")
	else:
		if check.attribute.is_empty() and check.skill.is_empty():
			_report(path, "precisa de 'attribute' ou de 'skill'")
		if not check.skill.is_empty() and not check.tool.is_empty():
			_report(path, "use 'skill' ou 'tool', não os dois")
		if not check.against.is_empty():
			_report(path, "'against' só vale em um teste de resistência")
	if not check.attribute.is_empty():
		_check_attribute(check.attribute, path)
	if not check.skill.is_empty():
		_check_skill(check.skill, path)
	if not check.tool.is_empty() and not D20Test.TOOL_NAMES.has(check.tool):
		_report(path, "não existe a ferramenta '%s'" % check.tool)
	if not check.against.is_empty() and check.against not in D20Test.THREATS:
		_report(path, "'against' deve ser %s" % ", ".join(D20Test.THREATS))
	if check["if"].any(_is_about_character):
		_report(path, "'if' não pode citar um personagem; para isso, use 'only'")
	if check.who == "group" and check.retry == "each":
		_report(path, "em um teste em grupo, todos já tentam; 'retry' deve ser never ou always")
	var is_requested: bool = not check.when.is_empty() or _effect_checks.has(check.id)
	if check.who == "actor" and is_requested:
		_report(path, "o mestre não age por ninguém: com 'when' ou efeito, 'who' não é actor")
	if not is_requested and not _acted_checks.has(check.id):
		_report(path, "nada pede este teste")


func _check_encounter(encounter: Dictionary, path: String) -> void:
	_check_sound("music", encounter.music, path)
	_check_spot(encounter.map, encounter.spot, path)
	if encounter.when.is_empty() and not _started_encounters.has(encounter.id):
		_report(path, "nada começa este encontro; use 'when' ou o efeito 'start_encounter'")
	if (encounter["if"] + encounter.surprised_if).any(_is_about_character):
		_report(path, "as condições não podem citar um personagem: o grupo luta junto")
	if encounter.ambush and encounter.visible:
		_report(path, "uma emboscada precisa de 'visible': false")
	var groups: Array[String] = []
	for enemy: Dictionary in encounter.enemies:
		groups.append(enemy.group)
		if CreatureCatalog.find(enemy.creature) == null:
			_report(path, "não existe a criatura '%s'" % enemy.creature)
		if not enemy.spot.is_empty():
			_check_spot(encounter.map, enemy.spot, path)
		if not enemy.npc.is_empty():
			_check_fighting_npc(encounter, enemy, path)
	if encounter.goal != null and encounter.goal.has("defeat") and encounter.goal.defeat not in groups:
		_report(path, "nenhum inimigo é do grupo '%s'" % encounter.goal.defeat)
	for object: Dictionary in encounter.objects:
		if not _check_object_exists(object.object, path):
			continue
		var entities: Array = _definition.maps.get(encounter.map, {}).get("entities", [])
		if not entities.any(func(entity: Dictionary) -> bool: return entity.get("id") == object.object):
			_report(path, "o objeto '%s' não está no mapa da luta" % object.object)
	_check_enemy_count(encounter, path)


## Uma pessoa só: precisa estar no mapa da luta, e nunca em dobro.
func _check_fighting_npc(encounter: Dictionary, enemy: Dictionary, path: String) -> void:
	if not _check_reference("npcs", enemy.npc, path):
		return
	var entities: Array = _definition.maps.get(encounter.map, {}).get("entities", [])
	if not entities.any(func(entity: Dictionary) -> bool: return entity.get("npc") == enemy.npc):
		_report(path, "'%s' não está no mapa da luta" % enemy.npc)
	for amounts: Variant in [enemy.count, enemy.story, enemy.challenge]:
		if amounts != null and amounts.max() > 1:
			_report(path, "'%s' é uma pessoa só: no máximo 1 em cada quantidade" % enemy.npc)


## Em todo tamanho de grupo e dificuldade, alguém precisa estar lá desde o começo, sem passar do
## limite.
func _check_enemy_count(encounter: Dictionary, path: String) -> void:
	for difficulty in Difficulty.ALL:
		for heroes in range(1, CampaignSchema.PARTY_SIZES + 1):
			var enemies := EncounterPlan.list_enemies(encounter, heroes, difficulty)
			var context := "com %d no grupo, em %s" % [heroes, Difficulty.NAMES[difficulty]]
			if not enemies.any(func(enemy: Dictionary) -> bool: return enemy.round == 1):
				_report(path, "ninguém para enfrentar %s" % context)
			if enemies.size() > CampaignSchema.MAX_ENEMIES:
				_report(path, "mais de %d inimigos %s" % [CampaignSchema.MAX_ENEMIES, context])


## Confere condições, efeitos e padrões de evento, onde quer que estejam.
func _check_rules(value: Variant, path: String) -> void:
	if value is Array:
		for index: int in value.size():
			_check_rules(value[index], "%s[%d]" % [path, index])
	elif value is Dictionary:
		for field: String in value:
			var field_path := "%s > %s" % [path, field]
			if field in _CONDITION_FIELDS:
				for condition: Dictionary in value[field] if value[field] != null else []:
					_check_condition(condition, field_path)
			elif field in _EFFECT_FIELDS:
				for effect: Dictionary in value[field]:
					_check_effect(effect, field_path)
			elif field in _PATTERN_FIELDS:
				_check_pattern(value[field], field_path)
			elif field in _REWARD_FIELDS and value[field] != null:
				_check_reward(value[field], field_path)
			else:
				_check_rules(value[field], field_path)


func _check_condition(condition: Dictionary, path: String) -> void:
	if condition.has("flag"):
		_check_flag(condition.flag, path)
	elif condition.has("quest"):
		_check_reference("quests", condition.quest, path)
	elif condition.has("objective"):
		_check_objective(condition.of, condition.objective, path)
	elif condition.has("object"):
		_check_object_state(condition.object, condition["is"], path)
	elif condition.has("decision"):
		_check_choice(condition.decision, condition["is"], path)
	elif condition.has("race"):
		_check_race(condition.race, path)
	elif condition.has("class"):
		_check_class(condition["class"], path)
	elif condition.has("attribute"):
		_check_attribute(condition.attribute, path)
	elif condition.has("proficient"):
		if not D20Test.TOOL_NAMES.has(condition.proficient):
			_check_skill(condition.proficient, path)
	elif condition.has("passive"):
		_check_skill(condition.passive, path)
	elif condition.has("check"):
		_check_reference("checks", condition.check, path)
	elif condition.has("rested"):
		if not _rests.has(condition.rested):
			_report(path, "nada permite o descanso '%s'" % condition.rested)
	elif condition.has("time") or condition.has("day"):
		if _definition.clock == null and _definition.camps.is_empty() and _definition.inns.is_empty():
			_report(path, "o tempo nunca passa: a campanha não tem 'clock', 'camps' nem 'inns'")
	elif condition.has("encounter"):
		_check_reference("encounters", condition.encounter, path)
	elif condition.has("item"):
		if _check_item(condition.item, path) and _definition.items.has(condition.item):
			if not _items.has(condition.item) and not _is_sold(condition.item):
				_report(path, "nada entrega o item '%s'" % condition.item)
	elif condition.has("can_cast"):
		_check_spell(condition.can_cast, path)
	elif condition.has("any"):
		for inner: Dictionary in condition.any:
			_check_condition(inner, path)
	elif condition.has("not"):
		_check_condition(condition["not"], path)


func _check_effect(effect: Dictionary, path: String) -> void:
	if effect.has("clear_flag"):
		_check_flag(effect.clear_flag, path)
	elif effect.has("start_quest"):
		_check_reference("quests", effect.start_quest, path)
	elif effect.has("fail_quest"):
		_check_reference("quests", effect.fail_quest, path)
	elif effect.has("complete_objective"):
		_check_objective(effect.of, effect.complete_objective, path)
	elif effect.has("reveal_objective"):
		_check_objective(effect.of, effect.reveal_objective, path)
	elif effect.has("set_object"):
		_check_object_state(effect.set_object, effect.to, path)
	elif effect.has("music") and effect.music != CampaignSchema.SCENE_SOUND:
		_check_sound("music", effect.music, path)
	elif effect.has("ambience") and effect.ambience != CampaignSchema.SCENE_SOUND:
		_check_sound("ambience", effect.ambience, path)
	elif effect.has("sound"):
		_check_sound("sound", effect.sound, path)
	elif effect.has("travel"):
		_check_place(effect.travel, path)
	elif effect.has("check"):
		_check_reference("checks", effect.check, path)
	elif effect.has("start_encounter"):
		_check_reference("encounters", effect.start_encounter, path)
	elif effect.has("avoid_encounter"):
		_check_reference("encounters", effect.avoid_encounter, path)
	elif effect.has("open_shop"):
		_check_reference("shops", effect.open_shop, path)
	elif effect.has("restock"):
		_check_reference("shops", effect.restock, path)
	elif effect.has("open_inn"):
		_check_reference("inns", effect.open_inn, path)
	elif effect.has("take_item"):
		_check_item(effect.take_item, path)
	elif effect.has("pay"):
		# O caminho de uma resposta é `dialogues > nome > nodes[0] > options[0] > effects`.
		if "> options[" not in path:
			_report(path, "'pay' só vale em uma resposta de diálogo")
	elif effect.has("cast"):
		_check_spell(effect["cast"], path)
		if "> options[" not in path:
			_report(path, "'cast' só vale em uma resposta de diálogo")
	elif effect.has("reward"):
		_check_reward(effect.reward, path)


func _check_scene_sounds(options: Array, path: String) -> void:
	for option: Dictionary in options:
		for kind in CampaignSchema.SOUND_KINDS:
			_check_sound(kind, option[kind], "%s > sounds" % path)
		if option["if"].any(_is_about_character):
			_report(path, "as condições de 'sounds' não podem citar um personagem: todos ouvem juntos")


## `kind` é `sound`, `music` ou `ambience`. Vazio é nenhum.
func _check_sound(kind: String, id: String, path: String) -> void:
	if id.is_empty() or (kind != "sound" and id == AudioSchema.SILENCE):
		return
	var folder: String = {"sound": "sounds", "music": "playlists", "ambience": "ambiences"}[kind]
	if id not in AudioLibrary.get_ids(folder):
		_report(path, "'%s' não existe em data/audio/%s" % [id, folder])


func _check_reward(reward: Dictionary, path: String) -> void:
	for item: Dictionary in reward.items:
		_check_item(item.id, path)


func _is_sold(item_id: String) -> bool:
	return _definition.shops.values().any(func(shop: Dictionary) -> bool:
		return shop.stock.any(func(good: Dictionary) -> bool: return good.item == item_id)
	)


func _check_pattern(pattern: Dictionary, path: String) -> void:
	for field: String in pattern:
		match field:
			"campaign":
				if pattern.campaign != _definition.id:
					_report(path, "o evento é de outra campanha, '%s'" % pattern.campaign)
			"map":
				_check_reference("maps", pattern.map, path)
			"npc":
				_check_reference("npcs", pattern.npc, path)
			"dialogue":
				_check_reference("dialogues", pattern.dialogue, path)
			"quest":
				_check_reference("quests", pattern.quest, path)
			"flag":
				_check_flag(pattern.flag, path)
			"decision":
				_check_decision(pattern.decision, path)
			"choice":
				if pattern.has("decision"):
					_check_choice(pattern.decision, pattern.choice, path)
				else:
					_report(path, "'choice' precisa vir com 'decision'")
			"kind" when pattern.event in [GameEvent.REST_STARTED, GameEvent.HEROES_RESTED]:
				if pattern.kind not in Hero.RESTS:
					_report(path, "'kind' deve ser %s" % " ou ".join(Hero.RESTS))
			"kind":
				if not CampaignSchema.ENTITIES.has(pattern.kind):
					_report(path, "não existe o tipo de objeto '%s'" % pattern.kind)
			"object":
				_check_object_exists(pattern.object, path)
			"region":
				_check_region(pattern.region, path)
			"narration":
				_check_reference("narrations", pattern.narration, path)
			"check":
				_check_reference("checks", pattern.check, path)
			"encounter":
				_check_reference("encounters", pattern.encounter, path)
			"item":
				_check_item(pattern.item, path)
			"shop":
				_check_reference("shops", pattern.shop, path)
			"camp":
				_check_reference("camps", pattern.camp, path)
			"inn":
				_check_reference("inns", pattern.inn, path)
			"source":
				if pattern.event in _REST_EVENTS and not _rests.has(pattern.source):
					_report(path, "nada permite o descanso '%s'" % pattern.source)
			"night":
				_check_night(pattern, path)
			"spell":
				_check_spell(pattern.spell, path)
			"outcome":
				if pattern.outcome not in CampaignSchema.ENCOUNTER_OUTCOMES:
					_report(path, "'outcome' deve ser %s" % ", ".join(CampaignSchema.ENCOUNTER_OUTCOMES))
			"period":
				if pattern.period not in CampaignSchema.PERIODS:
					_report(path, "'period' deve ser %s" % ", ".join(CampaignSchema.PERIODS))
			"mood":
				if pattern.mood not in CampaignSchema.MOODS:
					_report(path, "não existe o clima '%s'" % pattern.mood)
			"state":
				if pattern.has("object"):
					_check_object_state(pattern.object, pattern.state, path)
				else:
					_report(path, "'state' precisa vir com 'object'")
	if pattern.has("objective"):
		if pattern.has("quest"):
			_check_objective(pattern.quest, pattern.objective, path)
		else:
			_report(path, "'objective' precisa vir com 'quest'")
	if pattern.has("entry"):
		if pattern.has("map"):
			_check_marker(pattern.map, "Entries", pattern.entry, "a entrada", path)
		else:
			_report(path, "'entry' precisa vir com 'map'")


func _check_night(pattern: Dictionary, path: String) -> void:
	var place: Variant = _definition.camps.get(pattern.get("source", ""))
	if place == null:
		place = _definition.inns.get(pattern.get("source", ""))
	if place == null:
		_report(path, "'night' precisa vir com 'source', um acampamento ou uma hospedagem")
	elif not place.nights.any(func(night: Dictionary) -> bool: return night.id == pattern.night):
		_report(path, "'%s' não tem a noite '%s'" % [pattern.source, pattern.night])


func _check_flag(flag: String, path: String) -> void:
	if not _set_flags.has(flag):
		_report(path, "nenhum efeito 'set_flag' cria a marca '%s'" % flag)


func _check_decision(decision: String, path: String) -> bool:
	if _choices.has(decision):
		return true
	_report(path, "nenhum efeito 'decide' toma a decisão '%s'" % decision)
	return false


func _check_choice(decision: String, choice: String, path: String) -> void:
	if _choices.has(decision) and choice in _choices[decision]:
		return
	_report(path, "nenhum efeito 'decide' escolhe '%s' em '%s'" % [choice, decision])


func _check_region(region_id: String, path: String) -> void:
	if _object_kinds.get(region_id) != "region":
		_report(path, "não existe a região '%s'" % region_id)


func _check_object_exists(object_id: String, path: String) -> bool:
	if CampaignSchema.OBJECT_STATES.has(_object_kinds.get(object_id, "")):
		return true
	_report(path, "não existe o objeto '%s'" % object_id)
	return false


func _check_object_state(object_id: String, state: String, path: String) -> void:
	if not _check_object_exists(object_id, path):
		return
	var states := CampaignSchema.OBJECT_STATES[_object_kinds[object_id]]
	if state not in states:
		_report(path, "o estado de '%s' deve ser %s, não '%s'" % [
			object_id, " ou ".join(PackedStringArray(states)), state
		])


func _check_objective(quest_id: String, objective_id: String, path: String) -> void:
	if not _check_reference("quests", quest_id, path):
		return
	var objectives: Array = _definition.quests[quest_id].objectives
	if not objectives.any(func(item: Dictionary) -> bool: return item.id == objective_id):
		_report(path, "a missão '%s' não tem o objetivo '%s'" % [quest_id, objective_id])


func _check_race(race_id: String, path: String) -> void:
	if CharacterCatalog.find_race(race_id) == null:
		_report(path, "não existe a raça '%s'" % race_id)


## Os itens da campanha se somam aos do jogo e não podem trocá-los.
func _check_items() -> void:
	var known := {}
	for item_id in ItemCatalog.get_ids():
		known[item_id] = true
	for item_id: String in _definition.items:
		if known.has(item_id):
			_report("items > %s" % item_id, "o jogo já tem um item com esse identificador")
		known[item_id] = true
	for problem in ItemCatalog.find_problems(_definition.items, known):
		problems.append("items > %s" % problem)


func _check_item(item_id: String, path: String) -> bool:
	var exists := _find_item(item_id) != null
	if not exists:
		_report(path, "não existe o item '%s'" % item_id)
	return exists


## Da campanha ou do jogo, ou `null` se não existir.
func _find_item(item_id: String) -> Item:
	if _definition.items.has(item_id):
		return Item.new(_definition.items[item_id])
	return ItemCatalog.find_common(item_id)


func _check_spell(spell_id: String, path: String) -> bool:
	var exists := SpellCatalog.find(spell_id) != null
	if not exists:
		_report(path, "não existe a magia '%s'" % spell_id)
	return exists


func _check_class(class_id: String, path: String) -> void:
	if CharacterCatalog.find_class(class_id) == null:
		_report(path, "não existe a classe '%s'" % class_id)


func _check_attribute(attribute: String, path: String) -> void:
	if attribute not in Attributes.ALL:
		_report(path, "não existe o atributo '%s'" % attribute)


func _check_skill(skill: String, path: String) -> void:
	if skill not in Skills.ALL:
		_report(path, "não existe a perícia '%s'" % skill)


func _check_place(place: Dictionary, path: String) -> void:
	if _check_reference("maps", place.map, path):
		_check_marker(place.map, "Entries", place.entry, "a entrada", path)


func _check_spot(map_id: String, spot: String, path: String) -> void:
	if _check_reference("maps", map_id, path):
		_check_marker(map_id, "Spots", spot, "o ponto", path)


## Confere se o cenário do mapa tem um marcador. Um mapa ou cenário inexistente já é
## relatado por outra conferência.
func _check_marker(
	map_id: String, group: String, marker: String, what: String, path: String
) -> void:
	if not _definition.maps.has(map_id):
		return
	var map: Dictionary = _definition.maps[map_id]
	var scene_name: String = map.scene
	var nodes: Dictionary = {}
	if not map.layout.is_empty():
		scene_name = map.layout
		var layouts: Dictionary = _definition.get("layouts", {})
		if layouts.has(map.layout):
			nodes = MapLayouts.list_nodes(layouts[map.layout])
	else:
		nodes = _get_scene_nodes(scene_name)
	if not nodes.is_empty() and not nodes.has("./%s/%s" % [group, marker]):
		_report(path, "o cenário '%s' não tem %s '%s'" % [scene_name, what, marker])


## Caminhos dos nós de um cenário, sem precisar abri-lo. Vazio se ele não existir.
func _get_scene_nodes(scene_name: String) -> Dictionary:
	if not _scene_nodes.has(scene_name):
		_scene_nodes[scene_name] = Campaign.list_scene_nodes(scene_name)
	return _scene_nodes[scene_name]


func _check_reference(collection: String, id: String, path: String) -> bool:
	if _definition[collection].has(id):
		return true
	_report(path, "não existe '%s' em %s" % [id, collection])
	return false


func _check_unique_ids(items: Array, path: String) -> void:
	var seen: Dictionary[String, bool] = {}
	for item: Dictionary in items:
		if seen.has(item.id):
			_report(path, "identificador repetido '%s'" % item.id)
		seen[item.id] = true


func _report(path: String, problem: String) -> void:
	problems.append("%s: %s." % [path, problem])
