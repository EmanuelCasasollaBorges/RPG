class_name DemoJourney
extends TestSuite
## Joga a campanha de demonstração como um grupo jogaria: anda, conversa, luta, descansa e lê, só com
## os botões. As suítes que herdam daqui escolhem o caminho.

const _DEMO_DIRECTORY := "res://campaigns/missing_villager"
## Passo da busca por caminhos e folga em volta dos obstáculos, em pixels.
const _STEP := 16
const _BODY_RADIUS := 9.0
const _ALWAYS_PASS := 20
const _ALWAYS_FAIL := 1
## Dados de verdade também nos testes da história.
const _REAL_DICE := 0
## Pedido ao acampamento ou à taverna: dormir, esperando até dar.
const _SLEEP := "sleep"
const _SIDES: Array[Vector2i] = [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]

var _world: World
var _story: Story
var _events: Array[GameEvent] = []
## O que foi dito na última conversa, página por página.
var _last_talk: Array[String] = []
## Quem age da próxima vez. Os jogadores se revezam.
var _turn := 0
## Descansos a pedir no próximo acampamento ou hospedagem, na ordem.
var _rests: Array[String] = []
## Valor dos testes da história.
var _value := 0
## O que comprar e o que vender na próxima loja.
var _orders: Array[String] = []
var _sales: Array[String] = []
## Como acabou cada luta, na ordem, com o encontro e o resultado.
var _fights: Array[Dictionary] = []
## Quantas vezes o grupo confirmou algo na janela de evolução.
var _growths := 0


func _ready() -> void:
	GameEvents.published.connect(_on_event_published)


func _exit_tree() -> void:
	NextAdventure.campaign_directory = _DEMO_DIRECTORY
	BattleStage.is_instant = false
	BattleStage.is_automatic = false
	GrowthWindow.is_automatic = true


func _on_event_published(event: GameEvent) -> void:
	_events.append(event)
	match event.type:
		GameEvent.BATTLE_STARTED:
			_story.dice.source = DiceSource.from_seed(_fights.size() + 1)
		GameEvent.BATTLE_ENDED:
			_fights.append(event.data)
			_load_dice()


## Vai do menu à vila, com heróis salvos, um para cada jogador. Todo dado cai em `value`, a não ser
## com `_REAL_DICE`. Com `party`, cada herói tem a própria classe.
func _start(
	devices: Array[int], value: int, class_id := "warrior", race_id := "human", party := []
) -> void:
	var names: Array[String] = ["Ana", "Bia", "Caio", "Davi"]
	for index in devices.size():
		var sheet := create_sheet_as(class_id if party.is_empty() else party[index], race_id)
		sheet.character_name = names[index]
		sheet.apply_standard_set()
		choose_skills(sheet)
		CharacterStore.save(sheet)
	_turn = 0
	_value = value
	_fights.clear()
	_growths = 0
	BattleStage.is_instant = true
	BattleStage.is_automatic = true
	# Com dados de verdade, cada um sobe de nível pela janela, com os próprios botões.
	GrowthWindow.is_automatic = value != _REAL_DICE
	SceneRouter.go_to_main_menu()
	await wait_frames(3)
	await confirm(devices[0])
	await wait_frames(3)
	for device in devices:
		await confirm(device)
	await _press_start(devices[0])
	check(current_screen() is CharacterCreation, "escolha dos personagens")
	for index in devices.size():
		for _row in index + 1:
			await _press_down(devices[index])
		await confirm(devices[index])
	check(PlayerRoster.is_everyone_ready(), "todos com personagem")
	await _press_start(devices[0])
	_world = current_screen() as World
	check(_world != null, "aventura iniciada")
	_story = _world.get_node("Story")
	_load_dice()
	check(_get_window() is CinematicWindow, "a cena de abertura vem antes do mapa")
	await _read()
	check(_story.has_told("opening") and _story.get_journal().size() == 1, "abertura no diário")


## Sai pela pausa, gravando, como quem vai dormir.
func _leave_game() -> void:
	await _read()
	var device := PlayerRoster.get_present_slots()[0].device_id
	await _press_start(device)
	var button: Button = _world.get_node("PauseMenu/%MainMenuButton")
	for _row in 8:
		if button.has_focus():
			break
		await _press_down(device)
	check(button.has_focus() and button.text == "Salvar e sair", "dá para salvar e sair")
	await confirm(device)
	await wait_frames(3)
	check(current_screen() is MainMenu, "de volta ao menu")


