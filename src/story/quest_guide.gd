class_name QuestGuide
extends RefCounted
## Para onde ir: o mapa de cada objetivo aberto, quem ou o que procurar nele e por qual saída seguir.
##
## Só aponta o que a missão já diz ao grupo. Nada escondido aparece: um objeto ou NPC que a
## história ainda não trouxe ao mapa não é marcado, e encontros e armadilhas só dão o lugar.

## Metas cujo alvo é um objeto do mapa.
const _OBJECT_GOALS: Array[String] = ["investigate", "open", "activate"]
const _TALK_GOALS: Array[String] = ["talk", "return"]

var _story: Story


func _init(story: Story) -> void:
	_story = story


## Missão acompanhada: a escolhida pelo grupo, se ainda estiver em andamento, ou a principal mais
## recente. Vazio sem nenhuma.
func get_tracked_quest() -> String:
	if _is_active(_story.tracked_quest):
		return _story.tracked_quest
	var active := _story.get_started_quests().filter(_is_active)
	var main := active.filter(
		func(quest_id: String) -> bool: return _story.campaign.find_quest(quest_id).is_main
	)
	if not main.is_empty():
		return main[-1]
	return "" if active.is_empty() else active[-1]


## Missões em andamento, na ordem em que começaram.
func list_active_quests() -> Array[String]:
	return _story.get_started_quests().filter(_is_active)


## Os objetivos abertos da missão acompanhada, os obrigatórios primeiro.
func list_objectives(quest_id := get_tracked_quest()) -> Array[Dictionary]:
	if quest_id.is_empty():
		return []
	var objectives := _story.get_open_objectives(quest_id)
	var required := objectives.filter(func(objective: Dictionary) -> bool: return not objective.optional)
	var optional := objectives.filter(func(objective: Dictionary) -> bool: return objective.optional)
	return required + optional


## Mapa onde o objetivo se cumpre, ou vazio se não dá para saber.
func find_map(objective: Dictionary) -> String:
	var kind: String = "" if objective.goal.is_empty() else objective.goal.keys()[0]
	var target: String = "" if kind.is_empty() else objective.goal[kind]
	var campaign := _story.campaign
	if kind in _OBJECT_GOALS and not campaign.find_object(target).is_empty():
		return campaign.get_object_map(target)
	if kind in _TALK_GOALS:
		var found := _find_npc_map(target)
		if not found.is_empty():
			return found
	if kind == "decide":
		var npc_id := _find_decider(target)
		var found := _find_npc_map(npc_id)
		if not found.is_empty():
			return found
	if kind == "visit" and campaign.maps.has(target):
		return target
	if kind == "reach" and campaign.has_entity(target):
		return campaign.get_object_map(target)
	if campaign.places.has(objective.place):
		return campaign.places[objective.place].map
	return ""


## Entidade a marcar no mapa atual para o objetivo: o objeto ou o NPC, como na lista do mapa. Vazio
## para encontros, regiões e o que não está à vista.
func find_mark(objective: Dictionary) -> Dictionary:
	var kind: String = "" if objective.goal.is_empty() else objective.goal.keys()[0]
	if kind.is_empty():
		return {}
	var target: String = objective.goal[kind]
	if kind == "decide":
		target = _find_decider(target)
		kind = "talk"
	if not _story.campaign.maps.has(_story.current_map):
		return {}
	for definition: Dictionary in _story.campaign.maps[_story.current_map].entities:
		if not _story.is_met(definition["if"]):
			continue
		if kind in _OBJECT_GOALS and definition.get("id", "") == target:
			return definition
		if kind in _TALK_GOALS and definition.kind == "npc" and definition.npc == target:
			return definition
	return {}


## Porta do mapa atual pela qual se chega mais depressa ao mapa, ou vazio se ele é o atual ou não há
## caminho conhecido a pé.
func find_exit(to_map: String) -> String:
	var from_map := _story.current_map
	if to_map.is_empty() or to_map == from_map or not _story.campaign.maps.has(to_map):
		return ""
	if not _story.campaign.maps.has(from_map):
		return ""
	var first_door: Dictionary[String, String] = {}
	var open: Array[String] = [from_map]
	var seen: Dictionary[String, bool] = {from_map: true}
	while not open.is_empty():
		var here: String = open.pop_front()
		for definition: Dictionary in _story.campaign.maps[here].entities:
			if definition.kind != "door" or definition.get("to") is not Dictionary:
				continue
			if here == from_map and not _story.is_met(definition["if"]):
				continue
			var next: String = definition.to.get("map", "")
			if next.is_empty() or seen.has(next) or not _story.campaign.maps.has(next):
				continue
			seen[next] = true
			first_door[next] = definition.id if here == from_map else first_door[here]
			if next == to_map:
				return first_door[next]
			open.append(next)
	return ""


