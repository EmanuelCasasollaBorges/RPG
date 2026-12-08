extends TestSuite
## O que o grupo carrega: trocas, uso fora da luta, recompensas, lojas e o que a história sabe disso.

const _GROUP := PartyGoods.GROUP

var _story: Story
var _events: Array[GameEvent] = []


func _ready() -> void:
	GameEvents.published.connect(func(event: GameEvent) -> void: _events.append(event))


func _exit_tree() -> void:
	ItemCatalog.open_campaign({})
	CampaignFixture.clear()


func test_giving_moves_items_without_copying() -> void:
	_begin(2)
	var first := _pack(0)
	var second := _pack(1)
	var potions := first.find("healing_potion")
	check(_story.goods.give(0, potions, "healing_potion", 1, 1) == "", "dá a poção")
	check(not first.has("healing_potion") and second.count("healing_potion") == 2, "mudou de mãos")
	check(_last(GameEvent.ITEM_GIVEN).data.to == 1, "e a história soube")
	check(
		_story.goods.give(0, potions, "healing_potion", 1, 1) == "Isso não está mais aí.",
		"o segundo aperto não dá outra"
	)
	check(second.count("healing_potion") == 2, "nada se repetiu")
	check(_story.goods.give(1, 0, second.peek(0).item, 1, 1) != "", "para si mesmo")
	check(_story.goods.give(1, 0, second.peek(0).item, 1, 3) != "", "para quem não está")
	check(_story.goods.give(1, 0, second.peek(0).item, 99, 0) != "", "mais do que tem")


func test_two_players_cannot_take_the_same_treasure() -> void:
	_begin(2)
	_story.apply([_reward("chest", {"items": [{"id": "ring_of_protection", "count": 1}]})])
	var stash := _story.goods.get_bag(_GROUP)
	check(stash.count("ring_of_protection") == 1, "espera a divisão na bolsa do grupo")
	check(_story.goods.give(_GROUP, 0, "ring_of_protection", 1, 0) == "", "o primeiro leva")
	check(_story.goods.give(_GROUP, 0, "ring_of_protection", 1, 1) != "", "o outro chega tarde")
	check(_story.goods.count("ring_of_protection") == 1, "um anel só")


func test_rewards_arrive_once() -> void:
	_begin(2)
	var gift := _reward("gift", {"gold": 7, "items": [{"id": "apple", "count": 3}]})
	_story.apply([gift])
	_story.apply([gift])
	check(_story.goods.purse.copper == 700, "7 peças de ouro")
	check(_story.goods.count("apple") == 3, "três maçãs")


func test_lone_hero_keeps_what_fits() -> void:
	_begin(1)
	_story.apply([_reward("gift", {"items": [{"id": "agate", "count": 2}, {"id": "key", "count": 1}]})])
	check(_pack(0).count("agate") == 2, "direto na mochila")
	check(_story.goods.get_bag(_GROUP).has("key"), "a chave é do grupo, mesmo de um só")
	_pack(0).add("plate", 3)
	_story.apply([_reward("armory", {"items": [{"id": "plate", "count": 1}]})])
	check(_story.goods.get_bag(_GROUP).has("plate"), "o que não cabe espera")


func test_essential_items_belong_to_everyone() -> void:
	_begin(2)
	_story.apply([_reward("gift", {"items": [{"id": "key", "count": 1}]})])
	var goods := _story.goods
	check(goods.give(_GROUP, 0, "key", 1, 0) == "É do grupo inteiro.", "ninguém leva")
	check(goods.discard(_GROUP, 0, "key", 1) != "", "ninguém joga fora")
	check(_story.market.sell("bazaar", _GROUP, 0, "key") != "", "ninguém vende")
	check(goods.get_bag(_GROUP).has("key"), "continua lá")
	check(_story.is_met([_condition({"item": "key"})]), "vale para o grupo")
	check(_story.is_met([_condition({"item": "key"})], _story.heroes[1]), "e para cada um")


