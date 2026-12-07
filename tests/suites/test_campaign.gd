extends TestSuite

const _DEMO_DIRECTORY := "res://campaigns/missing_villager"

## Problemas da última leitura feita por `_load`.
var _problems: Array[String] = []


func _exit_tree() -> void:
	CampaignFixture.clear()


func test_demo_campaign_loads() -> void:
	var loader := CampaignLoader.new()
	var campaign := loader.load_from(_DEMO_DIRECTORY)
	check(campaign != null, "sem problemas: %s" % [loader.problems])
	if campaign == null:
		return
	check(campaign.id == "missing_villager" and campaign.name == "O sumiço de Téo", "nome")
	check(not campaign.description.is_empty() and campaign.version == "0.1.0", "descrição e versão")
	check(campaign.chapters[0].quests == ["missing_teo"], "missões do capítulo")
	check(campaign.maps.village.entities.size() == 5, "objetos do mapa")
	check(campaign.npcs.ivo.name == "Guarda Ivo", "NPC")
	check(campaign.find_dialogue("helena").find_node("waiting").options.size() == 2, "diálogo")
	check(campaign.find_quest("missing_teo").find_objective("read_notice").optional, "missão")
	check(campaign.encounters.gate_wolves.enemies == [{"name": "Lobo", "count": 2}], "encontro")
	check(campaign.narrations.opening.wait, "narração")


func test_external_campaign_gets_default_values() -> void:
	var campaign := _load(CampaignFixture.create_files())
	check(campaign != null, "lida de user://: %s" % [_problems])
	if campaign == null:
		return
	check(campaign.find_quest("rescue").on_complete.is_empty(), "lista omitida fica vazia")
	check(campaign.find_quest("rescue").find_objective("look").done_when.map == "village", "padrão")
	check(campaign.narrations.opening.repeat == false, "repetição omitida é falsa")
	check(campaign.maps.village.entities[1].locked == null, "tranca omitida é nula")
	check(campaign.maps.village.entities[1].empty_text == "Está vazio.", "texto padrão")
	check(campaign.find_dialogue("nobody") == null, "diálogo inexistente")
	check(campaign.find_quest("nobody") == null, "missão inexistente")
	check(campaign.find_quest("rescue").find_objective("nobody").is_empty(), "objetivo inexistente")


func test_optional_collections_can_be_absent() -> void:
	var files := CampaignFixture.create_files()
	files.erase("encounters/wolves.json")
	files.erase("narrations/all.json")
	var campaign := _load(files)
	check(campaign != null and campaign.encounters.is_empty(), "sem encontros: %s" % [_problems])


func test_definition_is_read_only() -> void:
	var campaign := _load(CampaignFixture.create_files())
	var quest := campaign.find_quest("rescue")
	for part: Variant in [
		campaign.start, campaign.chapters, campaign.chapters[0], campaign.maps, campaign.npcs,
		campaign.maps.village.entities[0], campaign.encounters, campaign.narrations,
		quest.objectives, quest.objectives[0], quest.on_complete,
		campaign.find_dialogue("ana").starts, campaign.find_dialogue("ana").find_node("hello"),
	]:
		check(part.is_read_only(), "somente leitura: %s" % [part])


func test_narration_pattern_recognizes_published_event() -> void:
	var campaign := _load(CampaignFixture.create_files())
	var received: Array[GameEvent] = []
	var observer := func(event: GameEvent) -> void: received.append(event)
	GameEvents.published.connect(observer)
	GameEvents.publish(GameEvent.ADVENTURE_STARTED, {"campaign": campaign.id})
	GameEvents.publish(GameEvent.ADVENTURE_STARTED, {"campaign": "other"})
	GameEvents.publish(GameEvent.OBJECT_USED, {
		"object": "box", "kind": "chest", "map": "village", "player": 1
	})
	GameEvents.published.disconnect(observer)

	var opening: Dictionary = campaign.narrations.opening.when
	var matches := received.map(func(event: GameEvent) -> bool: return event.matches(opening))
	check(matches == [true, false, false], "só o início desta campanha: %s" % [matches])
	# O número do jogador vem do JSON como decimal e precisa valer como inteiro.
	check(received[2].matches(campaign.narrations.box.when), "padrão com número")