## Nome do lugar e do mapa, como "Vilar das Eiras · Estalagem da Meia-Pipa".
func describe_map(map_id: String) -> String:
	if map_id.is_empty():
		return ""
	var map_name: String = _story.campaign.maps[map_id].name
	var place_id := _story.atlas.find_place_of(map_id)
	if place_id.is_empty():
		return map_name
	var place_name: String = _story.campaign.places[place_id].name
	return place_name if place_name == map_name else "%s · %s" % [place_name, map_name]


## Onde procurar o objetivo, numa frase curta: aqui, ou o lugar e a saída que leva até lá.
func describe_way(objective: Dictionary) -> String:
	var map_id := find_map(objective)
	if map_id.is_empty():
		return ""
	if map_id == _story.current_map:
		return "Aqui: %s" % describe_map(map_id)
	var text := "Onde: %s" % describe_map(map_id)
	var door := find_exit(map_id)
	if not door.is_empty():
		var definition := _find_entity(door)
		text += " · saída: %s" % definition.get("name", "")
	return text


## Nome de uma entidade do mapa atual, como o da porta.
func get_entity_name(entity_id: String) -> String:
	return _find_entity(entity_id).get("name", "")


## O lugar do mapa dito pelo mestre. O gerador de voz escreve igual: ver `tools/voice`.
static func speak_map(campaign: Campaign, map_id: String) -> String:
	var map_name: String = campaign.maps[map_id].name
	var place_name := map_name
	for place_id: String in campaign.places:
		var place: Dictionary = campaign.places[place_id]
		if place.map == map_id or map_id in place.inside:
			place_name = place.name
			break
	if place_name == map_name:
		return "Procurem em %s." % map_name
	return "Procurem em %s, em %s." % [map_name, place_name]


## A saída dita pelo mestre.
static func speak_exit(door_name: String) -> String:
	return "Sigam pela saída para %s." % door_name


func _find_entity(entity_id: String) -> Dictionary:
	if not _story.campaign.maps.has(_story.current_map):
		return {}
	for definition: Dictionary in _story.campaign.maps[_story.current_map].entities:
		if definition.get("id", "") == entity_id:
			return definition
	return {}


func _is_active(quest_id: String) -> bool:
	return (
		not quest_id.is_empty() and _story.campaign.find_quest(quest_id) != null
		and _story.get_quest_state(quest_id) == QuestLog.ACTIVE
	)


## Mapa onde o NPC está agora: o atual, se ele estiver aqui, ou o primeiro em que a história o põe.
func _find_npc_map(npc_id: String) -> String:
	if npc_id.is_empty():
		return ""
	var fallback := ""
	for map_id: String in _story.campaign.maps:
		for definition: Dictionary in _story.campaign.maps[map_id].entities:
			if definition.kind != "npc" or definition.npc != npc_id:
				continue
			if _story.is_met(definition["if"]):
				if map_id == _story.current_map:
					return map_id
				if fallback.is_empty():
					fallback = map_id
	return fallback


## NPC com quem a decisão é tomada: o dono da conversa que a registra.
func _find_decider(decision: String) -> String:
	var campaign := _story.campaign
	for npc_id: String in campaign.npcs:
		var dialogue := campaign.find_dialogue(campaign.npcs[npc_id].dialogue)
		if dialogue != null and _decides(dialogue, decision):
			return npc_id
	return ""


static func _decides(dialogue: Dialogue, decision: String) -> bool:
	for node: Dictionary in dialogue.list_nodes():
		for option: Dictionary in node.options:
			for effect: Dictionary in option.effects:
				if effect.get("decide", "") == decision:
					return true
		for effect: Dictionary in node.effects:
			if effect.get("decide", "") == decision:
				return true
	return false
