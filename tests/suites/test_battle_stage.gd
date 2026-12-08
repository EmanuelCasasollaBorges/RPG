extends TestSuite
## A luta no mapa: do pedido da história à volta para a exploração, com os botões de cada jogador.

var _world: World
var _story: Story
var _keeper: EncounterKeeper
var _hud: BattleHud
var _dice: LoadedDice
var _events: Array[GameEvent] = []


func _ready() -> void:
	GameEvents.published.connect(func(event: GameEvent) -> void: _events.append(event))


func _exit_tree() -> void:
	BattleStage.is_instant = false
	BattleStage.is_automatic = false
	NextAdventure.campaign_directory = "res://campaigns/missing_villager"
	CampaignFixture.clear()


func test_battle_takes_over_the_map_and_gives_it_back() -> void:
	await _open([0, 1])
	var ui: AdventureUi = _world.get_node("AdventureUi")
	var group := _find_bodies()
	check(group.bodies.size() == 2, "dois lobos esperam à vista")
	check(not _hud.visible, "sem luta, sem painéis")
	await _start_battle([20])
	check(_hud.visible and ui.is_on_hold, "a luta toma a tela")
	check(get_characters(_world).all(func(one: PlayerCharacter) -> bool:
		return one.is_in_battle and one.is_frozen
	), "ninguém anda livre")
	var battle := _get_battle()
	for combatant in battle.get_all():
		check(battle.grid.has_room(combatant.cell, combatant.size), "%s em pé" % combatant.name)
	BattleStage.is_automatic = true
	await _choose("end_turn")
	await _wait_summary()
	check(_hud.get_log().size() > 3, "o registro conta a luta")
	await _confirm_summary(BattleSummary.CONTINUE)
	check(_story.is_encounter("wolves", "won"), "vencida")
	check(not _hud.visible and not ui.is_on_hold, "os painéis somem")
	check(get_characters(_world).all(func(one: PlayerCharacter) -> bool:
		return not one.is_in_battle and not one.is_frozen and one.visible
	), "o grupo volta a andar")
	check(_list_events(GameEvent.BATTLE_STARTED).size() == 1, "começou uma vez")
	check(_list_events(GameEvent.BATTLE_ENDED)[0].data.outcome == Battle.VICTORY, "e acabou")
	check(not _list_events(GameEvent.BATTLE_ATTACKED).is_empty(), "com golpes para os sons")
	check(_story.get_rewards()[-1].experience == 50, "a parte de cada um nos dois lobos")
	await wait_frames(80)
	check(_world.get_node("Creatures").get_children().all(
		func(node: Node) -> bool: return node is not EncounterBodies
	), "os lobos não ficam no mapa")


## Uma árvore na frente de alguém fica transparente, e só durante a luta.
func test_scenery_does_not_hide_the_fighters() -> void:
	var map: GameMap = load("res://src/world/maps/forest.tscn").instantiate()
	add_child(map)
	var fade := SceneryFade.new()
	add_child(fade)
	fade.open(map)
	var tree: AnimatedSprite2D = map.get_node("Props/Tree")
	var behind: Array[Vector2] = [tree.global_position + Vector2(0, -40)]
	fade.reveal(behind, 1.0)
	check(tree.modulate.a < 0.5, "quem está atrás aparece")
	var front: Array[Vector2] = [tree.global_position + Vector2(0, 20)]
	fade.reveal(front, 1.0)
	check(tree.modulate.a == 1.0, "quem está na frente não precisa")
	fade.reveal(behind, 1.0)
	fade.close()
	await wait_frames(30)
	check(tree.modulate.a == 1.0, "depois da luta, tudo volta ao normal")
	fade.queue_free()
	map.queue_free()


func test_every_party_size_fights_to_the_end() -> void:
	for count: int in [1, 2, 3, 4]:
		for seed_value: int in [1, 2, 3]:
			var devices: Array[int] = []
			devices.assign(range(count))
			await _open(devices)
			BattleStage.is_automatic = true
			_story.dice.source = DiceSource.from_seed(seed_value)
			_story.request_encounter("wolves")
			await _wait_summary()
			var ended := _list_events(GameEvent.BATTLE_ENDED)[-1].data
			check(ended.rounds < 40, "%d jogadores, %d rodadas" % [count, ended.rounds])
			await _leave_world()
			PlayerRoster.reset()


