extends TestSuite
## Janelas de evolução e do grimório, com os botões de verdade.

const _DEMO_DIRECTORY := "res://campaigns/missing_villager"
const _SAFE_AREA := Rect2(48, 28, 1184, 664)
const _EVERYONE: Array[String] = ["warrior", "mage", "rogue", "cleric"]

var _world: World
var _story: Story


func _exit_tree() -> void:
	NextAdventure.campaign_directory = _DEMO_DIRECTORY
	GrowthWindow.is_automatic = true
	CampaignFixture.clear()


func test_first_level_choices_open_the_adventure() -> void:
	await _open([0, 1], ["warrior", "mage"], false)
	var window := _get_growth()
	check(window.visible and _world.get_node("Party").is_frozen, "abre antes de tudo")
	check(not _world.get_node("AdventureUi/NarrationWindow").visible, "a narração espera")
	check(window._panels.size() == 2, "um painel por jogador")
	await _finish_growth(0)
	check(window.visible and window._panels[0].is_finished(), "um espera o outro")
	check(not window._panels[1].is_finished(), "que ainda escolhe")
	await _finish_growth(1)
	await wait_frames(2)
	check(not window.visible, "fecha com o último")
	check(_story.heroes[0].growth.style == "dueling", "a sugestão vale")
	check(_story.get_hero(1).magic.book.size() == 6, "seis magias no livro")
	check(_story.get_hero(1).magic.cantrips.size() == 3, "três truques")
	await finish_narrations(_world)
	check(not _world.get_node("Party").is_frozen, "e a aventura começa")


func test_players_choose_at_the_same_time() -> void:
	await _open([InputDevice.KEYBOARD, 1], ["cleric", "cleric"], false)
	var panels := _get_growth()._panels
	await press(1, JOY_BUTTON_A)
	check(panels[1]._page == 1 and panels[0]._page == 0, "cada um na sua página")
	await press_key(KEY_ENTER)
	await press_key(KEY_UP)
	check(panels[0]._page == 1 and panels[0]._cursor == panels[1]._cursor - 1, "e com o seu cursor")
	await press(1, JOY_BUTTON_B)
	check(panels[1]._page == 0 and panels[0]._page == 1, "voltar, só a própria")
	await press_key(KEY_ESCAPE)
	check(panels[0]._page == 0, "no teclado também")
	check(not _world.get_node("PauseMenu").visible, "sem abrir a pausa")


func test_single_choice_swaps() -> void:
	await _open([0], ["warrior"], false)
	await press(0, JOY_BUTTON_A)
	var panel := _get_growth()._panels[0]
	await _move_to(panel, "defense")
	await press(0, JOY_BUTTON_A)
	check(panel._get_choice().picks == ["defense"], "troca a sugestão")
	await _finish_growth(0)
	check(_story.heroes[0].growth.style == "defense", "e vale a escolhida")


func test_unfinished_choice_does_not_pass() -> void:
	await _open([0], ["mage"], false)
	await press(0, JOY_BUTTON_A)
	var panel := _get_growth()._panels[0]
	var dropped: String = panel._get_choice().picks[0]
	await _move_to(panel, dropped)
	await press(0, JOY_BUTTON_A)
	check(dropped not in panel._get_choice().picks, "confirmar desmarca")
	await _move_to(panel, "")
	await press(0, JOY_BUTTON_A)
	check(panel._page == 1 and panel._count_label.text == "Truques: falta 1.", "explica o que falta")
	await _move_to(panel, dropped)
	await press(0, JOY_BUTTON_DPAD_RIGHT)
	await _move_to(panel, "")
	await press(0, JOY_BUTTON_A)
	check(panel._page == 2, "agora passa")


