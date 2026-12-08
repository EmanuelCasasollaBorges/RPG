extends TestSuite
## Janelas de itens, com os botões de verdade: a mochila, a loja e a divisão do tesouro.

const _DEMO_DIRECTORY := "res://campaigns/missing_villager"
const _SAFE_AREA := Rect2(48, 28, 1184, 664)

var _world: World
var _story: Story


func _exit_tree() -> void:
	NextAdventure.campaign_directory = _DEMO_DIRECTORY
	ItemCatalog.open_campaign({})
	CampaignFixture.clear()


func test_bag_belongs_to_who_opened_it() -> void:
	await _open([InputDevice.KEYBOARD, 1])
	await press(1, JOY_BUTTON_X)
	var window := _get_inventory()
	check(window.visible and _world.get_node("Party").is_frozen, "abre, e o grupo espera")
	check(_find_text(window, "Jogador 2") and _find_text(window, "B"), "diz de quem é")
	await press_key(KEY_DOWN)
	check(window._cursor == 0, "o outro não mexe")
	await press(1, JOY_BUTTON_DPAD_RIGHT)
	check(window._cursor == 1, "o dono mexe")
	await press(1, JOY_BUTTON_X)
	check(not window.visible and not _world.get_node("Party").is_frozen, "o mesmo botão fecha")
	await press_key(KEY_I)
	check(window.visible and _find_text(window, "Jogador 1"), "a tecla I abre a do teclado")
	await press_key(KEY_ESCAPE)
	check(not window.visible, "Esc fecha, sem abrir a pausa")
	check(not _world.get_node("PauseMenu").visible, "sem pausa")


func test_everything_works_without_the_shoulder_buttons() -> void:
	await _open([0])
	await press(0, JOY_BUTTON_X)
	var window := _get_inventory()
	await press(0, JOY_BUTTON_DPAD_UP)
	check(window._focus == ShelfWindow.Focus.TABS, "acima da grade ficam as abas")
	await press(0, JOY_BUTTON_DPAD_RIGHT, 4)
	check(window._tab == InventoryWindow.Tab.GROUP, "passa pelas cinco")
	await press(0, JOY_BUTTON_DPAD_RIGHT)
	await press(0, JOY_BUTTON_DPAD_DOWN)
	await press(0, JOY_BUTTON_DPAD_LEFT)
	check(window._focus == ShelfWindow.Focus.SIDE, "à esquerda, o equipamento")
	await press(0, JOY_BUTTON_DPAD_RIGHT, 3)
	check(window._focus == ShelfWindow.Focus.CELLS, "e de volta")
	await press(0, JOY_BUTTON_LEFT_SHOULDER)
	check(window._tab == InventoryWindow.Tab.GROUP, "os botões de cima são um atalho")


func test_equipping_shows_on_the_body() -> void:
	await _open([0, 1])
	var hero := _story.get_hero(0)
	hero.sheet.equipment.take(Equipment.OFF_HAND)
	await press(0, JOY_BUTTON_X)
	await press(0, JOY_BUTTON_RIGHT_SHOULDER)
	await _select("handaxe")
	await _run("Equipar: mão principal")
	check(hero.sheet.equipment.get_item(Equipment.MAIN_HAND).id == "handaxe", "na mão")
	check(hero.pack.has("longsword"), "a espada volta para a mochila")
	await press(0, JOY_BUTTON_DPAD_LEFT, 1)
	await _run("Guardar na mochila")
	check(hero.sheet.equipment.get_item(Equipment.MAIN_HAND) == null, "guardada pelo painel")
	check(PlayerRoster.get_slots()[0].sheet.equipment.get_item(Equipment.OFF_HAND) != null,
		"o personagem original continua como era")