## Quem conversa também pode lutar: no lugar do NPC fica o combatente, e depois ele volta.
func test_npc_joins_the_battle() -> void:
	await _open([0, 1], {"enemies": [
		{"creature": "bandit", "npc": "ana", "name": "Ana", "spot": "plaza_center", "count": [1, 1, 1, 1]}
	]})
	var npc: MapEntity = _world._entities[0]
	var body := _find_bodies().bodies[0]
	check(npc.visible and not body.visible, "antes, só o NPC")
	await _start_battle([20])
	check(not npc.visible and body.visible, "na luta, só o combatente")
	check(_get_battle().find("bandit_1").name == "Ana", "com o nome dele")
	BattleStage.is_automatic = true
	await _choose("end_turn")
	await _wait_summary()
	await _confirm_summary(BattleSummary.CONTINUE)
	check(npc.visible, "e ele volta")


func test_only_the_current_player_commands() -> void:
	await _open([0, 1])
	await _start_battle([10])
	var current := _get_player()
	var other := 1 - current
	var option := _hud._get_option().icon as String
	await press(other, JOY_BUTTON_DPAD_RIGHT)
	check(_hud._get_option().icon == option, "o outro jogador só assiste")
	await press(current, JOY_BUTTON_DPAD_RIGHT)
	check(_hud._get_option().icon != option, "quem está na vez escolhe")
	await press(other, JOY_BUTTON_START)
	check(get_tree().paused and _world.get_node("PauseMenu").visible, "qualquer um pausa")
	await press(other, JOY_BUTTON_START)
	check(not get_tree().paused and _hud.is_asking(), "e a vez continua a mesma")
	await _choose("end_turn")
	check(_get_player() != current or _get_battle().round_number == 2, "a vez passa")


func test_player_moves_and_attacks_with_the_buttons() -> void:
	await _open([0])
	await _start_battle([10])
	var battle := _get_battle()
	var hero := battle.get_current()
	var start := hero.cell
	await _choose("move")
	await press(0, JOY_BUTTON_DPAD_LEFT)
	check(_hud._aim.cursor == start + Vector2i.LEFT, "o cursor anda uma casa")
	await press(0, JOY_BUTTON_B)
	check(hero.cell == start, "voltar não gasta nada")
	await _choose("move")
	var goal := _find_free_step(battle, hero)
	await _move_cursor(goal)
	await press(0, JOY_BUTTON_A)
	check(hero.cell == goal, "anda até a casa escolhida")
	var character := get_characters(_world)[0]
	check(
		character.global_position.is_equal_approx(BattleGround.to_position(goal)), "e o corpo vai junto"
	)
	check(hero.has_action, "andar não gasta a ação")
	await _choose("attack")
	await _choose("attack_thrown")
	check(_hud._aim is TargetAim, "a machadinha pede um alvo")
	_dice.load_values([15, 1])
	await press(0, JOY_BUTTON_A)
	check(not hero.has_action, "o ataque gasta a ação")
	check(battle.get_all()[0].vitality.hit_points < 11, "e fere o lobo")
	await _choose("more")
	check(_hud._get_option().problem == "Já usou a ação deste turno.", "o resto explica o motivo")
	await press(0, JOY_BUTTON_A)
	check(_hud.is_asking() and battle.get_current() == hero, "o impossível não passa a vez")


func test_keyboard_and_mouse_belong_to_player_one() -> void:
	await _open([InputDevice.KEYBOARD, 1])
	await _start_battle([10])
	if _get_player() != 0:
		await _choose("end_turn")
	for _turn in 8:
		if _hud.is_asking() and _get_player() == 0:
			break
		await _choose("end_turn")
	check(_get_player() == 0, "vez de quem usa o teclado")
	await _choose("move")
	var battle := _get_battle()
	var goal := _find_free_step(battle, battle.get_current())
	_hud.point_at(goal, false)
	check(_hud._aim.cursor == goal, "o mouse aponta a casa")
	_hud.point_at(goal, true)
	await wait_frames(2)
	check(battle.get_current().cell == goal, "o clique anda")
	await press_key(KEY_ESCAPE)
	check(get_tree().paused, "no menu principal da vez, Esc pausa")
	await press_key(KEY_ESCAPE)
	check(not get_tree().paused, "e volta")