func test_attribute_points_can_be_split() -> void:
	await _open([0], ["warrior"])
	await _gain(Progression.get_experience_for(4))
	var panel := _get_growth()._panels[0]
	while panel._plan.level < 4:
		await _advance(0)
	await _advance(0)
	var picks: Array = panel._get_choice().picks
	check(panel._is_attribute() and picks.size() == 2, "dois pontos")
	for option: String in picks.duplicate():
		await _move_to(panel, option)
		await press(0, JOY_BUTTON_DPAD_LEFT)
	check(picks.is_empty(), "esquerda tira")
	var before := _story.heroes[0].get_natural_attribute("wisdom")
	for option: String in ["wisdom", "charisma"]:
		await _move_to(panel, option)
		await press(0, JOY_BUTTON_A)
	await _finish_growth(0)
	check(_story.heroes[0].get_natural_attribute("wisdom") == before + 1, "um em cada")
	check(_story.heroes[0].level == 4, "nível %d" % _story.heroes[0].level)


func test_rewards_bring_one_window() -> void:
	await _open([0, 1], ["rogue", "cleric"])
	GrowthWindow.is_automatic = false
	for index in 2:
		_story.apply([_create_reward("r%d" % index, 300)])
	await wait_frames(30)
	check(_get_growth().visible, "abre com o nível 2")
	await _finish_growth(0)
	await _finish_growth(1)
	await wait_frames(3)
	check(not _get_growth().visible and not _world.get_node("AdventureUi").has_window(), "uma só vez")
	check(_story.heroes[0].level == 2 and _story.heroes[1].level == 2, "os dois subiram")


func test_growth_fits_every_party() -> void:
	for party: Array in [_EVERYONE, ["mage", "mage", "mage"], ["cleric"]]:
		var classes: Array[String] = []
		classes.assign(party)
		await _open(range(classes.size()), classes, false)
		GrowthWindow.is_automatic = false
		_story.apply([_create_reward("all", Progression.get_experience_for(5))])
		var window := _get_growth()
		for player in classes.size():
			var panel := window._panels[player]
			for _page in 40:
				if panel.is_finished():
					break
				await _check_page(panel, classes[player], window)
				await _advance(player)
			check(panel.is_finished(), "%s chega ao fim" % classes[player])
		await wait_frames(2)
		check(_story.heroes[0].level == 5, "nível 5")


func test_grimoire_belongs_to_who_opened_it() -> void:
	await _open([InputDevice.KEYBOARD, 1], ["mage", "warrior"])
	await press(1, JOY_BUTTON_LEFT_SHOULDER)
	var window := _get_grimoire()
	check(window.visible and window._tab_names == ["Talentos"], "guerreiro só tem talentos")
	check(window._slot.index == 1, "é de quem apertou")
	await press(1, JOY_BUTTON_B)
	check(not window.visible, "fecha")
	await press_key(KEY_Q)
	check(window.visible and window._tab_names == ["Magias", "Livro", "Talentos"], "a do mago")
	await press_key(KEY_E)
	check(window._tab == 1, "E passa de aba")
	await press_key(KEY_ESCAPE)
	check(not window.visible and not _world.get_node("PauseMenu").visible, "Esc só fecha")


func test_healing_a_friend_spends_the_slot() -> void:
	await _open([0, 1], ["cleric", "warrior"])
	_story.dice.source = LoadedDice.new([5])
	hurt(_story.get_hero(1).vitality, 2)
	await press(0, JOY_BUTTON_LEFT_SHOULDER)
	await _select("cure_wounds")
	await press(0, JOY_BUTTON_A)
	var window := _get_grimoire()
	check(window._actions[0].title == "Conjurar", "conjurar vem primeiro")
	check(window._actions[1].options[0] == _story.heroes[1].character_name, "quem mais precisa")
	await press(0, JOY_BUTTON_A)
	check(_story.get_hero(1).vitality.hit_points > 2, "cura")
	check(_story.get_hero(0).magic.get_slots_left(1) == 1, "gasta o espaço")
	check("recupera" in window._message_label.text, "e conta: %s" % window._message_label.text)


