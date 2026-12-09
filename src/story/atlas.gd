class_name Atlas
extends RefCounted
## O mapa da região na partida: que lugares e estradas o grupo conhece, onde ele está e por onde
## viajar. Guarda os lugares visitados e o que já aconteceu nas estradas.
##
## Nada aparece antes da hora: um lugar sem `known_if` só surge depois de visitado, e uma estrada,
## quando os dois lados forem conhecidos.

var _story: Story
var _visited: Dictionary[String, bool] = {}
## Acontecimentos de estrada que já aconteceram. Cada um acontece uma vez só.
var _happened: Dictionary[String, bool] = {}
## Vezes que cada estrada foi percorrida, para cada viagem rolar os próprios dados.
var _trips: Dictionary[String, int] = {}


func _init(story: Story) -> void:
	_story = story


func has_region() -> bool:
	return _story.campaign.region != null and not _story.campaign.places.is_empty()


## Lugar onde fica o mapa, por `map` ou `inside`, ou vazio.
func find_place_of(map_id: String) -> String:
	for place_id: String in _story.campaign.places:
		var place: Dictionary = _story.campaign.places[place_id]
		if place.map == map_id or map_id in place.inside:
			return place_id
	return ""


func get_current_place() -> String:
	return find_place_of(_story.current_map)


## O grupo chegou a um mapa. O lugar dele passa a ser conhecido.
func note_map(map_id: String) -> void:
	var place_id := find_place_of(map_id)
	if not place_id.is_empty():
		_visited[place_id] = true


func is_visited(place_id: String) -> bool:
	return _visited.has(place_id)


func is_known(place_id: String) -> bool:
	if _visited.has(place_id):
		return true
	var place: Dictionary = _story.campaign.places[place_id]
	return place.known_if != null and _story.is_met(place.known_if)


func list_known_places() -> Array[String]:
	var known: Array[String] = []
	for place_id: String in _story.campaign.places:
		if is_known(place_id):
			known.append(place_id)
	return known


func is_road_known(road_id: String) -> bool:
	var road: Dictionary = _story.campaign.roads[road_id]
	return is_known(road.from) and is_known(road.to) and _story.is_met(road.known_if)


func list_known_roads() -> Array[String]:
	var known: Array[String] = []
	for road_id: String in _story.campaign.roads:
		if is_road_known(road_id):
			known.append(road_id)
	return known


## Caminho mais curto, em horas, pelas estradas conhecidas: `roads`, `places` (sem o de partida) e
## `hours`. Vazio, se não houver.
func find_route(from_place: String, to_place: String) -> Dictionary:
	if from_place == to_place or from_place.is_empty():
		return {}
	var hours: Dictionary[String, int] = {from_place: 0}
	var came_by: Dictionary[String, String] = {}
	var open: Array[String] = [from_place]
	var roads := list_known_roads()
	while not open.is_empty():
		open.sort_custom(func(a: String, b: String) -> bool: return hours[a] < hours[b])
		var here: String = open.pop_front()
		if here == to_place:
			break
		for road_id in roads:
			var road: Dictionary = _story.campaign.roads[road_id]
			var next := ""
			if road.from == here:
				next = road.to
			elif road.to == here:
				next = road.from
			if next.is_empty():
				continue
			var total: int = hours[here] + road.hours
			if not hours.has(next) or total < hours[next]:
				hours[next] = total
				came_by[next] = road_id
				if next not in open:
					open.append(next)
	if not came_by.has(to_place):
		return {}
	var route_roads: Array[String] = []
	var route_places: Array[String] = []
	var place := to_place
	while place != from_place:
		var road: Dictionary = _story.campaign.roads[came_by[place]]
		route_roads.push_front(road.id)
		route_places.push_front(place)
		place = road.from if road.to == place else road.to
	return {"roads": route_roads, "places": route_places, "hours": hours[to_place]}