func test_weight_has_a_limit_the_campaign_can_lift() -> void:
	_begin(2)
	var goods := _story.goods
	var hero := _story.get_hero(0)
	check(hero.get_capacity() == hero.sheet.get_attribute(Attributes.STRENGTH) * 7500, "15 libras")
	_story.goods.get_bag(1).add("plate", 4)
	var index := _pack(1).find("plate")
	var given := 0
	while goods.give(1, _pack(1).find("plate"), "plate", 1, 0) == "":
		given += 1
	check(given < 4 and goods.get_room(0) < ItemCatalog.find("plate").weight, "até onde aguenta")
	check("peso" in goods.give(1, _pack(1).find("plate"), "plate", 1, 0), "e diz o motivo")
	check(index >= 0, "havia o que dar")
	goods.counts_weight = false
	check(goods.give(1, _pack(1).find("plate"), "plate", 1, 0) == "", "sem a regra, cabe")
	check(not _load_campaign({"carry_limit": false}).has_carry_limit, "a campanha escolhe")


func test_discarding_is_final() -> void:
	_begin(1)
	var index := _pack(0).find("handaxe")
	check(_story.goods.discard(0, index, "handaxe", 1) == "", "uma machadinha")
	check(_pack(0).count("handaxe") == 1, "sobra a outra")
	check(_count(GameEvent.ITEM_DISCARDED) == 1, "um aviso")


func test_equipping_swaps_with_the_pack() -> void:
	_begin(1)
	var sheet := _story.heroes[0]
	var before := _count_everything()
	check(_equip(0, "handaxe") == "", "machadinha na mão")
	check(sheet.equipment.get_item(Equipment.MAIN_HAND).id == "handaxe", "no lugar da espada")
	check(_pack(0).has("longsword"), "que foi guardada")
	check(_equip(0, "torch") == "Não é de equipar.", "tocha não")
	check(_story.goods.unequip(0, Equipment.OFF_HAND) == "", "tira o escudo")
	check(sheet.get_armor_class() == 16, "só a malha")
	check(_story.goods.unequip(0, Equipment.OFF_HAND) != "", "já tirou")
	check(_count_everything() == before, "nada surgiu nem sumiu")
	check(_count(GameEvent.EQUIPMENT_CHANGED) == 2, "duas mudanças")


func test_magic_items_change_the_defenses_of_the_match() -> void:
	_begin(1)
	var vitality := _story.get_hero(0).vitality
	vitality.conditions.add(Conditions.POISONED, "x")
	_pack(0).add("periapt_against_poison")
	_pack(0).add("ring_of_fire_resistance")
	check(_equip(0, "periapt_against_poison") == "", "pingente")
	check(not vitality.conditions.has(Conditions.POISONED), "o veneno acaba")
	check(not vitality.conditions.add(Conditions.POISONED, "y"), "e não volta")
	check(vitality.take([Damage.new(5, Damage.POISON)]) == 0, "nem fere")
	check(_equip(0, "ring_of_fire_resistance") == "", "anel")
	check(vitality.take([Damage.new(5, Damage.FIRE)]) == 2, "metade do fogo")
	_story.goods.unequip(0, Equipment.LEFT_RING)
	check(vitality.take([Damage.new(4, Damage.FIRE)]) == 4, "sem o anel, inteiro")


func test_potions_work_outside_the_battle() -> void:
	_begin(2)
	_story.dice = DiceRoller.new(LoadedDice.new([4, 3]))
	var friend := _story.get_hero(1).vitality
	var index := _pack(0).find("healing_potion")
	check(_use(0, index, 1) == "Não faria efeito agora.", "ninguém está ferido")
	check(_pack(0).has("healing_potion"), "e a poção continua")
	hurt(friend, 1)
	check(_use(0, index, 1) == "", "dá de beber")
	check(friend.hit_points == 10, "4+3+2: %d" % friend.hit_points)
	check(_last(GameEvent.ITEM_USED).data.results[0].amount == 9, "a história conta quanto")
	check(_use(0, index, 1) != "", "acabou")


func test_shop_trades_gold_for_items() -> void:
	_begin(1)
	var market := _story.market
	check(
		market.buy("bazaar", 0, "healing_potion") == "Falta ouro.", "sem dinheiro, nada feito"
	)
	_story.goods.purse.add(10_000)
	var goods := market.list_goods("bazaar")
	check(goods.map(func(good: Dictionary) -> String: return good.item) == [
		"torch", "healing_potion", "apple"
	], "prateleira: %s" % [goods])
	check(goods[0].count == ShopStock.UNLIMITED and goods[2].price == 10, "quantidade e preço")
	check(market.buy("bazaar", 0, "healing_potion", 2) == "", "duas poções")
	check(_story.goods.purse.copper == 0 and _pack(0).count("healing_potion") == 3, "100 de ouro")
	check(market.buy("bazaar", 0, "healing_potion") == "Não está à venda.", "acabaram")
	check(market.buy("bazaar", 0, "plate") == "Não está à venda.", "nunca teve")
	check(market.buy("bazaar", 0, "torch", 0) != "" and market.buy("bazaar", 0, "torch", -5) != "",
		"quantidades sem sentido")
	check(_story.goods.purse.copper == 0, "nada mudou")