func test_potion_heals_a_friend() -> void:
	await _open([0, 1])
	_story.dice.source = LoadedDice.new([4])
	var friend := _story.get_hero(1).vitality
	await press(0, JOY_BUTTON_X)
	await press(0, JOY_BUTTON_RIGHT_SHOULDER, 2)
	await _select("healing_potion")
	await _run("Usar em")
	check(_story.get_hero(0).pack.count("healing_potion") == 1, "sem ferida, não gasta")
	check(_find_text(_get_inventory(), "Não faria efeito agora."), "e explica")
	hurt(friend, 1)
	await press(0, JOY_BUTTON_A)
	check(friend.hit_points == mini(11, friend.max_hit_points), "vida: %d" % friend.hit_points)
	check(_story.get_hero(0).pack.count("healing_potion") == 0, "gasta")
	check(_get_inventory().get_node("%MessageLabel").text.begins_with("B recuperou"), "e conta")


func test_giving_chooses_how_many() -> void:
	await _open([0, 1])
	_story.get_hero(0).pack.add("torch", 2)
	await press(0, JOY_BUTTON_X)
	await _select("torch")
	await press(0, JOY_BUTTON_A)
	await _go_to_action("Quantos")
	await press(0, JOY_BUTTON_DPAD_RIGHT, 2)
	await _go_to_action("Dar a")
	await press(0, JOY_BUTTON_A)
	check(_story.get_hero(0).pack.count("torch") == 1, "ficou uma")
	check(_story.get_hero(1).pack.count("torch") == 5, "foram três")


func test_discarding_asks_twice() -> void:
	await _open([0])
	await press(0, JOY_BUTTON_X)
	await _select("rations")
	await _run("Jogar fora")
	check(_story.get_hero(0).pack.count("rations") == 2, "ainda não")
	check(_find_text(_get_inventory(), "Jogar fora mesmo?"), "pergunta")
	await press(0, JOY_BUTTON_A)
	check(_story.get_hero(0).pack.count("rations") == 1, "agora sim")


func test_group_bag_protects_the_story() -> void:
	await _open([0, 1])
	_give([{"id": "key", "count": 1}])
	await press(0, JOY_BUTTON_X)
	await press(0, JOY_BUTTON_LEFT_SHOULDER)
	var window := _get_inventory()
	check(window._entries.size() == 1 and window._entries[0].item == "key", "na bolsa do grupo")
	await press(0, JOY_BUTTON_A)
	check(window._focus == ShelfWindow.Focus.CELLS, "sem ações")
	check(_find_text(window, "É do grupo inteiro: fica guardado até a história pedir."), "e explica")


func test_sorting_joins_and_orders() -> void:
	await _open([0])
	var pack := _story.get_hero(0).pack
	pack.split(pack.find("rations"), 1)
	var size := pack.get_size()
	await press(0, JOY_BUTTON_X)
	await press(0, JOY_BUTTON_Y)
	check(pack.get_size() == size - 1, "as rações se juntam")
	check(pack.get_item(0).category == ItemSchema.WEAPON, "armas primeiro")


func test_shop_by_buttons() -> void:
	await _open([InputDevice.KEYBOARD])
	_story.goods.purse.add(11_000)
	_story.apply([{"open_shop": "bazaar"}], 0)
	await wait_frames(2)
	var window: ShopWindow = _world.get_node("AdventureUi/ShopWindow")
	check(window.visible and _find_text(window, "Bazar"), "aberta")
	await press_key(KEY_S)
	await press_key(KEY_ENTER)
	check(_find_text(window, "1 por 50 PO"), "pergunta quantas")
	await press_key(KEY_D)
	check(_find_text(window, "2 por 100 PO"), "duas")
	await press_key(KEY_ENTER)
	check(_story.get_hero(0).pack.count("healing_potion") == 3, "compradas")
	check(_story.goods.purse.copper == 1000, "e pagas")
	check(window._entries.size() == 2, "saem da prateleira")
	await press_key(KEY_E)
	check(window._tab == ShopWindow.Tab.SELL, "aba de vender")
	var axes := window._entries.find_custom(
		func(entry: Dictionary) -> bool: return entry.item == "handaxe"
	)
	await press_key(KEY_S, axes)
	await press_key(KEY_ENTER, 2)
	check(_story.goods.purse.copper == 1250, "uma machadinha: %d" % _story.goods.purse.copper)
	await press_key(KEY_ESCAPE)
	check(not window.visible and not _world.get_node("Party").is_frozen, "sai")