func test_lost_controller_keeps_the_turn() -> void:
	await _open([0, 1])
	await _start_battle([10])
	var battle := _get_battle()
	var player := _get_player()
	var hero := battle.get_current()
	await _choose("move")
	await _move_cursor(_find_free_step(battle, hero))
	await press(player, JOY_BUTTON_A)
	var left := hero.get_movement_left()
	Input.joy_connection_changed.emit(player, false)
	await wait_frames(3)
	check(PlayerRoster.get_slots()[player].is_missing_controller(), "sem controle")
	check(battle.get_current() == hero and _hud.is_asking(), "a vez espera")
	await press(1 - player, JOY_BUTTON_A)
	check(battle.get_current() == hero, "ninguém joga por ele")
	await press(3, JOY_BUTTON_A)
	check(not PlayerRoster.get_slots()[player].is_missing_controller(), "outro controle assume")
	check(
		battle.get_current() == hero and hero.has_action and hero.get_movement_left() == left,
		"com tudo o que restava do turno"
	)
	await _choose("end_turn", 3)
	check(battle.get_current() != hero or battle.round_number > 1, "e o novo controle joga")


func test_defeat_goes_back_to_before_the_battle() -> void:
	await _open([0, 1])
	var positions := get_characters(_world).map(
		func(one: PlayerCharacter) -> Vector2: return one.global_position
	)
	_story.get_hero(0).vitality.take([Damage.new(3, Damage.FIRE)])
	var points := _story.get_hero(0).vitality.hit_points
	await _start_battle([10])
	_lose()
	await _wait_summary()
	check(BattleSummary.CONTINUE not in _keeper.get_summary()._choices, "a derrota não deixa seguir")
	BattleStage.is_automatic = false
	await _confirm_summary(BattleSummary.RETRY)
	await _wait_turn()
	check(_list_events(GameEvent.CHECKPOINT_RESTORED).size() == 1, "volta no tempo")
	check(_get_battle() != null and _get_battle().round_number == 1, "a mesma luta, do começo")
	check(_story.get_hero(0).vitality.hit_points == points, "com a vida de antes")
	check(_get_battle().get_all().all(
		func(one: Combatant) -> bool: return one.vitality.hit_points > 0
	), "todos de pé")
	_lose()
	await _wait_summary()
	await _confirm_summary(BattleSummary.RETURN)
	await finish_narrations(_world)
	check(_story.is_encounter("wolves", "pending"), "o encontro continua à espera")
	check(not _hud.visible and _find_bodies().bodies.size() == 2, "com os lobos no lugar")
	for index in positions.size():
		var distance: float = positions[index].distance_to(get_characters(_world)[index].global_position)
		check(distance < 40.0, "o grupo volta à entrada: %d" % distance)
	check(PlayerRoster.get_slots()[0].sheet.hit_points > points, "a ficha original não muda")


## Quem perde pode pausar ali mesmo, baixar a dificuldade e tentar de novo.
func test_easier_retry_after_a_defeat() -> void:
	await _open([0, 1], {"enemies": [
		{"creature": "wolf", "count": [1, 2, 2, 3], "story": [1, 1, 1, 1]}
	]})
	await _start_battle([10])
	check(_count_enemies() == 2, "dois lobos")
	_lose()
	await _wait_summary()
	var summary := _keeper.get_summary()
	check("dificuldade" in summary.get_node("%HintLabel").text, "a derrota lembra da dificuldade")
	await press(0, JOY_BUTTON_START)
	var toggle: DifficultyToggle = _world.get_node("PauseMenu").get_node("%DifficultyToggle")
	while DifficultySetting.load_preference() != Difficulty.STORY:
		toggle.pressed.emit()
	await press(0, JOY_BUTTON_START)
	BattleStage.is_automatic = false
	await _confirm_summary(BattleSummary.RETRY)
	await _wait_turn()
	check(_story.difficulty == Difficulty.STORY and _count_enemies() == 1, "agora, só um")


func test_victory_with_a_dead_hero_is_a_choice() -> void:
	await _open([0, 1])
	await _start_battle([10])
	var battle := _get_battle()
	var victim: Combatant = battle.get_all().filter(func(one: Combatant) -> bool:
		return one.is_hero() and one != battle.get_current()
	)[0]
	for one in battle.get_all():
		if one == victim or not one.is_hero():
			BattleEffects.deal(battle, one, [Damage.new(200, Damage.FIRE)])
	check(victim.vitality.is_dead, "dano demais mata na hora")
	await _choose("end_turn")
	await _wait_summary()
	check(_keeper.get_summary()._choices.size() == 3, "seguir, lutar de novo ou voltar")
	await _confirm_summary(BattleSummary.CONTINUE)
	var vitality := _story.get_hero(victim.player).vitality
	check(vitality.hit_points == 1 and not vitality.is_dead, "volta com 1 ponto")
	check(vitality.conditions.exhaustion == 1, "e exausto")