## Continua a última aventura pelo menu. `devices` são os aparelhos que vieram, pela ordem dos heróis.
## Os heróis sem aparelho acompanham os outros.
func _come_back(devices: Array[int]) -> void:
	SceneRouter.go_to_main_menu()
	await wait_frames(3)
	await confirm(devices[0])
	await wait_frames(3)
	check(current_screen() is GatheringScreen, "reúne o grupo")
	for device in devices:
		await confirm(device)
	await _press_start(devices[0])
	await wait_frames(2)
	_world = current_screen() as World
	check(_world != null, "a aventura continua")
	_story = _world.get_node("Story")
	_load_dice()


## Dados dos testes da história. Com os de verdade, a semente muda a cada luta e a cada grupo.
func _load_dice() -> void:
	if _value == _REAL_DICE:
		_story.dice.source = DiceSource.from_seed(100 * _story.heroes.size() + _fights.size())
	else:
		_story.dice.source = LoadedDice.new([_value])


## Se alguém estiver mal, volta à taverna para dormir, como um grupo prudente.
func _rest_if_needed() -> void:
	var is_hurt := _story.heroes.keys().any(func(player: int) -> bool:
		var vitality := _story.get_hero(player).vitality
		return vitality.hit_points * 2 < vitality.max_hit_points
	)
	if is_hurt:
		await _leave()
		await _visit("tavern")
		await _sleep_at_the_tavern()
		await _leave()
		await _visit("forest")


## A primeira noite é de graça. Nas outras, o grupo paga ou lava a louça. Quem já dormiu hoje espera
## pela noite.
func _sleep_at_the_tavern() -> void:
	var answers: Array[String] = ["Queremos camas"]
	if _story.is_met([{"rested": "oak_tavern", "is": true}]):
		var has_money := _story.goods.purse.copper >= 50 * _story.heroes.size()
		answers = ["Outra noite aqui", "Combinado." if has_money else "Estamos sem moedas."]
	_rests = [_SLEEP]
	await _talk("rosa", answers)


## Capítulo 1: da prefeita ao mapa no baú, e de volta.
func _solve_disappearance() -> void:
	if _story.get_quest_state("missing_teo") == QuestLog.AVAILABLE:
		await _talk("helena", ["Quem é Téo?", "Vamos encontrá-lo."])
	check(_story.get_quest_state("missing_teo") == QuestLog.ACTIVE, "missão recebida")
	await _visit("house")
	await _talk("marta")
	await _leave()
	await _talk("ivo", ["Segredo nenhum vale a vida dele."])
	check(_story.goods.count("teo_key") == 1, "chave do baú")
	await _visit("smithy")
	await _talk("bento")
	await _use("teo_chest")
	check(_story.has_received("forest_map"), "mapa do avô")
	check(_story.goods.count("teo_key") == 0, "a chave fica na fechadura")
	await _leave()
	await _talk("helena", ["Ele seguiu este mapa"])
	check(_story.get_quest_state("missing_teo") == QuestLog.COMPLETED, "capítulo 1")
	check(_story.get_quest_state("charcoal_trail") == QuestLog.ACTIVE, "o mestre abre o capítulo 2")


func _accept_side_quests() -> void:
	await _visit("house")
	await _talk("marta", ["Traremos os cogumelos."])
	await _leave()
	await _visit("shop")
	await _talk("lino", ["O que há na caixa?", "Se estiver no caminho"])
	await _leave()
	for quest_id: String in ["marta_tea", "lino_crate"]:
		check(_story.get_quest_state(quest_id) == QuestLog.ACTIVE, "%s aceita" % quest_id)


## Capítulo 2: as pistas da floresta até a boca da caverna.
func _follow_trail() -> void:
	await _visit("forest")
	await _use("river_marks")
	await _use("camp_notes")
	await _walk_to(_get_spot("cave_mouth"), 60.0)
	await _read()
	check(_story.get_quest_state("charcoal_trail") == QuestLog.COMPLETED, "capítulo 2")
	check(_story.get_quest_state("wolf_stone") == QuestLog.ACTIVE, "o mestre abre o capítulo 3")


## Capítulo 3: as alavancas, Téo e a decisão.
func _free_teo(answers: Array[String]) -> void:
	await _visit("cave")
	if _story.get_object_state("shrine_grate") == "closed":
		await _open_grate()
	await _talk("teo", answers)
	check(_story.is_objective_done("wolf_stone", "find_teo"), "Téo encontrado")