func test_unreadable_files_are_reported() -> void:
	var loader := CampaignLoader.new()
	check(loader.load_from("user://tests/nothing_here") == null, "pasta inexistente")
	check(loader.problems.size() == 1, "um problema: %s" % [loader.problems])

	var cases: Dictionary[String, Array] = {
		"sem arquivo principal": ["campaign.json", null, "não foi possível abrir"],
		"principal vazio": ["campaign.json", "", "JSON inválido"],
		"principal nulo": ["campaign.json", "null", "não tem conteúdo"],
		"principal com lista": ["campaign.json", "[]", "deve ser um objeto"],
		"JSON cortado": ["quests/rescue.json", "{\"id\": \"rescue\",\n\"name\": ", "linha 2"],
		"aninhado demais": [
			"quests/rescue.json", "[".repeat(200) + "]".repeat(200), "um dentro do outro"
		],
		"arquivo enorme": ["quests/rescue.json", " ".repeat(1024 * 1024 + 1), "grande demais"],
		"elemento que não é objeto": ["npcs/ana.json", "[3]", "npcs/ana.json[0]: deve ser"],
	}
	for description in cases:
		var files := CampaignFixture.create_files()
		files[cases[description][0]] = cases[description][1]
		_expect_problem(files, cases[description][2], description)


func test_malformed_content_is_reported() -> void:
	# Arquivo, caminho até o campo, novo valor (`null` apaga o campo) e problema esperado.
	var cases: Array[Array] = [
		["campaign.json", ["format"], 2, "o formato 2"],
		["campaign.json", ["format"], "1", "format: deve ser um número"],
		["campaign.json", ["id"], null, "falta o campo 'id'"],
		["campaign.json", ["name"], null, "falta o campo 'name'"],
		["campaign.json", ["description"], "  ", "description: deve ser um texto"],
		["campaign.json", ["version"], "1.0", "version: deve ser uma versão"],
		["campaign.json", ["chapters"], null, "falta o campo 'chapters'"],
		["campaign.json", ["chapters"], [], "chapters: precisa de ao menos um item"],
		["campaign.json", ["autor"], "Ana", "campo desconhecido 'autor'"],
		["maps/village.json", ["scene"], "../village", "scene: deve ter só letras"],
		["maps/village.json", ["id"], "village\n", "id: deve ter só letras"],
		["maps/village.json", ["entities", 0, "kind"], "dragon", "'kind' deve ser"],
		["maps/village.json", ["entities", 1, "pages"], "x", "pages: deve ser uma lista"],
		["npcs/ana.json", ["name"], "A".repeat(41), "tem 41 letras"],
		["dialogues/ana.json", ["nodes", 0, "options", 0, "text"], "A".repeat(91), "tem 91 letras"],
		["dialogues/ana.json", ["nodes", 0, "options", 0, "text"], "A\nB", "quebra de linha"],
		["npcs/ana.json", ["name"], "Ana\nBia", "quebra de linha"],
		["dialogues/ana.json", ["nodes", 0, "options"], [1, 2, 3, 4, 5, 6], "o máximo é 5"],
		["npcs/ana.json", ["appearance", "skin"], 99, "skin: não é uma escolha"],
		["npcs/ana.json", ["appearance", "wings"], 1, "'wings' não é"],
		["dialogues/ana.json", ["starts", 0, "if"], [{}], "exatamente um destes campos"],
		["dialogues/ana.json", ["starts", 0, "if"], [{"flag": "a", "race": "elf"}], "exatamente um"],
		["dialogues/ana.json", ["starts", 0, "if", 0, "is"], "done", "is: deve ser inactive"],
		["dialogues/ana.json", ["nodes", 0, "options", 0, "effects", 0], {"explode": 1}, "exatamente"],
		["quests/rescue.json", ["objectives", 0, "optional"], "sim", "deve ser true ou false"],
		["quests/rescue.json", ["objectives", 0, "done_when", "event"], "x", "deve ser um fato"],
		[
			"quests/rescue.json", ["objectives", 0, "done_when", "event"], "travel_requested",
			"deve ser um fato",
		],
		["quests/rescue.json", ["objectives", 0, "done_when", "npc"], "ana", "não tem o dado 'npc'"],
		["quests/rescue.json", ["objectives", 0, "done_when", "map"], 3, "deveria ser String"],
		["encounters/wolves.json", ["enemies", 0, "count"], 0, "count: deve ser um número"],
		["encounters/wolves.json", ["enemies", 0, "count"], 1.5, "count: deve ser um número"],
		["encounters/wolves.json", ["enemies", 0, "count"], 1e300, "count: deve ser um número"],
	]
	_check_changes(cases)


func test_duplicate_ids_are_reported() -> void:
	for path: String in CampaignFixture.create_files():
		if path != "campaign.json":
			var files := CampaignFixture.create_files()
			files[path.get_base_dir() + "/copy.json"] = files[path]
			_expect_problem(files, "repetido; já foi usado em", "cópia de %s" % path)

	var cases: Array[Array] = [
		["campaign.json", ["chapters"], "+0", "chapters: identificador repetido 'one'"],
		["maps/village.json", ["entities"], "+1", "identificador de objeto repetido 'box'"],
		["dialogues/ana.json", ["nodes"], "+0", "ana: identificador repetido 'hello'"],
		["quests/rescue.json", ["objectives"], "+0", "rescue: identificador repetido 'look'"],
	]
	_check_changes(cases)