func test_reaction_belongs_to_its_player() -> void:
	await _open([0])
	await _start_battle([10])
	var battle := _get_battle()
	var hero := battle.get_current()
	var wolf := battle.get_all()[0]
	# O lobo, ao lado do herói, foge quando o único companheiro já caiu.
	wolf.cell = _find_free_step(battle, hero)
	battle.ask_reaction.call_deferred(hero, "opportunity", wolf, hero.get_strikes()[0])
	await wait_frames(2)
	check(battle.phase == Battle.Phase.REACTION, "a luta para")
	_hud.ask_reaction()
	check(_hud._get_option().name == "Reagir" and wolf.name in _hud._get_option().text, "e pergunta")
	var answers: Array[bool] = []
	_hud.reaction_answered.connect(answers.append)
	await press(0, JOY_BUTTON_DPAD_RIGHT)
	await press(0, JOY_BUTTON_A)
	check(answers.size() == 1 and not answers[0], "deixou passar")
	battle.answer_reaction(false)


func test_group_can_flee_and_meet_them_again() -> void:
	await _open([0])
	await _start_battle([10])
	var battle := _get_battle()
	var hero := battle.get_current()
	hero.cell = _find_edge(battle)
	_hud.ask(hero)
	await _choose("more")
	await _choose("flee")
	await _wait_summary()
	await _confirm_summary(BattleSummary.CONTINUE)
	check(_story.is_encounter("wolves", "fled"), "fugiram")
	check(_story.get_rewards().is_empty(), "sem recompensa")
	check(get_characters(_world)[0].visible, "o herói continua no mapa")
	await wait_frames(5)
	check(_find_bodies() != null and _find_bodies().bodies.size() == 1, "o lobo também")
	check(_story.request_encounter("wolves"), "e dá para voltar a enfrentá-lo")
	await _wait_turn()
	check(_get_battle() != null, "outra luta")


func test_windows_and_travels_wait_for_the_battle() -> void:
	await _open([0])
	GameEvents.publish(GameEvent.READING_REQUESTED, {
		"title": "Carta", "pages": ["Cuidado com os lobos."], "player": 0, "kind": "letter"
	})
	await wait_frames(2)
	_story.request_encounter("wolves")
	await wait_frames(5)
	check(not _hud.visible, "a luta espera a leitura")
	await confirm(0)
	await _wait_turn()
	check(_hud.visible, "e começa depois dela")
	GameEvents.publish(GameEvent.TRAVEL_REQUESTED, {"map": "village", "entry": "start"})
	await wait_frames(5)
	check(_hud.visible, "ninguém viaja no meio da luta")


func test_leaving_in_the_middle_of_a_battle() -> void:
	await _open([0, 1])
	BattleStage.is_automatic = true
	BattleStage.is_instant = false
	await _start_battle([10], false)
	await wait_frames(40)
	_leave_world()
	await wait_frames(60)
	check(current_screen() is MainMenu, "sai sem esperar a luta")


func test_difficulty_is_chosen_by_the_players() -> void:
	check(DifficultySetting.load_preference() == Difficulty.ADVENTURE, "começa em Aventura")
	SceneRouter.go_to_lobby()
	await wait_frames(3)
	await press(0, JOY_BUTTON_Y)
	check(DifficultySetting.load_preference() == Difficulty.ADVENTURE, "só quem entrou escolhe")
	await press(0, JOY_BUTTON_A)
	await press(0, JOY_BUTTON_Y)
	check(DifficultySetting.load_preference() == Difficulty.CHALLENGE, "Y troca")
	check("Desafio" in current_screen().get_node("%DifficultyToggle").text, "e a tela mostra")
	DisplaySettings.set_fullscreen(false)
	check(DifficultySetting.load_preference() == Difficulty.CHALLENGE, "as preferências convivem")
	PlayerRoster.reset()
	await _open([0, 1], {"enemies": [{
		"creature": "wolf", "count": [1, 2, 2, 3], "story": [1, 1, 1, 1], "challenge": [2, 3, 3, 4],
	}]})
	check(_find_bodies().bodies.size() == 3, "três lobos no Desafio")
	await press(0, JOY_BUTTON_START)
	var toggle: DifficultyToggle = _world.get_node("PauseMenu").get_node("%DifficultyToggle")
	toggle.pressed.emit()
	await press(0, JOY_BUTTON_START)
	check(_story.difficulty == Difficulty.STORY, "na pausa, muda a partida")
	check(_find_bodies().bodies.size() == 1, "e quem está à vista")


