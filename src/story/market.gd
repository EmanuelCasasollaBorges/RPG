class_name Market
extends RefCounted
## Lojas da partida: o que há em cada uma, por quanto, e a troca por ouro.
##
## Os preços vêm do catálogo e das regras que a campanha escreveu. Comprar e vender acontecem
## inteiros ou não acontecem.

## Limites dos descontos e aumentos somados, em porcentagem.
const _LIMITS: Array[int] = [-50, 100]
## Quanto uma loja paga pelo que é usado, em porcentagem do preço (SRD, p. 62).
const _USED_PERCENT := 50
## Joias, obras e mercadorias valem sempre o preço inteiro (SRD, p. 62).
const _KEEPS_VALUE: Array[String] = [ItemSchema.TREASURE, ItemSchema.MATERIAL]

var _story: Story
var _stocks: Dictionary[String, ShopStock] = {}


func _init(story: Story) -> void:
	_story = story


## O que está à venda agora: `item`, `count`, que pode ser `ShopStock.UNLIMITED`, e `price`.
func list_goods(shop_id: String) -> Array[Dictionary]:
	var goods: Array[Dictionary] = []
	for item_id in _get_stock(shop_id).list_items():
		if _is_offered(shop_id, item_id):
			goods.append({
				"item": item_id, "count": _get_stock(shop_id).count(item_id),
				"price": get_price(shop_id, item_id),
			})
	return goods


## Preço de um, já com os descontos e aumentos. Nada é de graça.
func get_price(shop_id: String, item_id: String) -> int:
	var price := ItemCatalog.find(item_id).value
	var good := _find_good(shop_id, item_id)
	if not good.is_empty() and good.price > 0:
		price = good.price
	var percent := 0
	for rule in list_price_rules(shop_id):
		percent += rule.percent
	percent = clampi(percent, _LIMITS[0], _LIMITS[1])
	return maxi(ceili(price * (100 + percent) / 100.0), 1)


## Regras de preço que valem agora, com `text` e `percent`.
func list_price_rules(shop_id: String) -> Array:
	return _get_shop(shop_id).prices.filter(
		func(rule: Dictionary) -> bool: return _story.is_met(rule["if"])
	)


## Quanto a loja paga por um, ou 0 se não comprar esse tipo de coisa.
func get_offer(shop_id: String, item_id: String) -> int:
	var item := ItemCatalog.find(item_id)
	if item.is_essential() or item.category not in _get_shop(shop_id).buys:
		return 0
	@warning_ignore("integer_division")
	return item.value if item.category in _KEEPS_VALUE else item.value * _USED_PERCENT / 100


func find_buy_problem(shop_id: String, player: int, item_id: String, amount: int) -> String:
	if amount < 1 or not _is_offered(shop_id, item_id):
		return "Não está à venda."
	if not _get_stock(shop_id).has(item_id, amount):
		return "A loja não tem tantos."
	if get_price(shop_id, item_id) * amount > _story.goods.purse.copper:
		return "Falta ouro."
	var weight := ItemCatalog.find(item_id).weight * amount
	if _story.goods.counts_weight and weight > _story.goods.get_room(player):
		return "%s não aguenta tanto peso." % _story.heroes[player].character_name
	return ""


## Compra com o ouro do grupo. O item vai para a mochila de quem compra.
func buy(shop_id: String, player: int, item_id: String, amount := 1) -> String:
	var problem := find_buy_problem(shop_id, player, item_id, amount)
	if not problem.is_empty():
		return problem
	var price := get_price(shop_id, item_id) * amount
	_story.goods.purse.pay(price)
	_get_stock(shop_id).take(item_id, amount)
	_story.goods.get_bag(player).add(item_id, amount)
	GameEvents.publish(GameEvent.ITEM_BOUGHT, {
		"shop": shop_id, "item": item_id, "count": amount, "price": price, "player": player
	})
	return ""


func find_sell_problem(
	shop_id: String, owner: int, index: int, item_id: String, amount: int
) -> String:
	var stack := _story.goods.get_bag(owner).peek(index)
	if stack.is_empty() or stack.item != item_id or amount < 1 or stack.count < amount:
		return "Isso não está mais aí."
	if ItemCatalog.find(item_id).is_essential():
		return "Pode fazer falta na história."
	if get_offer(shop_id, item_id) == 0:
		return "Esta loja não compra isso."
	if stack.charges < ItemCatalog.find(item_id).charges:
		return "Já foi usado demais para vender."
	return ""


## Vende algo de um herói ou da bolsa comum. O ouro é do grupo, e a loja passa a ter o item.
func sell(shop_id: String, owner: int, index: int, item_id: String, amount := 1) -> String:
	var problem := find_sell_problem(shop_id, owner, index, item_id, amount)
	if not problem.is_empty():
		return problem
	var price := get_offer(shop_id, item_id) * amount
	_story.goods.get_bag(owner).take(index, amount)
	_get_stock(shop_id).put(item_id, amount)
	_story.goods.purse.add(price)
	GameEvents.publish(GameEvent.ITEM_SOLD, {
		"shop": shop_id, "item": item_id, "count": amount, "price": price, "player": owner
	})
	return ""


## Enche de novo as prateleiras.
func restock(shop_id: String) -> void:
	_get_stock(shop_id).fill(_get_shop(shop_id).stock)


func to_dict() -> Dictionary:
	var stocks := {}
	for shop_id in _stocks:
		stocks[shop_id] = _stocks[shop_id].to_dict()
	return stocks


func load_dict(data: Dictionary) -> void:
	_stocks.clear()
	for shop_id: String in data:
		_get_stock(shop_id).load_dict(data[shop_id])


func _get_shop(shop_id: String) -> Dictionary:
	return _story.campaign.shops[shop_id]


func _get_stock(shop_id: String) -> ShopStock:
	if not _stocks.has(shop_id):
		_stocks[shop_id] = ShopStock.new(_get_shop(shop_id).stock)
	return _stocks[shop_id]


func _find_good(shop_id: String, item_id: String) -> Dictionary:
	for good: Dictionary in _get_shop(shop_id).stock:
		if good.item == item_id:
			return good
	return {}


## O que a loja já tinha pode esperar a história. O que os jogadores venderam está sempre à venda.
func _is_offered(shop_id: String, item_id: String) -> bool:
	if not _get_stock(shop_id).has(item_id):
		return false
	var good := _find_good(shop_id, item_id)
	return good.is_empty() or _story.is_met(good["if"])