func test_shop_opens_after_the_conversation() -> void:
	await _open([0], func(files: Dictionary) -> void:
		files["dialogues/ana.json"].nodes[1].options = [
			{"text": "Comprar.", "effects": [{"open_shop": "bazaar"}]}, {"text": "Tchau."}
		]
	)
	GameEvents.publish(GameEvent.DIALOGUE_REQUESTED, {"npc": "ana", "dialogue": "ana", "player": 0})
	await wait_frames(2)
	await press(0, JOY_BUTTON_DPAD_DOWN)
	await press(0, JOY_BUTTON_A, 2)
	check(not _world.get_node("AdventureUi/DialogueBox").visible, "a conversa acaba")
	check(_world.get_node("AdventureUi/ShopWindow").visible, "e a loja abre")


func test_treasure_is_shared_by_everyone() -> void:
	await _open([0, 1])
	_give([
		{"id": "ring_of_protection", "count": 1}, {"id": "healing_potion", "count": 2},
		{"id": "key", "count": 1},
	])
	await wait_frames(30)
	var window: LootWindow = _world.get_node("AdventureUi/LootWindow")
	check(window.visible and window._shares.size() == 3, "o anel e cada poção; a chave, não")
	await press(0, JOY_BUTTON_DPAD_RIGHT)
	await press(1, JOY_BUTTON_DPAD_RIGHT)
	await press(1, JOY_BUTTON_A)
	await press(0, JOY_BUTTON_DPAD_RIGHT)
	await press(1, JOY_BUTTON_DPAD_DOWN, 2)
	await press(0, JOY_BUTTON_A)
	check(not window.visible, "dividido")
	check(_story.get_hero(1).pack.has("ring_of_protection"), "o anel, para quem os dois escolheram")
	check(_story.get_hero(0).pack.count("healing_potion") == 2, "uma poção para o primeiro")
	check(_story.goods.get_bag(PartyGoods.GROUP).count("healing_potion") == 1, "a outra espera")
	check(_story.goods.get_bag(PartyGoods.GROUP).has("key"), "a chave é de todos")


func test_treasure_too_heavy_is_offered_again() -> void:
	await _open([0, 1])
	_story.get_hero(0).pack.add("plate", 3)
	_give([{"id": "plate", "count": 1}, {"id": "agate", "count": 1}])
	await wait_frames(30)
	var window: LootWindow = _world.get_node("AdventureUi/LootWindow")
	await press(0, JOY_BUTTON_DPAD_RIGHT)
	await press(0, JOY_BUTTON_DPAD_DOWN)
	await press(0, JOY_BUTTON_DPAD_RIGHT)
	await press(0, JOY_BUTTON_DPAD_DOWN)
	await press(0, JOY_BUTTON_A)
	check(window.visible and window._shares.size() == 1, "só a armadura volta")
	check("peso" in window.get_node("%MessageLabel").text, "e diz por quê")
	check(_story.get_hero(0).pack.has("agate"), "o resto foi entregue")
	check(_story.goods.count("plate") == 4, "nada se perde")
	await press(0, JOY_BUTTON_DPAD_DOWN)
	await press(0, JOY_BUTTON_A)
	check(not window.visible, "deixar com o grupo também serve")


func test_lone_hero_is_not_asked() -> void:
	await _open([0])
	_give([{"id": "agate", "count": 1}])
	await wait_frames(30)
	check(not _world.get_node("AdventureUi/LootWindow").visible, "sem ninguém para dividir")
	check(_story.get_hero(0).pack.has("agate"), "já na mochila")


