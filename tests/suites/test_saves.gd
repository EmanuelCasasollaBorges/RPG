extends TestSuite
## Arquivos das aventuras: gravação, cópias, danos, formatos e comparação com a campanha.

const _PATH := "user://tests/saves/file.save"

var _story: Story


func _exit_tree() -> void:
	_drop_story()


func test_safe_file_keeps_the_previous_version() -> void:
	check(SafeFile.read(_PATH).state == SafeFile.State.MISSING, "não existe")
	for text: String in ["um", "dois", "três"]:
		check(SafeFile.write(_PATH, text) == OK, "grava")
	check(_read() == [SafeFile.State.GOOD, "três"], "vale o último")
	check(not FileAccess.file_exists(_PATH + SafeFile.TEMPORARY), "sem sobras")
	_damage(_PATH)
	check(_read() == [SafeFile.State.RECOVERED, "dois"], "a cópia é o anterior")
	DirAccess.remove_absolute(_PATH)
	check(_read() == [SafeFile.State.RECOVERED, "dois"], "também se ele sumir")
	_damage(_PATH + SafeFile.BACKUP)
	check(_read()[0] == SafeFile.State.DAMAGED, "nada inteiro")


func test_damaged_file_is_kept_aside() -> void:
	SafeFile.write(_PATH, "um")
	SafeFile.write(_PATH, "dois")
	_damage(_PATH)
	var damaged := FileAccess.get_file_as_bytes(_PATH)
	check(SafeFile.write(_PATH, "três") == OK, "grava mesmo assim")
	check(_read() == [SafeFile.State.GOOD, "três"], "o novo")
	check(FileAccess.get_file_as_bytes(_PATH + ".damaged1") == damaged, "o danificado continua")
	_damage(_PATH)
	check(_read() == [SafeFile.State.RECOVERED, "um"], "e a cópia boa não foi trocada por ele")
	SafeFile.write(_PATH, "quatro")
	check(FileAccess.file_exists(_PATH + ".damaged2"), "cada um com o seu nome")


## A energia pode cair em qualquer passo da gravação.
func test_interrupted_writes_lose_nothing() -> void:
	SafeFile.write(_PATH, "um")
	SafeFile.write(_PATH, "dois")
	# No meio do arquivo temporário.
	_store(_PATH + SafeFile.TEMPORARY, FileAccess.get_file_as_bytes(_PATH).slice(0, 40))
	check(_read() == [SafeFile.State.GOOD, "dois"], "um pedaço não conta")
	# Com o temporário completo, antes das trocas.
	SafeFile.write("user://tests/saves/other.save", "três")
	var complete := FileAccess.get_file_as_bytes("user://tests/saves/other.save")
	_store(_PATH + SafeFile.TEMPORARY, complete)
	check(_read() == [SafeFile.State.GOOD, "três"], "completo, é o mais novo")
	# Entre as duas trocas.
	DirAccess.rename_absolute(_PATH, _PATH + SafeFile.BACKUP)
	check(_read() == [SafeFile.State.GOOD, "três"], "e continua valendo sem o arquivo")
	SafeFile.write(_PATH, "quatro")
	check(_read() == [SafeFile.State.GOOD, "quatro"], "a próxima gravação segue")
	_damage(_PATH)
	check(_read() == [SafeFile.State.RECOVERED, "três"], "com o interrompido como cópia")


func test_file_from_another_kind_of_program() -> void:
	_store(_PATH, "RPG2D-SAVE 2 abc\n{}".to_utf8_buffer())
	check(_read()[0] == SafeFile.State.UNKNOWN, "um jeito novo de gravar não é um dano")
	for text: String in ["", "{}", "RPG2D-SAVE 1 abc", "RPG2D-SAVE 1 abc\n{}", "\n\n\n"]:
		_store(_PATH, text.to_utf8_buffer())
		check(_read()[0] == SafeFile.State.DAMAGED, "recusa '%s'" % text)


