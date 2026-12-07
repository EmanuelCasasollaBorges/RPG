extends TestSuite

## Eventos recebidos por `_observe`, na ordem de chegada.
var _received: Array[GameEvent] = []


func test_event_reaches_every_observer() -> void:
	var others: Array[GameEvent] = []
	var other_observer := func(event: GameEvent) -> void: others.append(event)
	GameEvents.published.connect(other_observer)
	_observe(func() -> void:
		GameEvents.publish(GameEvent.MAP_ENTERED, {"map": "forest", "entry": "gate"})
	)
	GameEvents.published.disconnect(other_observer)

	check(_received.size() == 1 and others.size() == 1, "os dois observadores recebem")
	if _received.size() == 1:
		check(_received[0].type == GameEvent.MAP_ENTERED, "tipo")
		check(_received[0].data == {"map": "forest", "entry": "gate"}, "dados")


func test_nested_events_keep_the_order_for_everyone() -> void:
	# Conectado antes de `_observe`, reage ao primeiro evento publicando outros dois.
	var reaction := func(event: GameEvent) -> void:
		if event.type == GameEvent.QUEST_STARTED:
			GameEvents.publish(GameEvent.JOURNAL_ENTRY_ADDED, {"text": "nota"})
			GameEvents.publish(GameEvent.JOURNAL_REQUESTED)
	GameEvents.published.connect(reaction)
	_observe(func() -> void:
		GameEvents.publish(GameEvent.QUEST_STARTED, {"quest": "demo"})
		GameEvents.publish(GameEvent.QUEST_COMPLETED, {"quest": "demo"})
	)
	GameEvents.published.disconnect(reaction)

	var types := _received.map(func(event: GameEvent) -> String: return event.type)
	var expected := [
		GameEvent.QUEST_STARTED,
		GameEvent.JOURNAL_ENTRY_ADDED,
		GameEvent.JOURNAL_REQUESTED,
		GameEvent.QUEST_COMPLETED,
	]
	check(types == expected, "ordem: %s" % [types])


func test_invalid_events_are_explained() -> void:
	var map := {"map": "forest", "entry": "gate"}
	var reading := {"title": "Placa", "pages": ["Norte"], "kind": "sign", "player": 0}
	check(GameEvent.find_problem(GameEvent.MAP_ENTERED, map).is_empty(), "evento válido")
	check(GameEvent.find_problem(GameEvent.READING_REQUESTED, reading).is_empty(), "com lista")

	var cases: Dictionary[String, Array] = {
		"tipo inexistente": ["map_entred", map],
		"dado faltando": [GameEvent.MAP_ENTERED, {"map": "forest"}],
		"dado a mais": [GameEvent.MAP_ENTERED, map.merged({"extra": 1})],
		"dado de outro tipo": [GameEvent.MAP_ENTERED, {"map": 3, "entry": "gate"}],
		"nó dentro de lista": [
			GameEvent.READING_REQUESTED, reading.merged({"pages": [self]}, true)
		],
		"vetor dentro de dicionário": [
			GameEvent.READING_REQUESTED,
			reading.merged({"pages": [{"position": Vector2.ZERO}]}, true),
		],
	}
	for description in cases:
		var problem := GameEvent.find_problem(cases[description][0], cases[description][1])
		check(not problem.is_empty(), "%s deveria ser recusado" % description)


func test_invalid_event_is_not_delivered() -> void:
	expected_error_count += 1
	_observe(func() -> void:
		GameEvents.publish("map_entred", {})
		GameEvents.publish(GameEvent.JOURNAL_REQUESTED)
	)
	check(_received.size() == 1, "só o válido é entregue, e a central continua funcionando")


func test_event_data_cannot_change_after_publishing() -> void:
	var pages := ["Norte"]
	_observe(func() -> void:
		GameEvents.publish(
			GameEvent.READING_REQUESTED,
			{"title": "Placa", "pages": pages, "kind": "sign", "player": 0}
		)
	)
	pages.append("Sul")
	check(_received[0].data.pages == ["Norte"], "o evento guarda uma cópia")
	check(_received[0].data.is_read_only(), "dados somente leitura")
	check(_received[0].data.pages.is_read_only(), "inclusive as listas internas")


func test_event_matches_a_campaign_pattern() -> void:
	var event := GameEvent.new(GameEvent.OBJECT_USED, {
		"object": "chest", "kind": "chest", "map": "tavern", "player": 1
	})
	# Como uma campanha será lida de JSON, os padrões passam por ele.
	var cases: Dictionary[String, bool] = {
		'{"event": "object_used"}': true,
		'{"event": "object_used", "object": "chest", "map": "tavern"}': true,
		'{"event": "object_used", "player": 1}': true,
		'{"event": "object_used", "object": "sign"}': false,
		'{"event": "object_used", "npc": "rosa"}': false,
		'{"event": "object_used", "npc": null}': false,
		'{"event": "map_entered", "map": "tavern"}': false,
		'{"object": "chest"}': false,
		'{}': false,
	}
	for pattern in cases:
		check(event.matches(JSON.parse_string(pattern)) == cases[pattern], "padrão %s" % pattern)


func test_schema_is_consistent() -> void:
	var constants: Dictionary = (GameEvent as GDScript).get_script_constant_map()
	for constant_name: String in constants:
		var value: Variant = constants[constant_name]
		if value is String and not constant_name.begins_with("_"):
			check(GameEvent.SCHEMA.has(value), "%s está no SCHEMA" % constant_name)
			check(constant_name.to_lower() == value, "%s tem o nome do seu valor" % constant_name)
	for type in GameEvent.SCHEMA:
		check(constants.values().has(type), "%s tem uma constante" % type)
		check(not GameEvent.SCHEMA[type].has("event"), "%s não usa a chave dos padrões" % type)


## Executa a ação e guarda em `_received` os eventos publicados por ela.
func _observe(action: Callable) -> void:
	_received.clear()
	var observer := func(event: GameEvent) -> void: _received.append(event)
	GameEvents.published.connect(observer)
	action.call()
	GameEvents.published.disconnect(observer)