func _open_grate() -> void:
	for lever: String in ["lever_west", "lever_middle", "lever_east"]:
		await _use(lever)
	check(_story.get_object_state("shrine_grate") == "open", "o mestre abre a grade")
	check(_story.get_check_state("falling_stones") != CheckLog.UNTRIED, "e as pedras caem")
	await wait_physics(60)


## Verdadeiro se a última conversa passou por uma fala com esse texto.
func _heard(text: String) -> bool:
	return _last_talk.any(func(line: String) -> bool: return text in line)


func _go_home_and_finish(decision: String) -> void:
	check(_story.get_decision("silver_heart") == decision, "decisão: %s" % decision)
	for _trip in 3:
		if _story.current_map != "village":
			await _leave()
	check(_find_entity("teo") != null, "Téo já está na praça")
	await _talk("helena")
	check(_story.get_quest_state("wolf_stone") == QuestLog.COMPLETED, "capítulo 3")
	for ending: String in ["keep", "take", "share"]:
		check(_story.has_told("ending_%s" % ending) == (ending == decision), "final %s" % ending)
	check(_story.has_told("epilogue"), "narração de encerramento")
	var told := _events.filter(func(event: GameEvent) -> bool:
		return event.type == GameEvent.NARRATION_ENDED
	)
	check(told[-1].data.narration == "epilogue", "lida até o fim")
	check(not _world.get_node("Party").is_frozen, "e a vila continua aberta")
	await _visit("house")
	check(_find_entity("teo") != null, "Téo voltou para casa")
	await _talk("teo")


## Vai a pé até a entidade, usa o botão e lê tudo o que aparecer.
func _use(object_id: String) -> void:
	await _interact(object_id)
	await _read()


## Conversa com o NPC. Cada resposta é dada, na ordem, quando aparecer; sem nenhuma, vale a
## primeira.
func _talk(npc_id: String, answers: Array[String] = []) -> void:
	await _interact(npc_id)
	check(_get_window() is DialogueBox, "conversa com %s" % npc_id)
	_last_talk.clear()
	var pending := answers.duplicate()
	await _read(pending)
	check(pending.is_empty(), "%s: faltou responder %s" % [npc_id, pending])


## Leva o grupo pela passagem do mapa atual que dá no mapa pedido.
func _visit(map_id: String) -> void:
	if _story.current_map == map_id:
		return
	if map_id == "forest" and _story.get_object_state("forest_gate") == "closed":
		await _use("forest_gate")
		await wait_physics(60)
	for entity: Dictionary in _story.campaign.maps[_story.current_map].entities:
		if entity.get("to") == null or entity.to.map != map_id:
			continue
		if entity.kind == "exit":
			await _walk_to(_get_spot(entity.spot), 4.0)
		else:
			await _interact(entity.id)
		for _tick in 300:
			await wait_physics(1)
			if _story.current_map == map_id and not _is_travelling():
				break
		break
	check(_story.current_map == map_id, "viagem para %s" % map_id)
	await _read()


## Sai do mapa pela passagem que volta.
func _leave() -> void:
	var parents := {"cave": "forest"}
	await _visit(parents.get(_story.current_map, "village"))


func _interact(id: String) -> void:
	var entity := _find_entity(id)
	check(entity != null, "%s está no mapa" % id)
	if entity == null:
		return
	var interactable: Interactable = entity.get_node("Interactable")
	await _walk_to(interactable.global_position, 30.0)
	await _read()
	var characters := _list_walkers()
	var character := characters[_turn % characters.size()]
	_turn += 1
	check(
		character.interactor.target == interactable,
		"%s ao alcance de %s" % [id, character.slot.get_label()]
	)
	await confirm(character.slot.device_id)
	await wait_physics(2)