func test_adventure_survives_the_disk() -> void:
	var adventure := _create_adventure()
	check(SaveStore.write(adventure) == OK, "grava")
	var loaded := SaveStore.load_one(adventure.id)
	check(loaded.status == SavedAdventure.Status.READY, "lê")
	for field: String in [
		"id", "saved_at", "played", "campaign_id", "campaign_version", "campaign_name", "place",
		"chapter",
	]:
		check(loaded.get(field) == adventure.get(field), "mesmo %s" % field)
	_compare(loaded.state, adventure.state, "state")
	var quests: Dictionary = loaded.state.story.quests.states
	check(quests.keys() == adventure.state.story.quests.states.keys(), "na mesma ordem")


func test_story_continues_where_it_was() -> void:
	var saved := _create_adventure().state.duplicate(true)
	var before := _story.get_snapshot()
	var sheet := _story.heroes[0].to_dict()
	_create_story()
	_story.resume(_through_disk(saved.story))
	_compare(_story.save_for_later(), saved.story, "história")
	check(_story.get_snapshot() == before, "e mostra o mesmo ao mestre")
	check(_story.heroes[0].to_dict() == sheet, "com a mesma ficha")
	check(_story.heroes.keys() == [0, 2], "nas mesmas vagas")
	check(_story.dice.get_history().size() == saved.story.rolls.size(), "e as mesmas rolagens")


func test_conditions_and_boons_are_kept() -> void:
	_create_story()
	var vitality := _story.get_hero(0).vitality
	vitality.conditions.add(Conditions.POISONED, "cogumelo")
	vitality.conditions.add(Conditions.FRIGHTENED, "lobo")
	vitality.conditions.exhaustion = 2
	vitality.boons.add("aid", "Auxílio", {"hit_points": 5}, {"duration": "eight_hours"})
	vitality.gain_temporary(4)
	hurt(vitality, 3)
	var saved := _through_disk(_story.save_for_later())
	_create_story()
	_story.resume(saved)
	var loaded := _story.get_hero(0).vitality
	check(loaded.conditions.get_sources(Conditions.POISONED) == ["cogumelo"], "com o motivo")
	check(loaded.conditions.has(Conditions.FRIGHTENED) and loaded.conditions.exhaustion == 2, "todas")
	check(loaded.to_dict() == vitality.to_dict(), "a mesma vida")
	check(loaded.max_hit_points == vitality.max_hit_points, "e o mesmo máximo, com o bônus")


func test_recovers_from_the_backup() -> void:
	var adventure := _create_adventure()
	adventure.played = 100
	SaveStore.write(adventure)
	adventure.played = 200
	SaveStore.write(adventure)
	var path := SaveStore.directory.path_join(adventure.id + ".save")
	_damage(path)
	var loaded := SaveStore.load_one(adventure.id)
	check(loaded.status == SavedAdventure.Status.RECOVERED and loaded.played == 100, "a anterior")
	check(loaded.is_usable() and not loaded.get_problem().is_empty(), "com um aviso")
	check(SaveStore.load_latest().id == adventure.id, "e dá para continuar")
	loaded.played = 300
	SaveStore.write(loaded)
	check(SaveStore.load_one(adventure.id).played == 300, "a próxima gravação conserta")
	check(FileAccess.file_exists(path + ".damaged1"), "sem apagar o danificado")
	check(SaveStore.load_all().size() == 1, "que não aparece como outra aventura")


func test_refused_content_also_uses_the_backup() -> void:
	var adventure := _create_adventure()
	adventure.played = 100
	SaveStore.write(adventure)
	var path := SaveStore.directory.path_join(adventure.id + ".save")
	SafeFile.write(path, "{\"format\": 1}")
	var loaded := SaveStore.load_one(adventure.id)
	check(loaded.status == SavedAdventure.Status.RECOVERED and loaded.played == 100, "a anterior")
	loaded.played = 300
	SaveStore.write(loaded)
	_damage(path)
	check(SaveStore.load_one(adventure.id).played == 100, "e ela não foi trocada pelo recusado")