func test_broken_references_are_reported() -> void:
	var when := ["objectives", 0, "done_when"]
	var start_condition := ["starts", 0, "if", 0]
	var effect := ["nodes", 0, "options", 0, "effects", 0]
	var cases: Array[Array] = [
		["campaign.json", ["start", "map"], "moon", "start: não existe 'moon' em maps"],
		["campaign.json", ["start", "entry"], "moon", "não tem a entrada 'moon'"],
		["campaign.json", ["chapters", 0, "quests"], ["rescue", "x"], "não existe 'x' em quests"],
		["campaign.json", ["chapters", 0, "quests"], ["rescue", "rescue"], "já está em 'one'"],
		["maps/village.json", ["scene"], "moon", "não existe o cenário 'moon'"],
		["maps/village.json", ["entities", 0, "npc"], "bob", "não existe 'bob' em npcs"],
		["maps/village.json", ["entities", 0, "spot"], "moon", "não tem o ponto 'moon'"],
		["maps/village.json", ["entities", 0, "if"], [{"not": {"race": "elf"}}], "o grupo chega"],
		["maps/village.json", ["entities", 2, "to", "entry"], "moon", "não tem a entrada 'moon'"],
		[
			"maps/village.json", ["entities", 2],
			{"kind": "door", "spot": "forest_gate", "id": "gate", "name": "Portão"},
			"precisa de 'locked'",
		],
		["npcs/ana.json", ["race"], "orc", "não existe a raça 'orc'"],
		["npcs/ana.json", ["class"], "bard", "não existe a classe 'bard'"],
		["npcs/ana.json", ["dialogue"], "bob", "não existe 'bob' em dialogues"],
		["dialogues/ana.json", ["nodes", 0, "options", 0, "next"], "x", "não existe a fala 'x'"],
		["dialogues/ana.json", ["nodes", 1, "id"], "lost", "nada leva à fala 'lost'"],
		["dialogues/ana.json", ["nodes", 0, "next"], "bye", "'options' ou 'next'"],
		[
			"dialogues/ana.json", ["nodes", 0, "options"],
			[{"text": "Sim.", "if": [{"race": "elf"}]}], "ficar preso",
		],
		["dialogues/ana.json", ["starts", 1, "if"], [{"race": "elf"}], "o último começo"],
		["dialogues/ana.json", start_condition, {"quest": "x", "is": "active"}, "'x' em quests"],
		["dialogues/ana.json", start_condition, {"flag": "ghost"}, "cria a marca 'ghost'"],
		["dialogues/ana.json", start_condition, {"not": {"class": "bard"}}, "classe 'bard'"],
		["dialogues/ana.json", start_condition, {"any": [{"race": "orc"}]}, "raça 'orc'"],
		["dialogues/ana.json", start_condition, {"attribute": "luck", "min": 1}, "atributo 'luck'"],
		[
			"dialogues/ana.json", start_condition, {"objective": "x", "of": "rescue"},
			"não tem o objetivo 'x'",
		],
		["dialogues/ana.json", effect, {"clear_flag": "ghost"}, "cria a marca 'ghost'"],
		["dialogues/ana.json", effect, {"fail_quest": "x"}, "não existe 'x' em quests"],
		["dialogues/ana.json", effect, {"travel": {"map": "x", "entry": "start"}}, "'x' em maps"],
		["dialogues/ana.json", effect, {"journal": "Nada."}, "nenhum efeito 'start_quest'"],
		["quests/rescue.json", ["objectives", 0, "optional"], true, "deve ser obrigatório"],
		["quests/rescue.json", ["objectives", 0, "after"], ["look"], "citar um objetivo anterior"],
		["quests/rescue.json", when, null, "nada conclui este objetivo"],
		["quests/rescue.json", when + ["map"], "moon", "não existe 'moon' em maps"],
		["quests/rescue.json", when + ["entry"], "moon", "não tem a entrada 'moon'"],
		["quests/rescue.json", when, {"event": "map_entered", "entry": "start"}, "vir com 'map'"],
		["quests/rescue.json", when, {"event": "object_used", "object": "x"}, "o objeto 'x'"],
		["quests/rescue.json", when, {"event": "object_used", "kind": "x"}, "tipo de objeto 'x'"],
		["encounters/wolves.json", ["map"], "moon", "não existe 'moon' em maps"],
		["encounters/wolves.json", ["spot"], "moon", "não tem o ponto 'moon'"],
		["narrations/all.json", [0, "when", "campaign"], "other", "de outra campanha, 'other'"],
	]
	_check_changes(cases)

	var files := CampaignFixture.create_files()
	files["quests/lost.json"] = files["quests/rescue.json"].duplicate(true)
	files["quests/lost.json"].id = "lost"
	_expect_problem(files, "não está em nenhum capítulo", "missão fora dos capítulos")