func test_mouse_works_for_player_one() -> void:
	await _open([InputDevice.KEYBOARD])
	await press_key(KEY_I)
	var window := _get_inventory()
	var cells := window.get_node("%Cells")
	await click(cells.get_child(1))
	check(window._cursor == 1, "um clique escolhe")
	await click(cells.get_child(1))
	check(window._focus == ShelfWindow.Focus.ACTIONS, "outro abre as ações")
	await click(window.get_node("%Tabs").get_child(4))
	check(window._tab == InventoryWindow.Tab.GROUP, "as abas também")


## Qualquer item, com as ações abertas, na mochila de qualquer classe, cabe na tela.
func test_every_item_fits_the_window() -> void:
	for class_id: String in ["warrior", "mage", "rogue", "cleric"]:
		await _open([0, 1], Callable(), class_id)
		_story.goods.counts_weight = false
		var pack := _story.get_hero(0).pack
		pack.clear()
		for item_id in ItemCatalog.get_ids():
			if not ItemCatalog.find(item_id).is_essential():
				pack.add(item_id, mini(2, ItemCatalog.find(item_id).stack))
		await press(0, JOY_BUTTON_X)
		var window := _get_inventory()
		await wait_frames(2)
		var normal := window.get_global_rect()
		check(_SAFE_AREA.encloses(normal), "janela: %s" % normal)
		for index in window._entries.size():
			window._focus = ShelfWindow.Focus.CELLS
			window._cursor = index
			window._refresh_selection()
			await wait_frames(1)
			_check_size(window, normal, window._entries[index].item)
			window._confirm()
			await wait_frames(1)
			_check_size(window, normal, window._entries[index].item + ", ações")


func _check_size(window: ShelfWindow, normal: Rect2, what: String) -> void:
	var needed := window.get_combined_minimum_size()
	check(needed.y <= normal.size.y and needed.x <= normal.size.x, "%s: %s" % [what, needed])


func _open(devices: Array[int], change := Callable(), class_id := "warrior") -> void:
	_world = await open_fixture(devices, change)
	_story = _world.get_node("Story")
	var names := ["A", "B", "C", "D"]
	for player: int in _story.heroes:
		_story.heroes[player] = create_sheet_as(
			class_id, "human", {"strength": 14, "constitution": 14, "dexterity": 13}
		)
		_story.heroes[player].character_name = names[player]
	await finish_narrations(_world)


func _get_inventory() -> InventoryWindow:
	return _world.get_node("AdventureUi/InventoryWindow")


func _give(items: Array) -> void:
	_story.apply([{
		"id": str(randi()), "reward": {"text": "", "gold": 0, "experience": 0, "items": items}
	}])


## Leva o cursor do jogador 1 ao item, pelos botões.
func _select(item_id: String) -> void:
	var window := _get_inventory()
	var target := window._entries.find_custom(
		func(entry: Dictionary) -> bool: return entry.item == item_id
	)
	check(target >= 0, "%s está na aba" % item_id)
	await press(0, JOY_BUTTON_DPAD_RIGHT, target - window._cursor)
	check(window._cursor == target, "cursor em %s" % item_id)


func _go_to_action(title: String) -> void:
	var window := _get_inventory()
	for _step in window._actions.size():
		if window._actions[window._action_cursor].title == title:
			return
		await press(0, JOY_BUTTON_DPAD_DOWN)
	check(false, "há a ação '%s'" % title)


## Abre as ações do item escolhido e confirma a de título `title`.
func _run(title: String) -> void:
	await press(0, JOY_BUTTON_A)
	await _go_to_action(title)
	await press(0, JOY_BUTTON_A)


func _find_text(node: Node, text: String) -> bool:
	for label: Node in node.find_children("*", "Label", true, false):
		if label.text == text and label.is_visible_in_tree():
			return true
	return false