func test_damaged_adventure_is_listed() -> void:
	var good := _create_adventure()
	SaveStore.write(good)
	_store(SaveStore.directory.path_join("99-bad.save"), "lixo".to_utf8_buffer())
	var adventures := SaveStore.load_all()
	check(adventures.size() == 2 and adventures[0].id == good.id, "as boas primeiro")
	check(adventures[1].status == SavedAdventure.Status.DAMAGED, "a danificada também aparece")
	check(not adventures[1].is_usable() and not adventures[1].get_problem().is_empty(), "explicada")
	check(SaveStore.copy("99-bad") == null, "não dá para duplicar")
	check(FileAccess.file_exists(SaveStore.directory.path_join("99-bad.save")), "nada a apagou")


func test_several_adventures_are_independent() -> void:
	var first := _create_adventure()
	first.saved_at = 1000
	SaveStore.write(first)
	var copy := SaveStore.copy(first.id)
	check(copy != null and copy.id != first.id, "outra aventura")
	copy.saved_at = 2000
	copy.played = 999
	SaveStore.write(copy)
	check(SaveStore.load_one(first.id).played == first.played, "a original não muda")
	var ids := SaveStore.load_all().map(func(one: SavedAdventure) -> String: return one.id)
	check(ids == [copy.id, first.id], "a mais recente primeiro")
	check(SaveStore.delete(copy.id) == OK and SaveStore.load_one(copy.id) == null, "exclui uma")
	check(SaveStore.load_all().size() == 1, "e só ela")


## O conteúdo está inteiro, mas alguém o mudou à mão.
func test_edited_content_is_refused() -> void:
	var good := SaveFormat.encode(_create_adventure())
	var changes: Dictionary[String, Callable] = {
		"sem heróis": func(data: Dictionary) -> void: data.state.story.heroes = {},
		"nível absurdo": func(data: Dictionary) -> void: data.state.story.heroes["0"].level = 99,
		"ficha inválida": func(data: Dictionary) -> void:
			data.state.story.heroes["0"].sheet.attributes.strength = 30,
		"sem um campo": func(data: Dictionary) -> void: data.state.story.erase("goods"),
		"campo estranho": func(data: Dictionary) -> void: data.state.story.cheat = true,
		"tipo errado": func(data: Dictionary) -> void: data.state.story.flags = ["a"],
		"ouro negativo": func(data: Dictionary) -> void: data.state.story.goods.purse.copper = -5,
		"quantidade quebrada": func(data: Dictionary) -> void:
			data.state.story.heroes["0"].pack.stacks = [{"item": "torch", "count": 1.5, "charges": 0}],
		"sem posição": func(data: Dictionary) -> void: data.state.party.positions.erase("2"),
		"dificuldade": func(data: Dictionary) -> void: data.state.story.difficulty = "fácil",
	}
	for name in changes:
		var data: Dictionary = JSON.parse_string(good)
		changes[name].call(data)
		var problems: Array[String] = []
		var adventure := SaveFormat.decode(JSON.stringify(data, "", false), problems)
		check(not adventure.is_usable() and not problems.is_empty(), name)
	check(SaveFormat.decode(good).is_usable(), "sem mudança, abre")
	for text: String in ["", "[]", "{}", "{\"format\": \"1\"}", "{\"format\": 0}", good.left(500)]:
		check(not SaveFormat.decode(text).is_usable(), "recusa '%s'" % text.left(20))


