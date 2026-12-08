class_name ShopWindow
extends ShelfWindow
## Balcão de uma loja: comprar com o ouro do grupo e vender o que é de quem negocia ou do grupo.

enum Tab { BUY, SELL }

const _TAB_NAMES: Array[String] = ["Comprar", "Vender"]
const _MAX_AMOUNT := 99

var _shop_id := ""

@onready var _merchant := HeroFigure.new()
@onready var _merchant_label: Label = _create_label(&"InkTitleLabel", 23)
@onready var _rules_label: Label = _create_label(&"InkLabel", 18)
@onready var _hero_side := HeroSide.new(false)


func _ready() -> void:
	super()
	_merchant.custom_minimum_size.y = 128.0
	for control: Control in [_merchant_label, _merchant, _rules_label, _hero_side]:
		_side.add_child(control)
	_rules_label.size_flags_vertical = Control.SIZE_EXPAND_FILL


func open(story: Story, shop_id: String, slot: PlayerSlot) -> void:
	_shop_id = shop_id
	var shop: Dictionary = story.campaign.shops[shop_id]
	_merchant_label.text = shop.name
	_merchant.display(story.campaign.create_npc_sheet(shop.npc))
	_open_for(story, slot)


func _get_hint(confirm: String) -> String:
	if _focus == Focus.ACTIONS:
		return "Esquerda e direita: quantidade    %s: confirmar    %s: voltar" % [
			confirm, _get_button_names(MenuInput.Command.BACK)
		]
	return "%s: escolher    %s e %s: comprar ou vender    %s: sair" % [
		confirm, _get_button_names(MenuInput.Command.PREVIOUS),
		_get_button_names(MenuInput.Command.NEXT), _get_button_names(MenuInput.Command.BACK),
	]


func _get_tab_names() -> Array[String]:
	return _TAB_NAMES


func _get_grid() -> Vector2i:
	return Vector2i(1, 9)


func _get_empty_text() -> String:
	return "As prateleiras estão vazias." if _tab == Tab.BUY else "Nada que esta loja compre."


func _list_entries() -> Array[Dictionary]:
	var entries: Array[Dictionary] = []
	if _tab == Tab.BUY:
		for good in _story.market.list_goods(_shop_id):
			entries.append({
				"item": good.item, "count": good.count, "price": good.price, "index": -1,
				"charges": ItemCatalog.find(good.item).charges, "owner": _slot.index,
			})
		return entries
	for owner: int in [_slot.index, PartyGoods.GROUP]:
		var stacks := _story.goods.get_bag(owner).get_stacks()
		for index in stacks.size():
			var price := _story.market.get_offer(_shop_id, stacks[index].item)
			if price > 0:
				entries.append(stacks[index].merged({
					"owner": owner, "index": index, "price": price
				}))
	return entries


func _show_entry(entry: Dictionary, is_short: bool) -> void:
	(_details as ItemDetails).show_item(
		ItemCatalog.find(entry.item), _get_hero(), entry.charges, is_short
	)


func _create_cell(entry: Dictionary) -> Control:
	var row: MenuRow = _ROW_SCENE.instantiate()
	row.ready.connect(_fill_row.bind(row, entry), CONNECT_ONE_SHOT)
	return row


func _fill_row(row: MenuRow, entry: Dictionary) -> void:
	var item := ItemCatalog.find(entry.item)
	row.custom_minimum_size.y = 42.0
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.set_icon(load(item.get_icon_path()))
	var title := item.name
	if entry.count > 1 or (_tab == Tab.BUY and entry.count == 1):
		title += " ×%d" % entry.count
	if entry.owner == PartyGoods.GROUP:
		title += " (grupo)"
	row.set_title(title)
	row.set_total(Purse.describe(entry.price))
	row.is_dim = _tab == Tab.BUY and entry.price > _story.goods.purse.copper


func _refresh_side() -> void:
	_hero_side.show_hero(_slot, _get_hero(), _story.goods)
	var rules := PackedStringArray()
	for rule: Dictionary in _story.market.list_price_rules(_shop_id):
		rules.append("%s: %+d%%" % [rule.text, rule.percent])
	_rules_label.text = "\n".join(rules)


func _list_actions(entry: Dictionary) -> Array[ShelfAction]:
	var action := ShelfAction.new(_TAB_NAMES[_tab])
	for number in range(1, _get_limit(entry) + 1):
		action.options.append("%d por %s" % [number, Purse.describe(entry.price * number)])
	var market := _story.market
	var is_buying := _tab == Tab.BUY
	action.find_problem = func(choice: int) -> String:
		if is_buying:
			return market.find_buy_problem(_shop_id, entry.owner, entry.item, choice + 1)
		return market.find_sell_problem(
			_shop_id, entry.owner, entry.index, entry.item, choice + 1
		)
	action.run = func(choice: int) -> String:
		var problem := ""
		if is_buying:
			problem = market.buy(_shop_id, entry.owner, entry.item, choice + 1)
		else:
			problem = market.sell(_shop_id, entry.owner, entry.index, entry.item, choice + 1)
		if problem.is_empty():
			_tell("Negócio fechado!")
		return problem
	return [action]


## Quantos dá para negociar de uma vez.
func _get_limit(entry: Dictionary) -> int:
	if _tab == Tab.SELL:
		return entry.count
	var limit: int = _MAX_AMOUNT if entry.count == ShopStock.UNLIMITED else entry.count
	@warning_ignore("integer_division")
	return clampi(_story.goods.purse.copper / entry.price, 1, limit)


func _create_label(style: StringName, font_size: int) -> Label:
	var label := Label.new()
	label.theme_type_variation = style
	label.add_theme_font_size_override("font_size", font_size)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label