func test_spell_refused_explains_why() -> void:
	await _open([0], ["cleric"])
	await press(0, JOY_BUTTON_LEFT_SHOULDER)
	await _select("cure_wounds")
	await press(0, JOY_BUTTON_A, 2)
	check(_get_grimoire()._message_label.text == "Já está com a vida cheia.", "não desperdiça")
	check(_story.get_hero(0).magic.get_slots_left(1) == 2, "nem gasta")
	await press(0, JOY_BUTTON_B)
	await _select("sacred_flame")
	await press(0, JOY_BUTTON_A)
	check(_get_grimoire()._focus == ShelfWindow.Focus.CELLS, "a de luta só se lê")


func test_preparing_is_a_switch() -> void:
	await _open([0], ["mage"])
	var magic := _story.get_hero(0).magic
	await press(0, JOY_BUTTON_LEFT_SHOULDER)
	await press(0, JOY_BUTTON_RIGHT_SHOULDER)
	var window := _get_grimoire()
	var dropped: String = magic.prepared[0]
	await _select(dropped)
	await press(0, JOY_BUTTON_A)
	check(dropped not in magic.prepared, "tira")
	await press(0, JOY_BUTTON_A)
	check(dropped in magic.prepared, "e põe de volta")
	magic.spend_slot(1)
	await press(0, JOY_BUTTON_A)
	check(dropped in magic.prepared, "depois de conjurar, não troca")
	check(window._message_label.text == "Só depois de um descanso longo.", "e explica")


func test_ritual_from_the_book_costs_nothing() -> void:
	await _open([0], ["mage"])
	var magic := _story.get_hero(0).magic
	if "detect_magic" not in magic.book:
		magic.book.append("detect_magic")
	magic.prepared.erase("detect_magic")
	await press(0, JOY_BUTTON_LEFT_SHOULDER)
	await _select("detect_magic")
	await press(0, JOY_BUTTON_A, 2)
	check(_story.magic.is_sensing() and not magic.has_spent_slots(), "sente magia sem gastar")
	await press(0, JOY_BUTTON_A)
	check(_get_grimoire()._actions[0].title == "Encerrar", "em vez de conjurar de novo")
	await press(0, JOY_BUTTON_A)
	check(not _story.magic.is_sensing(), "encerra")


func test_talents_outside_battle() -> void:
	await _open([0], ["warrior"])
	_story.dice.source = LoadedDice.new([6])
	hurt(_story.get_hero(0).vitality, 1)
	await press(0, JOY_BUTTON_LEFT_SHOULDER)
	var window := _get_grimoire()
	for _step in window._entries.size():
		if window._entries[window._cursor].talent.id == "second_wind":
			break
		await press(0, JOY_BUTTON_DPAD_DOWN)
	await press(0, JOY_BUTTON_A, 2)
	check(_story.get_hero(0).vitality.hit_points == 8, "1d10 mais o nível")
	await press(0, JOY_BUTTON_A, 2)
	check("descanso" in window._message_label.text, "uma vez por descanso")


func test_spell_reaches_objects_in_sight() -> void:
	await _open([0], ["mage"])
	var magic := _story.get_hero(0).magic
	if "mage_hand" not in magic.cantrips:
		magic.cantrips.append("mage_hand")
	var chest := _find_object("box")
	var character := get_characters(_world)[0]
	character.global_position = chest.get_reach_point() + Vector2(0, 150)
	await wait_physics(3)
	var near: Array = _world.get_node("MapMagic").list_objects(0, 30)
	check(near.any(func(one: Dictionary) -> bool: return one.id == "box"), "o baú: %s" % [near])
	await press(0, JOY_BUTTON_LEFT_SHOULDER)
	await _select("mage_hand")
	await press(0, JOY_BUTTON_A)
	var window := _get_grimoire()
	var target := window._actions[1].options.find(chest.get_title())
	check(target >= 0, "e oferece o baú")
	await press(0, JOY_BUTTON_DPAD_DOWN)
	await press(0, JOY_BUTTON_DPAD_RIGHT, target)
	await press(0, JOY_BUTTON_DPAD_UP)
	await press(0, JOY_BUTTON_A)
	await wait_frames(3)
	check(not window.visible, "a janela fecha para todos verem")
	check(_world.get_node("Party").is_frozen, "e o grupo espera a magia chegar")
	for _frame in 120:
		if not _world.get_node("Party").is_frozen:
			break
		await wait_frames(1)
	check(_story.get_object_state("box") == "open", "e o baú abre")