func test_all_problems_are_listed_at_once() -> void:
	var files := CampaignFixture.create_files()
	files["npcs/ana.json"].erase("name")
	files["quests/rescue.json"].erase("description")
	files["maps/village.json"].scene = 3
	check(_load(files) == null and _problems.size() == 3, "três problemas: %s" % [_problems])


## Troca cada valor da campanha por outros de todos os tipos. Seja qual for o resultado, a
## leitura não pode causar erros de script, que o executor dos testes conta como falha.
func test_any_wrong_type_is_handled() -> void:
	var village: PackedScene = load("res://src/world/maps/village.tscn")
	var accepted_count := 0
	var load_count := 0
	var original := CampaignFixture.create_files()
	_load(original)
	for path: String in original:
		for field_path: Array in _list_paths(original[path]):
			for value: Variant in [null, true, -1, 2.5, "x", [], {}, [null], [[]], {"a": {}}]:
				var content: Variant = original[path].duplicate(true)
				_set_value(content, field_path, value, false)
				CampaignFixture.write(path, content)
				var loader := CampaignLoader.new()
				var campaign := loader.load_from(CampaignFixture.DIRECTORY)
				load_count += 1
				check((campaign == null) != loader.problems.is_empty(), "campanha ou problemas")
				accepted_count += int(campaign != null)
		CampaignFixture.write(path, original[path])
	check(load_count > 500 and accepted_count < load_count / 4.0, "a maioria é recusada")
	check(village != null, "cenário mantido em memória durante o teste")


func test_map_markers_are_on_free_ground() -> void:
	var map: GameMap = load("res://src/world/maps/village.tscn").instantiate()
	add_child(map)
	await wait_physics(2)
	var markers := map.get_node("Spots").get_children()
	for entry in map.get_node("Entries").get_children():
		check(entry.get_child_count() == PlayerRoster.get_slots().size(), "uma posição por jogador")
		markers.append_array(entry.get_children())
	for marker: Marker2D in markers:
		var query := PhysicsPointQueryParameters2D.new()
		query.position = marker.global_position
		query.collision_mask = 1
		var hits := map.get_world_2d().direct_space_state.intersect_point(query)
		check(hits.is_empty(), "%s está livre" % marker.name)
		check(map.get_bounds().has_point(Vector2i(marker.global_position)), "%s no mapa" % marker.name)
	map.free()


## Aplica cada alteração a uma campanha correta e confere o problema relatado.
func _check_changes(cases: Array[Array]) -> void:
	for case in cases:
		var files := CampaignFixture.create_files()
		_set_value(files[case[0]], case[1], case[2], true)
		_expect_problem(files, case[3], "%s %s = %s" % [case[0], case[1], case[2]])


func _expect_problem(files: Dictionary, expected: String, description: String) -> void:
	var is_rejected := _load(files) == null
	var is_explained := _problems.any(
		func(problem: String) -> bool: return problem.contains(expected)
	)
	check(is_rejected and is_explained, "%s → %s; veio %s" % [description, expected, _problems])


## Altera um valor interno. Com `is_shorthand`, `null` apaga o campo e "+N" repete o item N
## da lista.
func _set_value(content: Variant, path: Array, value: Variant, is_shorthand: bool) -> void:
	var parent: Variant = content
	for key: Variant in path.slice(0, -1):
		parent = parent[key]
	if is_shorthand and value == null:
		parent.erase(path[-1])
	elif is_shorthand and value is String and value.begins_with("+"):
		parent[path[-1]].append(parent[path[-1]][value.to_int()])
	else:
		parent[path[-1]] = value


## Caminhos de todos os valores dentro de um conteúdo.
func _list_paths(content: Variant) -> Array[Array]:
	var paths: Array[Array] = []
	if content is Array or content is Dictionary:
		for key: Variant in (content if content is Dictionary else range(content.size())):
			paths.append([key])
			for inner in _list_paths(content[key]):
				paths.append([key] + inner)
	return paths


## Grava os arquivos em uma pasta limpa e lê a campanha.
func _load(files: Dictionary) -> Campaign:
	CampaignFixture.save(files)
	var loader := CampaignLoader.new()
	var campaign := loader.load_from(CampaignFixture.DIRECTORY)
	_problems = loader.problems
	return campaign