## Passa por todas as janelas, com o botão de quem comanda cada uma. Antes, espera a viagem em
## curso.
func _read(answers: Array[String] = []) -> void:
	await _wait_travel()
	for _press in 200:
		await _fight()
		var window := _get_window()
		if window == null:
			await wait_physics(2)
			# Do acampamento se volta ao mapa, e o que esperava por isso vem depois.
			await _wait_travel()
			if _is_fighting() or _get_window() != null:
				continue
			break
		if window is CampWindow:
			await _camp(window)
			continue
		if window is RestWindow:
			await _rest(window)
			continue
		if window is CinematicWindow or window is EndingWindow:
			await _watch(window)
			continue
		if window is CheckWindow:
			await _roll(window)
			continue
		if window is GrowthWindow:
			_growths += 1
			for slot in PlayerRoster.get_present_slots():
				await confirm(slot.device_id)
			continue
		var device := PlayerRoster.get_present_slots()[0].device_id
		if window._slot != null:
			device = window._slot.device_id
		if window is DialogueBox:
			_last_talk.append(window.get_node("%TextLabel").text)
			await _choose(window, device, answers)
		if window is ShopWindow:
			await _trade(window, device)
			await _go_back(device)
			continue
		if window is LootWindow:
			# Cada coisa para uma pessoa diferente.
			await wait_frames(26)
			for _step in 1 + window._cursor % _story.heroes.size():
				await _press_right(device)
		await confirm(device)
		# Uma página nova da narração ignora os botões por um instante.
		await wait_frames(26 if window is NarrationWindow else 1)
	check(_get_window() == null, "todas as janelas fecham")
	await wait_physics(2)


## Com dados de verdade, o grupo vê cada tomada e confirma junto. Nas outras viagens, todos pedem para
## pular a cena.
func _watch(window: AdventureWindow) -> void:
	var slots := PlayerRoster.get_present_slots()
	var is_skipping := window is CinematicWindow and _value != _REAL_DICE
	for slot in slots + (slots if is_skipping and slots.size() == 1 else []):
		if not is_skipping:
			await confirm(slot.device_id)
		elif slot.device_id == InputDevice.KEYBOARD:
			await press_key(KEY_J)
		else:
			await press(slot.device_id, JOY_BUTTON_Y)
	await wait_frames(40)


func _wait_travel() -> void:
	for _tick in 300:
		if not _is_travelling() or _is_fighting():
			break
		await wait_physics(1)


## Pede o próximo descanso de `_rests` ou, sem nenhum, vai embora.
func _camp(window: CampWindow) -> void:
	var device := PlayerRoster.get_present_slots()[0].device_id
	var wanted: String = "leave" if _rests.is_empty() else _rests.pop_front()
	if wanted == _SLEEP:
		wanted = Hero.LONG_REST
		if _story.resting.get_next_long() > _story.clock.now:
			wanted = "wait"
			_rests.push_front(_SLEEP)
	await wait_frames(26)
	for _row in window._options.size():
		if window._options[window._cursor].id == wanted:
			break
		await _press_down(device)
	await confirm(device)
	await wait_frames(2)


## Todos aceitam, gastam os dados de vida de que precisam e seguem.
func _rest(window: RestWindow) -> void:
	await wait_frames(30)
	for slot in PlayerRoster.get_present_slots():
		if _get_window() != window or window._is_sleeping:
			return
		await confirm(slot.device_id)
		if window._session.step != RestSession.Step.RECOVER:
			continue
		var panel: RestPanel = window._panels[slot.index]
		for _time in 12:
			if panel._rows.is_empty():
				break
			var kind: String = panel._rows[panel._cursor].kind
			if kind == "roll" and window._session.find_roll_problem(slot.index).is_empty():
				await confirm(slot.device_id)
			elif kind == "done":
				await confirm(slot.device_id)
			else:
				await _press_down(slot.device_id)


## Espera a luta acabar e escolhe no resumo a primeira opção: seguir ou, na derrota, tentar de novo.
func _fight() -> void:
	var summary: BattleSummary = _world.get_node("EncounterKeeper").get_summary()
	for _frame in 20000:
		if not _is_fighting():
			break
		if summary.visible:
			await wait_frames(40)
			await confirm(PlayerRoster.get_present_slots()[0].device_id)
		await wait_frames(1)
	check(not _is_fighting(), "a luta acaba")


## Todos apertam, cada um na sua vez: alguém assume, rola e fecha, ou o grupo inteiro rola.
func _roll(window: CheckWindow) -> void:
	await wait_frames(26)
	for slot in PlayerRoster.get_present_slots():
		if _get_window() != window:
			return
		await confirm(slot.device_id)


## Seleciona a próxima resposta pedida, se ela estiver na tela.
func _choose(box: DialogueBox, device: int, answers: Array[String]) -> void:
	if answers.is_empty():
		return
	var titles := box.get_node("%Options").get_children().map(
		func(row: MenuRow) -> String: return row.get_node("%TitleLabel").text
	)
	var index := titles.find_custom(
		func(title: String) -> bool: return title.begins_with(answers[0])
	)
	if index < 0:
		return
	answers.pop_front()
	for _row in index:
		await _press_down(device)