func test_far_or_hidden_objects_are_out_of_reach() -> void:
	await _open([0], ["mage"])
	var chest := _find_object("box")
	var character := get_characters(_world)[0]
	character.global_position = chest.get_reach_point() + Vector2(0, 150)
	await wait_physics(3)
	check(not _reaches("box", 5), "longe para tocar")
	check(_reaches("box", 30), "perto para a mão mágica")
	var wall := _build_wall(chest.get_reach_point() + Vector2(0, 75))
	await wait_physics(3)
	check(not _reaches("box", 30), "uma parede esconde")
	wall.free()


func test_carried_light_shows_on_the_map() -> void:
	NextAdventure.campaign_directory = _DEMO_DIRECTORY
	GrowthWindow.is_automatic = true
	party_classes = ["mage", "warrior"]
	_world = await open_adventure([0, 1])
	party_classes = []
	_story = _world.get_node("Story")
	_story.apply([{"travel": {"map": "cave", "entry": "mouth"}}])
	await finish_narrations(_world)
	var torches := get_characters(_world).map(
		func(character: PlayerCharacter) -> Lamp: return character.get_node("Torch")
	)
	await _wait_light()
	check(is_equal_approx(torches[0].energy, torches[1].energy), "todos enxergam um pouco")
	var dim: float = torches[0].energy
	_story.magic.cast(0, "light", 0, 0, _story.dice)
	await _wait_light()
	check(torches[0].energy > dim and torches[0].texture_scale > 2.0, "a magia ilumina de verdade")
	check(torches[1].energy < dim and torches[1].texture_scale < 2.0, "só quem a leva")
	_story.apply([{"travel": {"map": "tavern", "entry": "door"}}])
	await finish_narrations(_world)
	check(not torches[1].visible, "na taverna, quem não leva nada não brilha")


func test_magic_objects_glow_while_sensed() -> void:
	await _open([0], ["mage"], true, func(files: Dictionary) -> void:
		files["maps/village.json"].entities[1].aura = {"school": "illusion", "text": "Vibra."}
	)
	var chest := _find_object("box")
	var magic: MapMagic = _world.get_node("MapMagic")
	check(magic._auras.is_empty(), "sem a magia, nada")
	_story.get_hero(0).magic.book.append("detect_magic")
	_story.magic.cast(0, "detect_magic", PartyMagic.RITUAL, 0, _story.dice)
	await wait_frames(3)
	check(magic._auras.has(chest.get_id()), "o baú brilha")
	await press(0, JOY_BUTTON_LEFT_SHOULDER)
	_story.magic.stop_concentration(0)
	await press(0, JOY_BUTTON_B)
	await wait_frames(3)
	check(magic._auras.is_empty(), "e para de brilhar com a concentração")


func test_effects_wait_for_the_window() -> void:
	await _open([0, 1], ["cleric", "warrior"])
	var magic: MapMagic = _world.get_node("MapMagic")
	hurt(_story.get_hero(1).vitality, 2)
	# O brilho do nível 1 ainda está no ar.
	await wait_frames(120)
	await press(0, JOY_BUTTON_LEFT_SHOULDER)
	_story.magic.cast(0, "cure_wounds", 1, 1, _story.dice)
	check(magic._waiting.size() == 1 and magic.get_child_count() == 0, "atrás da janela, espera")
	await press(0, JOY_BUTTON_B)
	check(magic._waiting.is_empty() and magic.get_child_count() == 1, "e brilha quando ela fecha")