func test_newer_format_is_left_alone() -> void:
	var adventure := _create_adventure()
	var data: Dictionary = JSON.parse_string(SaveFormat.encode(adventure))
	data.format = SaveFormat.FORMAT + 1
	var path := SaveStore.directory.path_join(adventure.id + ".save")
	SafeFile.write(path, JSON.stringify(data))
	var bytes := FileAccess.get_file_as_bytes(path)
	var loaded := SaveStore.load_one(adventure.id)
	check(loaded.status == SavedAdventure.Status.NEWER and not loaded.is_usable(), "não abre")
	check(FileAccess.get_file_as_bytes(path) == bytes, "nem muda")
	check(SaveStore.load_latest() == null, "e não é oferecida para continuar")
	SaveStore.write(adventure)
	check(FileAccess.get_file_as_bytes(path + ".damaged1") == bytes, "nunca some por baixo de outra")


func test_old_formats_are_migrated() -> void:
	var steps: Array[Callable] = [
		func(data: Dictionary) -> Dictionary:
			data.gold = data.coins * 100
			data.erase("coins")
			return data,
		func(data: Dictionary) -> Dictionary:
			data.purse = {"copper": data.gold}
			data.erase("gold")
			return data,
	]
	var old := {"format": 1, "coins": 3}
	check(SaveFormat.migrate(old, 3, steps) == {"format": 3, "purse": {"copper": 300}}, "os dois")
	check(old == {"format": 1, "coins": 3}, "sem mexer no original")
	check(SaveFormat.migrate({"format": 2, "gold": 5}, 3, steps).purse.copper == 5, "só o que falta")
	check(SaveFormat.migrate({"format": 3, "purse": 1}, 3, steps).purse == 1, "nenhum")


func test_compares_with_the_installed_campaign() -> void:
	var adventure := _create_adventure()
	check(SaveChecker.find_problems(adventure, _story.campaign).is_empty(), "a mesma campanha")
	adventure.campaign_version = "0.0.1"
	check(SaveChecker.find_problems(adventure, _story.campaign).is_empty(), "outra versão, com tudo")
	var changes: Dictionary[String, Callable] = {
		"mapa": func(state: Dictionary) -> void: state.story.map = "moon",
		"entrada": func(state: Dictionary) -> void: state.party.entry = "window",
		"missão": func(state: Dictionary) -> void: state.story.quests.states["gone"] = "active",
		"objetivo": func(state: Dictionary) -> void: state.story.quests.done["rescue/gone"] = true,
		"objeto": func(state: Dictionary) -> void: state.story.objects.used["gone"] = true,
		"estado": func(state: Dictionary) -> void: state.story.objects.states["box"] = "gone",
		"item": func(state: Dictionary) -> void:
			state.story.goods.stash.stacks = [{"item": "gone", "count": 1, "charges": 0}],
		"magia": func(state: Dictionary) -> void: state.story.heroes["0"].magic.book = ["gone"],
		"talento": func(state: Dictionary) -> void:
			state.story.heroes["0"].growth.talents = ["gone"],
		"encontro": func(state: Dictionary) -> void: state.story.encounters["gone"] = "won",
		"loja": func(state: Dictionary) -> void: state.story.market["gone"] = {"counts": {}},
		"outra campanha": func(state: Dictionary) -> void: state.story.campaign = "gone",
	}
	for name in changes:
		var changed := _create_adventure()
		changes[name].call(changed.state)
		check(SaveChecker.find_problems(changed, _story.campaign).size() == 1, name)


func test_library_finds_campaigns() -> void:
	var demo := CampaignLibrary.find_directory("missing_villager")
	check(demo == "res://campaigns/missing_villager", "a do jogo")
	check(CampaignLibrary.find_directory("gone").is_empty(), "uma que não existe")
	CampaignFixture.load_changed()
	CampaignLibrary.directories.append("user://tests")
	var found := CampaignLibrary.list().filter(
		func(campaign: Dictionary) -> bool: return campaign.id == "test"
	)
	CampaignLibrary.directories.pop_back()
	check(found.size() == 1 and found[0].directory == CampaignFixture.DIRECTORY, "uma de fora")
	check(found[0].name == "Teste" and found[0].version == "1.0.0", "com o resumo")