## Vende e compra o combinado, só com os botões.
func _trade(window: ShopWindow, device: int) -> void:
	for tab: ShopWindow.Tab in [ShopWindow.Tab.SELL, ShopWindow.Tab.BUY]:
		var wanted := _sales if tab == ShopWindow.Tab.SELL else _orders
		if window._tab != tab:
			await press(device, JOY_BUTTON_RIGHT_SHOULDER)
		while not wanted.is_empty():
			var item_id: String = wanted.pop_front()
			await _find_entry(window, device, item_id)
			await confirm(device)
			await confirm(device)


## Desce até o item na lista ou na grade aberta.
func _find_entry(window: ShelfWindow, device: int, item_id: String) -> void:
	var target := window._entries.find_custom(
		func(entry: Dictionary) -> bool: return entry.item == item_id
	)
	check(target >= 0, "%s na lista" % item_id)
	var columns: int = window._get_grid().x
	@warning_ignore("integer_division")
	for _row in target / columns - window._cursor / columns:
		await _press_down(device)
	if columns > 1:
		for _column in target - window._cursor:
			await _press_right(device)
	check(window._cursor == target, "cursor em %s" % item_id)


## Abre a mochila do jogador e confirma a primeira ação do item.
func _use_item(device: int, item_id: String) -> void:
	await press(device, JOY_BUTTON_X)
	var window: InventoryWindow = _world.get_node("AdventureUi/InventoryWindow")
	check(window.visible, "a mochila abre")
	await _find_entry(window, device, item_id)
	await confirm(device)
	await confirm(device)
	await _go_back(device)
	check(not window.visible, "e fecha")


## Abre o grimório do jogador e conjura, no objeto com esse nome ou no primeiro alvo.
func _cast(player: int, spell_id: String, object_name := "") -> void:
	var device := PlayerRoster.get_slots()[player].device_id
	await press(device, JOY_BUTTON_LEFT_SHOULDER)
	var window: GrimoireWindow = _world.get_node("AdventureUi/GrimoireWindow")
	check(window.visible, "o grimório abre")
	var target := window._entries.find_custom(
		func(entry: Dictionary) -> bool: return entry.spell.id == spell_id
	)
	check(target >= 0, "%s está no grimório" % spell_id)
	await press(device, JOY_BUTTON_DPAD_DOWN, target)
	await confirm(device)
	if not object_name.is_empty():
		check(window._actions.size() == 2, "há onde conjurar %s" % spell_id)
		if window._actions.size() < 2:
			return
		var choice := window._actions[1].options.find(object_name)
		check(choice >= 0, "%s ao alcance: %s" % [object_name, window._actions[1].options])
		await press(device, JOY_BUTTON_DPAD_DOWN)
		await press(device, JOY_BUTTON_DPAD_RIGHT, choice)
		await press(device, JOY_BUTTON_DPAD_UP)
	await confirm(device)
	if window.visible:
		await _go_back(device)
	# O gesto e o que voa até o objeto.
	for _tick in 200:
		await wait_physics(1)
		if not _world._is_casting:
			break
	await _read()


func _go_back(device: int) -> void:
	if device == InputDevice.KEYBOARD:
		await press_key(KEY_ESCAPE)
	else:
		await press(device, JOY_BUTTON_B)


func _press_right(device: int) -> void:
	if device == InputDevice.KEYBOARD:
		await press_key(KEY_RIGHT)
	else:
		await press(device, JOY_BUTTON_DPAD_RIGHT)


func _press_down(device: int) -> void:
	if device == InputDevice.KEYBOARD:
		await press_key(KEY_DOWN)
	else:
		await press(device, JOY_BUTTON_DPAD_DOWN)


func _press_start(device: int) -> void:
	if device == InputDevice.KEYBOARD:
		await press_key(KEY_ENTER)
	else:
		await press(device, JOY_BUTTON_START)
	await wait_frames(3)


func _is_fighting() -> bool:
	return _world.get_node("EncounterKeeper").is_fighting


func _is_travelling() -> bool:
	return _world.get_node("AdventureUi").is_on_hold


func _get_window() -> AdventureWindow:
	return _world.get_node("AdventureUi")._window


func _get_spot(spot: String) -> Vector2:
	return _world.get_node("Map").get_spot_position(spot)