func test_rest_mentions_the_power_that_came_back() -> void:
	var healed := {"name": "Bia", "player": 0, "amount": 3, "food": "", "has_power": true}
	var rest := {"kind": Hero.LONG_REST, "healed": [healed]}
	check(QuestTexts.get_rest(rest) == "Bia +3 de vida. Magias e talentos voltaram", "com vida")
	healed.amount = 0
	check(QuestTexts.get_rest(rest) == "Magias e talentos voltaram", "só o poder")


func test_torch_is_lit_from_the_bag() -> void:
	await _open([0], ["warrior"])
	_story.get_hero(0).pack.add("torch")
	await press(0, JOY_BUTTON_X)
	var window: InventoryWindow = _world.get_node("AdventureUi/InventoryWindow")
	await press(0, JOY_BUTTON_RIGHT_SHOULDER, 2)
	var target := window._entries.find_custom(
		func(entry: Dictionary) -> bool: return entry.item == "torch"
	)
	check(target >= 0, "está entre as de usar")
	await press(0, JOY_BUTTON_DPAD_RIGHT, target - window._cursor)
	await press(0, JOY_BUTTON_A)
	check(window._actions[0].title == "Acender", "acender vem primeiro")
	await press(0, JOY_BUTTON_A)
	check(_story.magic.has_light(), "acesa")


func test_grimoire_fits_with_everything() -> void:
	for class_id in _EVERYONE:
		await _open([0], [class_id])
		_story.apply([_create_reward("all", Progression.get_experience_for(5))])
		await wait_frames(3)
		var hero := _story.get_hero(0)
		check(hero.sheet.level == 5, "%s no nível 5" % class_id)
		if hero.magic.has_book():
			for spell in SpellCatalog.get_all():
				if class_id in spell.classes and spell.level > 0 and spell.id not in hero.magic.book:
					hero.magic.book.append(spell.id)
		await press(0, JOY_BUTTON_LEFT_SHOULDER)
		var window := _get_grimoire()
		for _tab in window._tabs.size():
			for _entry in window._entries.size():
				var entry := window._entries[window._cursor]
				var what := "%s, %s" % [class_id, entry.get("spell", entry.get("talent")).name]
				await _check_size(window, what)
				if window._get_tab() != GrimoireWindow.Tab.PREPARE:
					window._confirm()
					if window._focus == ShelfWindow.Focus.ACTIONS:
						await _check_size(window, what + ", com ações")
						window._leave_actions()
				window._move(Vector2i.DOWN)
			window._show_tab(window._tab + 1)


func _open(
	devices: Array, classes: Array[String], is_automatic := true, change := Callable()
) -> void:
	GrowthWindow.is_automatic = is_automatic
	party_classes = classes
	var typed: Array[int] = []
	typed.assign(devices)
	_world = await open_fixture(typed, change)
	party_classes = []
	_story = _world.get_node("Story")
	if is_automatic:
		await finish_narrations(_world)
		return
	for _frame in 200:
		if _get_growth().visible:
			break
		await wait_frames(1)
	_get_growth()._guard = 0.0


func _get_growth() -> GrowthWindow:
	return _world.get_node("AdventureUi/GrowthWindow")


func _get_grimoire() -> GrimoireWindow:
	return _world.get_node("AdventureUi/GrimoireWindow")


func _create_reward(id: String, experience: int) -> Dictionary:
	return {"id": id, "reward": {"text": "", "gold": 0, "experience": experience, "items": []}}


func _gain(experience: int) -> void:
	GrowthWindow.is_automatic = false
	_story.apply([_create_reward("gain", experience)])
	await wait_frames(3)
	_get_growth()._guard = 0.0