func test_selling_pays_half_and_never_twice() -> void:
	_begin(2)
	var market := _story.market
	var index := _pack(0).find("handaxe")
	check(market.get_offer("bazaar", "handaxe") == 250, "metade do preço")
	check(market.get_offer("bazaar", "fang") == 200, "tesouro vale inteiro")
	check(market.get_offer("bazaar", "torch") == 0, "não compra ferramentas")
	check(market.sell("bazaar", 0, index, "handaxe", 2) == "", "as duas")
	check(_story.goods.purse.copper == 500, "5 de ouro")
	check(market.sell("bazaar", 0, index, "handaxe", 2) != "", "já foram")
	check(_story.goods.purse.copper == 500, "e não rendem de novo")
	check(market.buy("bazaar", 1, "handaxe") == "", "dá para comprar de volta")
	check(_story.goods.purse.copper == 0, "pelo preço inteiro")
	check(market.sell("bazaar", 0, _pack(0).find("torch"), "torch") == "Esta loja não compra isso.",
		"o que ela não quer")


func test_shop_follows_the_story() -> void:
	_begin(1, {"shops/bazaar.json": {
		"id": "bazaar", "name": "Bazar", "npc": "ana",
		"stock": [
			{"item": "healing_potion", "count": 1},
			{"item": "longsword_1", "count": 1, "if": [{"flag": "has_key"}]},
		],
		"prices": [
			{"text": "Amiga de Ana", "percent": -20, "if": [{"flag": "has_key"}]},
		],
	}})
	var market := _story.market
	check(market.list_goods("bazaar").size() == 1, "a espada ainda não")
	check(market.get_price("bazaar", "healing_potion") == 5000, "preço do catálogo")
	_story.apply([{"set_flag": "has_key"}])
	check(market.list_goods("bazaar").size() == 2, "agora sim")
	check(market.get_price("bazaar", "healing_potion") == 4000, "20%% a menos")
	check(market.list_price_rules("bazaar")[0].text == "Amiga de Ana", "e diz por quê")
	_story.goods.purse.add(4000)
	market.buy("bazaar", 0, "healing_potion")
	check(market.list_goods("bazaar").size() == 1, "vendida")
	_story.apply([{"restock": "bazaar"}])
	check(market.list_goods("bazaar").size() == 2, "reposta, só quando a história manda")


func test_story_sees_items_and_gold() -> void:
	_begin(2)
	var rope := _condition({"item": "shortbow"})
	check(not _story.is_met([rope]), "ninguém tem")
	_pack(1).add("shortbow")
	check(_story.is_met([rope]), "alguém tem")
	check(_story.is_met([rope], _story.heroes[1]), "quem tem")
	check(not _story.is_met([rope], _story.heroes[0]), "quem não tem")
	check(not _story.is_met([{"gold": 1}]), "sem ouro")
	_story.goods.purse.add(1250)
	check(_story.is_met([{"gold": 12}]) and not _story.is_met([{"gold": 13}]), "12 e meia")
	_story.apply([{"pay": 12}])
	check(_story.goods.purse.copper == 50, "paga 12")
	_story.apply([{"pay": 12}])
	check(_story.goods.purse.copper == 50, "nunca fica devendo")
	_story.apply([{"take_item": "healing_potion", "count": 5}])
	check(_story.goods.count("healing_potion") == 0, "entrega o que tem")


func test_tools_only_help_who_carries_them() -> void:
	_begin(1, {"checks/lock.json": {
		"id": "lock", "name": "Fechadura", "text": "Abra.", "difficulty": 10,
		"attribute": "dexterity", "tool": "thieves_tools", "success_text": "Abriu.",
		"failure_text": "Emperrou.", "when": {"event": "object_used", "object": "box"},
	}}, "rogue")
	var bonus := _get_lock_bonus()
	_pack(0).remove("thieves_tools")
	check(_get_lock_bonus() == bonus - 2, "sem as ferramentas, sem a proficiência")