## Explica por que o grupo não pode viajar até o lugar agora, ou retorna vazio.
func find_travel_problem(place_id: String) -> String:
	if not has_region() or not _story.campaign.places.has(place_id) or not is_known(place_id):
		return "O grupo não conhece esse lugar."
	var place: Dictionary = _story.campaign.places[place_id]
	if place.map.is_empty():
		return "Não há como chegar até lá."
	if not _story.get_current_encounter().is_empty():
		return "Não no meio de uma luta."
	var here := get_current_place()
	if here.is_empty():
		return "Daqui não se chega a nenhuma estrada."
	if here == place_id:
		return "O grupo já está aqui."
	var current: Dictionary = _story.campaign.places[here]
	if _story.current_map != current.map:
		return "Para viajar, saiam primeiro para %s." % current.name
	if find_route(here, place_id).is_empty():
		return "Nenhuma estrada conhecida leva até lá."
	return ""


## Viaja pelo caminho mais curto: passa as horas de cada estrada, e no caminho pode acontecer uma
## coisa, no máximo. Se ela levar o grupo a outro mapa, a viagem para ali. Retorna `arrived`, `hours`
## e `event`, o acontecimento ou vazio. A viagem precisa ser possível.
func travel(place_id: String) -> Dictionary:
	assert(find_travel_problem(place_id).is_empty(), find_travel_problem(place_id))
	var here := get_current_place()
	var route := find_route(here, place_id)
	GameEvents.publish(GameEvent.JOURNEY_STARTED, {
		"from": here, "to": place_id, "hours": route.hours
	})
	var hours := 0
	var happened := ""
	for road_id: String in route.roads:
		var road: Dictionary = _story.campaign.roads[road_id]
		_trips[road_id] = _trips.get(road_id, 0) + 1
		_story.pass_time(road.hours * 60)
		hours += road.hours
		if not happened.is_empty():
			continue
		var event := _pick_event(road)
		if event.is_empty():
			continue
		happened = event.id
		_happened[event.id] = true
		GameEvents.publish(GameEvent.ROAD_EVENT_HAPPENED, {"road": road_id, "road_event": event.id})
		_story.apply(event.effects)
		if event.effects.any(func(effect: Dictionary) -> bool: return effect.has("travel")):
			return {"arrived": false, "hours": hours, "event": happened}
	var place: Dictionary = _story.campaign.places[place_id]
	GameEvents.publish(GameEvent.TRAVEL_REQUESTED, {"map": place.map, "entry": place.entry})
	return {"arrived": true, "hours": hours, "event": happened}


func has_happened(event_id: String) -> bool:
	return _happened.has(event_id)


## Primeiro acontecimento da estrada que ainda não aconteceu, cabe agora e passa no dado.
func _pick_event(road: Dictionary) -> Dictionary:
	for event: Dictionary in road.events:
		if _happened.has(event.id) or not _story.is_met(event["if"]):
			continue
		if event.chance >= 100:
			return event
		var request := DiceRequest.new(
			"road/%s/%d" % [event.id, _trips[road.id]], DiceExpression.parse("1d100"), ""
		)
		request.purpose = road.name
		if _story.dice.roll(request).total <= event.chance:
			return event
	return {}


func to_dict() -> Dictionary:
	return {"visited": _visited.duplicate(), "happened": _happened.duplicate(), "trips": _trips.duplicate()}


## Ignora o que a campanha não tem mais, de uma versão anterior.
func load_dict(data: Dictionary) -> void:
	_visited.clear()
	_happened.clear()
	_trips.clear()
	for place_id: String in data.get("visited", {}):
		if _story.campaign.places.has(place_id):
			_visited[place_id] = true
	for event_id: String in data.get("happened", {}):
		_happened[event_id] = true
	for road_id: String in data.get("trips", {}):
		if _story.campaign.roads.has(road_id):
			_trips[road_id] = int(data.trips[road_id])