## NPC ou objeto que está no mapa agora.
func _find_entity(id: String) -> MapEntity:
	var definitions: Array = _story.campaign.maps[_story.current_map].entities
	for index: int in _world._entities:
		if definitions[index].get("id", definitions[index].get("npc")) == id:
			return _world._entities[index]
	return null


func _can_walk_to(spot: String) -> bool:
	var steps := _measure_steps(_get_spot(spot), 24.0)
	return steps.has(_get_cell(get_characters(_world)[0].global_position))


## O grupo anda junto até perto da posição, cada um com seu controle. Uma janela ou uma viagem
## interrompe a caminhada.
func _walk_to(target: Vector2, reach: float) -> void:
	var steps := _measure_steps(target, reach)
	var characters := _list_walkers()
	for character in characters:
		if not steps.has(_get_cell(character.global_position)):
			check(false, "%s: sem caminho até %s" % [_story.current_map, target])
			return
	for _tick in 3000:
		var is_moving := false
		for character in characters:
			var direction := _get_direction(character.global_position, target, reach, steps)
			_steer(character.slot.device_id, direction)
			is_moving = is_moving or direction != Vector2.ZERO
		if _is_travelling() and not _is_fighting():
			break
		if _get_window() != null or _is_fighting():
			for character in characters:
				_steer(character.slot.device_id, Vector2.ZERO)
			await _read()
		elif not is_moving:
			break
		await wait_physics(1)
	for character in characters:
		_steer(character.slot.device_id, Vector2.ZERO)
	await wait_physics(3)


## Os personagens que têm jogador. Os outros vão atrás sozinhos.
func _list_walkers() -> Array[PlayerCharacter]:
	return get_characters(_world).filter(
		func(character: PlayerCharacter) -> bool: return not character.slot.is_absent
	)


func _get_direction(
	position: Vector2, target: Vector2, reach: float, steps: Dictionary[Vector2i, int]
) -> Vector2:
	if position.distance_to(target) <= reach:
		return Vector2.ZERO
	var cell := _get_cell(position)
	if steps.get(cell, 0) == 0:
		return position.direction_to(target)
	for side in _SIDES:
		if steps.get(cell + side, steps[cell]) < steps[cell]:
			# Antes de virar, alinha com a casa, para não raspar nas quinas.
			var offset := Vector2(cell * _STEP) - position
			var drift := offset - offset.project(Vector2(side))
			return (Vector2(side) * 4.0 + drift).normalized()
	return Vector2.ZERO


## No teclado só há oito direções.
func _steer(device: int, direction: Vector2) -> void:
	if device != InputDevice.KEYBOARD:
		tilt(device, direction)
		return
	set_key(KEY_LEFT, direction.x < -0.35)
	set_key(KEY_RIGHT, direction.x > 0.35)
	set_key(KEY_UP, direction.y < -0.35)
	set_key(KEY_DOWN, direction.y > 0.35)


func _get_cell(position: Vector2) -> Vector2i:
	return Vector2i((position / _STEP).round())


## Distância, em passos, de cada casa livre até o alvo. Onde não há caminho, não há casa.
func _measure_steps(target: Vector2, reach: float) -> Dictionary[Vector2i, int]:
	var steps: Dictionary[Vector2i, int] = {}
	var pending: Array[Vector2i] = []
	var bounds: Rect2 = _world.get_node("Map").get_bounds()
	var center := _get_cell(target)
	var span := ceili(reach / _STEP) + 1
	for x in range(-span, span + 1):
		for y in range(-span, span + 1):
			var cell := center + Vector2i(x, y)
			if Vector2(cell * _STEP).distance_to(target) <= maxf(reach, _STEP) and _is_free(cell):
				steps[cell] = 0
				pending.append(cell)
	while not pending.is_empty():
		var cell: Vector2i = pending.pop_front()
		for side in _SIDES:
			var next := cell + side
			if steps.has(next) or not bounds.has_point(next * _STEP) or not _is_free(next):
				continue
			steps[next] = steps[cell] + 1
			pending.append(next)
	return steps


func _is_free(cell: Vector2i) -> bool:
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = CircleShape2D.new()
	query.shape.radius = _BODY_RADIUS
	query.transform.origin = Vector2(cell * _STEP)
	query.collision_mask = 1
	return _world.get_world_2d().direct_space_state.intersect_shape(query, 1).is_empty()