func test_long_rest_needs_food_to_ease_exhaustion() -> void:
	_begin(2)
	for player in 2:
		_story.get_hero(player).vitality.conditions.exhaustion = 1
		_pack(player).remove("rations", 2)
	_pack(0).add("bread")
	_story.apply([{"rest": "long", "id": "camp", "meal": false}])
	var rested: Array = _last(GameEvent.HEROES_RESTED).data.healed
	check(rested[0].food == "bread" and rested[1].food == "", "um pão para dois: %s" % [rested])
	check(_story.get_hero(0).vitality.conditions.exhaustion == 0, "quem comeu descansa")
	check(_story.get_hero(1).vitality.conditions.exhaustion == 1, "quem não comeu continua exausto")
	check(not _pack(0).has("bread"), "o pão foi comido")
	_story.apply([{"rest": "long", "id": "inn", "meal": true}])
	check(_story.get_hero(1).vitality.conditions.exhaustion == 0, "com a ceia servida, descansa")


func test_restore_brings_everything_back() -> void:
	_begin(2)
	_story.goods.purse.add(6000)
	var saved := _story.save()
	var before := _count_everything()
	check(PlainData.is_plain(saved), "só dados simples")
	_story.market.buy("bazaar", 0, "healing_potion")
	_equip(0, "handaxe")
	_story.goods.discard(1, 0, _pack(1).peek(0).item, 1)
	check(_count_everything() != before, "muita coisa mudou")
	_story.restore(JSON.parse_string(JSON.stringify(saved)))
	check(_count_everything() == before, "e tudo voltou")
	check(_story.goods.purse.copper == 6000, "com o ouro")
	check(_story.market.list_goods("bazaar")[1].count == 2, "e a loja cheia")
	check(_story.heroes[0].equipment.get_item(Equipment.MAIN_HAND).id == "longsword", "e a espada")


func test_party_starts_with_the_gold_of_the_campaign() -> void:
	_begin(3, {}, "warrior", {"gold": 15})
	GameEvents.publish(GameEvent.ADVENTURE_STARTED, {"campaign": "test"})
	check(_story.goods.purse.copper == 4500, "15 de cada um")


func test_random_trades_keep_the_world_whole() -> void:
	_begin(3)
	_story.goods.purse.add(50_000)
	var generator := RandomNumberGenerator.new()
	generator.seed = 7
	var market := _story.market
	for _step in 1500:
		var player := generator.randi_range(0, 2)
		var bag := _story.goods.get_bag(player)
		var index := generator.randi_range(-1, bag.get_size())
		var item: String = bag.peek(index).get("item", "torch")
		var amount := generator.randi_range(-1, 4)
		var gold := _story.goods.purse.copper
		var counts := _count_everything()
		match generator.randi_range(0, 4):
			0:
				_story.goods.give(player, index, item, amount, generator.randi_range(-1, 3))
				check(_count_everything() == counts, "dar não muda o total")
			1:
				_story.goods.equip(player, index, item)
				check(_count_everything() == counts, "equipar não muda o total")
			2:
				var slot: String = Equipment.SLOTS[generator.randi_range(0, 8)]
				_story.goods.unequip(player, slot)
				check(_count_everything() == counts, "tirar não muda o total")
			3:
				var problem := market.sell("bazaar", player, index, item, amount)
				var gain := 0 if problem != "" else market.get_offer("bazaar", item) * amount
				check(_story.goods.purse.copper == gold + gain, "a venda paga o combinado")
			4:
				var good: String = ["torch", "apple", "healing_potion"][generator.randi_range(0, 2)]
				var price := market.get_price("bazaar", good) * amount
				var problem := market.buy("bazaar", player, good, amount)
				check(
					_story.goods.purse.copper == gold - (price if problem == "" else 0),
					"a compra custa o combinado"
				)
		check(_story.goods.purse.copper >= 0, "o ouro nunca fica negativo")