## Aventura no meio da campanha de teste, com os heróis das vagas 1 e 3.
func _create_adventure() -> SavedAdventure:
	_create_story()
	_story.apply([
		{"start_quest": "rescue"}, {"set_flag": "has_key"}, {"journal": "Uma nota, com \"aspas\"."},
		{
			"reward": {"text": "", "gold": 3, "experience": 50, "items": [{"id": "torch", "count": 2}]},
			"id": "gift",
		},
	])
	_story.use_object("box", 2, _story.heroes[2])
	_story.dice.roll(DiceRequest.new("a", DiceExpression.parse("2d6+1"), "Bia", 2))
	hurt(_story.get_hero(2).vitality, 4)
	_story.get_hero(2).magic.spend_slot(1)
	var adventure := SavedAdventure.new()
	adventure.id = SaveStore.create_id()
	adventure.saved_at = 1_796_700_000
	adventure.played = 754
	adventure.campaign_id = _story.campaign.id
	adventure.campaign_version = _story.campaign.version
	adventure.campaign_name = _story.campaign.name
	adventure.place = "Vila"
	adventure.chapter = "Um"
	adventure.state = {
		"story": _story.save_for_later(),
		"party": {"entry": "start", "positions": {"0": {"x": 10, "y": -20}, "2": {"x": 0, "y": 5}}},
		"master": {"waiting": ["um"]},
	}
	return adventure


func _create_story() -> void:
	_drop_story()
	_story = Story.new()
	_story.campaign = CampaignFixture.load_changed()
	_story.heroes = {0: create_hero_sheet("warrior"), 2: create_hero_sheet("mage", "elf")}
	for player in _story.heroes:
		_story.heroes[player].id = str(player)
		_story.heroes[player].apply_standard_set()
		_story.heroes[player].character_name = ["Ana", "", "Bia"][player]
	_story.current_map = "village"
	_story.grow_alone()
	add_child(_story)


func _drop_story() -> void:
	if _story != null:
		_story.free()
		_story = null


func _through_disk(story: Dictionary) -> Dictionary:
	var adventure := _create_empty(story)
	SaveStore.write(adventure)
	return SaveStore.load_one(adventure.id).state.story


func _create_empty(story: Dictionary) -> SavedAdventure:
	var adventure := SavedAdventure.new()
	var positions := {}
	for player: String in story.heroes:
		positions[player] = {"x": 0, "y": 0}
	adventure.state = {
		"story": story, "party": {"entry": "start", "positions": positions}, "master": {},
	}
	return adventure


## Mesmo conteúdo, com os mesmos tipos, até o fundo.
func _compare(value: Variant, expected: Variant, path: String) -> void:
	if typeof(value) != typeof(expected):
		check(false, "%s: %s no lugar de %s" % [
			path, type_string(typeof(value)), type_string(typeof(expected))
		])
	elif value is Dictionary:
		check(value.has_all(expected.keys()) and expected.has_all(value.keys()), "%s: %s" % [
			path, value.keys()
		])
		for key: Variant in expected:
			if value.has(key):
				_compare(value[key], expected[key], "%s > %s" % [path, key])
	elif value is Array:
		check(value.size() == expected.size(), "%s: %d itens" % [path, value.size()])
		for index in mini(value.size(), expected.size()):
			_compare(value[index], expected[index], "%s[%d]" % [path, index])
	else:
		check(value == expected, "%s: %s no lugar de %s" % [path, value, expected])


func _read() -> Array:
	var content := SafeFile.read(_PATH)
	return [content.state, content.text]


func _store(path: String, bytes: PackedByteArray) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_buffer(bytes)
	file.close()


## Troca um byte no fim, como um disco com defeito.
func _damage(path: String) -> void:
	var bytes := FileAccess.get_file_as_bytes(path)
	bytes[-1] = bytes[-1] ^ 0xff
	_store(path, bytes)