func _open(devices: Array[int], changes := {}) -> void:
	_events.clear()
	BattleStage.is_instant = true
	BattleStage.is_automatic = false
	_world = await open_fixture(devices, func(files: Dictionary) -> void:
		files["encounters/wolves.json"].spot = "plaza_corner"
		files["encounters/wolves.json"].merge(changes, true)
	)
	_story = _world.get_node("Story")
	_keeper = _world.get_node("EncounterKeeper")
	_hud = _keeper.get_stage().get_hud()
	_dice = LoadedDice.new([10])
	_dice.is_clamped = true
	_story.dice.source = _dice


func _start_battle(values: Array[int], waits := true) -> void:
	_dice.load_values(values)
	check(_story.request_encounter("wolves"), "o encontro começa")
	if waits:
		await _wait_turn()


func _wait_turn() -> void:
	for _frame in 400:
		await wait_frames(1)
		if _hud.is_asking() or _keeper.get_summary().visible:
			return


func _count_enemies() -> int:
	return _get_battle().get_all().filter(
		func(one: Combatant) -> bool: return not one.is_hero()
	).size()


func _wait_summary() -> void:
	for _frame in 2000:
		if _keeper.get_summary().visible:
			return
		await wait_frames(1)
	check(false, "a luta não acabou")


func _confirm_summary(choice: String) -> void:
	var summary := _keeper.get_summary()
	summary._guard = 0.0
	var device := PlayerRoster.get_occupied_slots()[0].device_id
	for _step in summary._choices.size():
		if summary._choices[summary._cursor] == choice:
			break
		await press(device, JOY_BUTTON_DPAD_DOWN)
	check(summary._choices[summary._cursor] == choice, "opção %s" % choice)
	await confirm(device)
	await wait_frames(3)


## Leva o cursor até a opção e a escolhe, com o controle do jogador da vez.
func _choose(icon: String, device := -2) -> void:
	if device == -2:
		device = PlayerRoster.get_slots()[_get_player()].device_id
	for _step in 14:
		var option := _hud._get_option()
		if option.icon == icon or (icon == "attack_thrown" and "arremesso" in option.name):
			break
		if device == InputDevice.KEYBOARD:
			await press_key(KEY_RIGHT)
		else:
			await press(device, JOY_BUTTON_DPAD_RIGHT)
	await confirm(device)
	await wait_frames(2)


func _move_cursor(goal: Vector2i) -> void:
	var device := PlayerRoster.get_slots()[_get_player()].device_id
	for _step in 40:
		var offset: Vector2i = goal - _hud._aim.cursor
		if offset == Vector2i.ZERO:
			return
		var button := JOY_BUTTON_DPAD_RIGHT if offset.x > 0 else JOY_BUTTON_DPAD_LEFT
		if offset.x == 0:
			button = JOY_BUTTON_DPAD_DOWN if offset.y > 0 else JOY_BUTTON_DPAD_UP
		await press(device, button)


func _find_free_step(battle: Battle, one: Combatant) -> Vector2i:
	var reach := BattleMoves.find_reach(battle, one)
	for cell in reach:
		if cell != one.cell and reach[cell].can_stop and BattleGrid.get_distance(cell, one.cell) == 5:
			return cell
	check(false, "ninguém cercado")
	return one.cell


func _find_edge(battle: Battle) -> Vector2i:
	var area := battle.grid.area
	for x in range(area.position.x, area.end.x):
		for y: int in [area.position.y, area.end.y - 1]:
			if battle.grid.has_room(Vector2i(x, y), 1):
				return Vector2i(x, y)
	check(false, "há uma borda livre")
	return area.position


## Derruba o grupo inteiro de uma vez.
func _lose() -> void:
	var battle := _get_battle()
	BattleStage.is_automatic = true
	for hero in battle.get_all():
		if hero.is_hero():
			hero.vitality.take([Damage.new(hero.vitality.hit_points, Damage.FIRE)])
	_hud.command_chosen.emit({"do": "death_save"})


func _leave_world() -> void:
	BattleStage.is_automatic = false
	SceneRouter.go_to_main_menu()
	await wait_frames(2)


func _get_battle() -> Battle:
	return _keeper.get_stage().get_battle()


## Vaga de quem está na vez.
func _get_player() -> int:
	return _hud._slot.index


func _find_bodies() -> EncounterBodies:
	for node in _world.get_node("Creatures").get_children():
		if node is EncounterBodies and not node.is_queued_for_deletion():
			return node
	return null


func _list_events(type: String) -> Array[GameEvent]:
	return _events.filter(func(event: GameEvent) -> bool: return event.type == type)