func test_validator_knows_items_and_shops() -> void:
	var cases: Array[Array] = [
		[{"maps/village.json": {"loot": {"items": [{"id": "ghost"}]}}}, "não existe o item 'ghost'"],
		[{"shop": {"npc": "nobody"}}, "nobody"],
		[{"shop": {"stock": [{"item": "ghost"}]}}, "não existe o item 'ghost'"],
		[{"shop": {"stock": [{"item": "torch"}, {"item": "torch"}]}}, "duas vezes"],
		[{"shop": {"stock": [{"item": "key"}]}}, "precisa de 'price'"],
		[{"shop": {"buys": ["key"]}}, "ninguém vende"],
		[{"shop": {"prices": [{"text": "x", "percent": -10, "if": [{"class": "mage"}]}]}}, "prices"],
		[{"option": {"effects": [{"pay": 5}]}}, "precisa exigir 'gold'"],
		[{"node": {"effects": [{"pay": 5}]}}, "'pay' só vale em uma resposta"],
		[{"option": {"effects": [{"open_shop": "mall"}]}}, "mall"],
		[{"option": {"if": [{"item": "fang"}]}}, "nada entrega o item 'fang'"],
		[{"item": {"id": "torch"}}, "o jogo já tem um item"],
		[{"npc": {"equipment": {"armor": "torch"}}}, "não serve em 'armor'"],
	]
	for case in cases:
		var found := _find_problems(case[0])
		check(found.size() > 0 and case[1] in "\n".join(found), "%s: %s" % [case[1], found])
	check(_find_problems({}).is_empty(), "a original está certa")
	var paying := _find_problems({"option": {"if": [{"gold": 5}], "effects": [{"pay": 5}]}})
	check(paying.is_empty(), "pagar com o ouro conferido: %s" % [paying])


func _find_problems(change: Dictionary) -> Array[String]:
	var files := CampaignFixture.create_files()
	if change.has("maps/village.json"):
		files["maps/village.json"].entities[1].merge(change["maps/village.json"], true)
	if change.has("shop"):
		files["shops/bazaar.json"].merge(change.shop, true)
	if change.has("option"):
		files["dialogues/ana.json"].nodes[0].options[1].merge(change.option, true)
	if change.has("node"):
		files["dialogues/ana.json"].nodes[1].merge(change.node, true)
	if change.has("item"):
		files["items/all.json"][0].merge(change.item, true)
	if change.has("npc"):
		files["npcs/ana.json"].merge(change.npc, true)
	CampaignFixture.save(files)
	var loader := CampaignLoader.new()
	loader.load_from(CampaignFixture.DIRECTORY)
	return loader.problems


func _load_campaign(fields: Dictionary, files := {}) -> Campaign:
	return CampaignFixture.load_changed(func(originals: Dictionary) -> void:
		originals["campaign.json"].merge(fields, true)
		originals.merge(files, true)
	)


func _begin(
	count: int, files := {}, class_id := "warrior", fields := {}
) -> void:
	if is_instance_valid(_story):
		_story.free()
	_story = Story.new()
	_story.campaign = _load_campaign(fields, files)
	for player in count:
		_story.heroes[player] = create_sheet_as(
			class_id, "human", {"strength": 14, "constitution": 14, "dexterity": 13}
		)
		_story.heroes[player].character_name = "Herói %d" % player
	add_child(_story)
	_events.clear()


func _reward(id: String, reward: Dictionary) -> Dictionary:
	return {
		"id": id,
		"reward": {"text": "", "gold": 0, "experience": 0, "items": []}.merged(reward, true),
	}


func _condition(condition: Dictionary) -> Dictionary:
	return {"count": 1, "is": true}.merged(condition)


func _pack(player: int) -> Inventory:
	return _story.get_hero(player).pack


func _equip(player: int, item: String) -> String:
	return _story.goods.equip(player, _pack(player).find(item), item)


func _use(player: int, index: int, target: int) -> String:
	return _story.goods.use(player, index, "healing_potion", target, _story.dice)


func _get_lock_bonus() -> int:
	return CheckLog.new(_story).create_session("lock", 0).get_test(0).get_total_modifier()


func _count_everything() -> Dictionary:
	var counts := {}
	var bags: Array = [_story.goods.get_bag(_GROUP)]
	for hero: Hero in _story.get_party().values():
		bags.append(hero.pack)
		for item in hero.sheet.equipment.get_items():
			counts[item.id] = counts.get(item.id, 0) + 1
	for bag: Inventory in bags:
		for stack in bag.get_stacks():
			counts[stack.item] = counts.get(stack.item, 0) + stack.count
	return counts


func _count(type: String) -> int:
	return _events.filter(func(event: GameEvent) -> bool: return event.type == type).size()


func _last(type: String) -> GameEvent:
	return _events.filter(func(event: GameEvent) -> bool: return event.type == type)[-1]
