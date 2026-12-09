extends DemoJourney
## A campanha de demonstração em várias noites de jogo: entre as etapas, o grupo salva, fecha tudo e
## volta outro dia, com os controles trocados. A história tem de ser a mesma de quem joga de uma vez.

## Partes da história que não dependem de quanto tempo cada um andou.
const _LASTING: Array[String] = [
	"flags", "decisions", "quests", "objects", "rewards", "journal", "told", "encounters", "rests",
	"checks",
]


## Sem nenhuma luta, porque todo teste passa, as duas histórias são iguais até nas recompensas.
func test_pair_finds_the_same_story_after_every_break() -> void:
	var whole := await _play(["cleric", "mage"], _ALWAYS_PASS, false)
	await _clear_table()
	var parts := await _play(["cleric", "mage"], _ALWAYS_PASS, true)
	for field: String in whole:
		check(parts[field] == whole[field], "%s: %s e %s" % [field, parts[field], whole[field]])


func test_one_player_in_many_sessions() -> void:
	await _play(["warrior"], _REAL_DICE, true)


func test_pair_in_many_sessions() -> void:
	await _play(["warrior", "cleric"], _REAL_DICE, true)


func test_three_players_in_many_sessions() -> void:
	await _play(["rogue", "mage", "cleric"], _REAL_DICE, true)


func test_four_players_in_many_sessions() -> void:
	await _play(["warrior", "rogue", "mage", "cleric"], _REAL_DICE, true)


func test_each_pair_of_classes_reaches_the_ending() -> void:
	var classes := ["warrior", "mage", "rogue", "cleric"]
	for first in classes.size():
		for second in range(first, classes.size()):
			var pair := [classes[first], classes[second]]
			var result := await _play(pair, _REAL_DICE, false)
			check(result.experience.size() == 2, "dois heróis chegaram ao fim: %s" % [pair])
			await _clear_table()


## Uma pessoa sai antes do meio e só volta para o final. O herói dela vai junto e recebe tudo.
func test_someone_misses_the_middle_of_the_story() -> void:
	await _start([0, 1], _ALWAYS_PASS, "", "human", ["warrior", "mage"])
	await _solve_disappearance()
	await _leave_game()
	await _come_back([4])
	await _read()
	check(PlayerRoster.get_slots()[1].is_absent, "a segunda vaga não veio")
	await _follow_trail()
	_hurt_absent()
	_rests = [Hero.LONG_REST]
	await _use("camp_fire")
	await _use("camp_fire")
	var vitality := _story.get_hero(1).vitality
	check(vitality.hit_points == vitality.max_hit_points, "quem não veio também dorme")
	await _leave_game()
	await _come_back([1, 0])
	await _read()
	check(not PlayerRoster.get_slots()[1].is_absent, "voltou")
	check(_story.heroes[1].experience == _story.heroes[0].experience, "com a mesma experiência")
	await _free_teo(["Devolva o coração à pedra."])
	await _go_home_and_finish("keep")


func _hurt_absent() -> void:
	hurt(_story.get_hero(1).vitality, 1)


## Joga tudo e retorna o que ficou da história. Com `has_breaks`, fecha o jogo depois de cada etapa.
func _play(party: Array, value: int, has_breaks: bool) -> Dictionary:
	var devices: Array[int] = []
	devices.assign(range(party.size()))
	await _start(devices, value, "", "human", party)
	var originals := _read_characters()
	for step: Callable in _list_steps():
		await step.call()
		if has_breaks:
			devices.push_back(devices.pop_front())
			await _take_a_break(devices)
	check(_read_characters() == originals, "os personagens originais não mudam")
	check(SaveStore.load_all().size() == 1, "sempre no mesmo arquivo")
	check(_story.has_told("epilogue"), "com a história terminada")
	var sources := _story.get_rewards().map(
		func(reward: Dictionary) -> String: return reward.source
	)
	for source: String in sources:
		check(sources.count(source) == 1, "%s: uma recompensa só" % source)
	var state := _story.save()
	var lasting := {}
	for field: String in _LASTING:
		lasting[field] = state[field]
	lasting.experience = _story.heroes.values().map(
		func(sheet: CharacterSheet) -> int: return sheet.experience
	)
	lasting.copper = _story.goods.purse.copper
	return lasting


## Etapas da história. Cada uma acaba com o grupo livre, em um lugar diferente.
func _list_steps() -> Array[Callable]:
	return [_begin_search, _lodge, _pass_the_toll, _camp_in_the_forest, _enter_the_cave, _end_story]


func _begin_search() -> void:
	await _use("gate_tracks")
	await _solve_disappearance()


func _lodge() -> void:
	await _accept_side_quests()
	await _visit("tavern")
	await _sleep_at_the_tavern()
	check(_story.is_met([{"rested": "oak_tavern", "is": true}]), "a primeira noite na taverna")


func _pass_the_toll() -> void:
	await _leave()
	await _visit("forest")
	await _use("apple_basket")
	await _talk("vado", ["A guarda da vila"])


func _camp_in_the_forest() -> void:
	await _use("camp_fire")
	await _use("wolf_signs")
	# Da manhã na taverna até a noite, junto ao fogo.
	_rests = [Hero.SHORT_REST, _SLEEP]
	await _use("camp_fire")
	check(_story.is_met([{"rested": "teo_camp", "is": true}]), "uma noite no acampamento")
	await _use("moon_mushrooms")


func _enter_the_cave() -> void:
	await _follow_trail()
	await _visit("cave")
	await _use("alcove_chest")
	await _open_grate()


func _end_story() -> void:
	await _free_teo(["Devolva o coração à pedra."])
	await _go_home_and_finish("keep")


## Salva, fecha e volta. Tudo continua como estava.
func _take_a_break(devices: Array[int]) -> void:
	await _leave_game()
	var saved := SaveStore.load_latest()
	_world = null
	_story = null
	PlayerRoster.reset()
	await _come_back(devices)
	var state := _story.save_for_later()
	var expected: Dictionary = saved.state.story
	for field: String in expected:
		if field != "clock":
			check(state[field] == expected[field], "%s igual depois de voltar" % field)
	check(_story.clock.now - int(expected.clock.now) <= 1, "na mesma hora")
	for index in devices.size():
		check(PlayerRoster.get_slots()[index].device_id == devices[index], "com outro controle")
	await _read()


func _clear_table() -> void:
	await _leave_game()
	for adventure in SaveStore.load_all():
		SaveStore.delete(adventure.id)
	for file_name in DirAccess.get_files_at(CharacterStore.directory):
		DirAccess.remove_absolute(CharacterStore.directory.path_join(file_name))
	PlayerRoster.reset()


func _read_characters() -> Dictionary:
	var files := {}
	for file_name in DirAccess.get_files_at(CharacterStore.directory):
		files[file_name] = FileAccess.get_md5(CharacterStore.directory.path_join(file_name))
	return files