## Leva o cursor à opção, ou a continuar, se vazio.
func _move_to(panel: GrowthPanel, option: String) -> void:
	for _step in panel._count_rows() + 1:
		var current := ""
		if panel._cursor < panel._count_rows():
			current = panel._get_choice().options[panel._cursor].id
		if current == option:
			return
		await _press_for(panel._slot.index, MenuInput.Command.DOWN)
	check(false, "há a opção '%s'" % option)


func _press_for(player: int, command: MenuInput.Command) -> void:
	var device := PlayerRoster.get_slots()[player].device_id
	var is_down := command == MenuInput.Command.DOWN
	if device == InputDevice.KEYBOARD:
		await press_key(KEY_DOWN if is_down else KEY_ENTER)
	else:
		await press(device, JOY_BUTTON_DPAD_DOWN if is_down else JOY_BUTTON_A)


func _advance(player: int) -> void:
	var panel := _get_growth()._panels[player]
	_get_growth()._guard = 0.0
	for _step in panel._count_rows() + 1:
		if panel._cursor == panel._count_rows():
			break
		await _press_for(player, MenuInput.Command.DOWN)
	await _press_for(player, MenuInput.Command.CONFIRM)


func _finish_growth(player: int) -> void:
	for _page in 30:
		if _get_growth()._panels[player].is_finished():
			return
		await _advance(player)
	check(false, "a evolução termina")


## Confere cada linha da página: o painel não cresce, e os detalhes cabem no espaço deles.
func _check_page(panel: GrowthPanel, what: String, window: GrowthWindow) -> void:
	var limit := _SAFE_AREA.size.x / window._panels.size()
	for row in panel._count_rows() + 1:
		panel._select(row)
		await wait_frames(1)
		var needed := panel.get_combined_minimum_size()
		var name := "%s, nível %d, página %d, linha %d" % [what, panel._plan.level, panel._page, row]
		check(needed.x <= limit, "%s: largura %s" % [name, needed.x])
		var room := panel._details.get_parent_control().size.y
		var used := panel._details.get_combined_minimum_size().y
		check(used <= room, "%s: detalhes %s de %s" % [name, used, room])
	panel._select(panel._count_rows())


## Depois de o texto quebrar as linhas, a janela continua do mesmo tamanho.
func _check_size(window: ShelfWindow, what: String) -> void:
	await wait_frames(1)
	var needed := window.get_combined_minimum_size()
	check(needed.x <= 1168.0 and needed.y <= 602.0, "%s: %s" % [what, needed])


func _select(spell_id: String) -> void:
	var window := _get_grimoire()
	var target := window._entries.find_custom(
		func(entry: Dictionary) -> bool: return entry.has("spell") and entry.spell.id == spell_id
	)
	check(target >= 0, "%s está na aba" % spell_id)
	var step := JOY_BUTTON_DPAD_DOWN if target > window._cursor else JOY_BUTTON_DPAD_UP
	await press(0, step, absi(target - window._cursor))


func _find_object(object_id: String) -> MapObject:
	for entity: MapEntity in _world._entities.values():
		if entity is MapObject and entity.get_id() == object_id:
			return entity
	return null


func _reaches(object_id: String, feet: int) -> bool:
	return _world.get_node("MapMagic").list_objects(0, feet).any(
		func(one: Dictionary) -> bool: return one.id == object_id
	)


func _wait_light() -> void:
	await wait_frames(40)


## Uma porta fechada no meio do caminho, como as da campanha.
func _build_wall(center: Vector2) -> Node2D:
	var door: MapObject = load("res://src/world/entities/map_object.tscn").instantiate()
	door.setup(_story.campaign.find_object("box"), _story)
	_world.add_child(door)
	var body := StaticBody2D.new()
	var shape := CollisionShape2D.new()
	shape.shape = RectangleShape2D.new()
	shape.shape.size = Vector2(200, 12)
	body.add_child(shape)
	door.add_child(body)
	door.global_position = center
	return door
