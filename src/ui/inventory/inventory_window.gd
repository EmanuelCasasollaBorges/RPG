class_name InventoryWindow
extends ShelfWindow
## Mochila de um herói: examinar, equipar, usar, dar, separar e jogar fora. A última aba é a bolsa do
## grupo.

enum Tab { ALL, GEAR, USABLE, OTHER, GROUP }

const _TAB_NAMES: Array[String] = ["Tudo", "Equipar", "Usar", "Outros", "Grupo"]
const _EMPTY_TEXTS: Dictionary[Tab, String] = {
	Tab.ALL: "A mochila está vazia.", Tab.GEAR: "Nada na mochila para equipar.",
	Tab.USABLE: "Nada na mochila para usar.", Tab.OTHER: "Nada de outro tipo na mochila.",
	Tab.GROUP: "A bolsa do grupo está vazia.",
}

## Lugar do equipamento escolhido no painel.
var _gear_slot := Equipment.MAIN_HAND

@onready var _hero_side := HeroSide.new()


func _ready() -> void:
	super()
	_side.add_child(_hero_side)
	_hero_side.gear_clicked.connect(_on_gear_clicked)


func open(story: Story, slot: PlayerSlot) -> void:
	_gear_slot = Equipment.MAIN_HAND
	story.goods.changed.connect(_on_goods_changed)
	_open_for(story, slot)


func _close() -> void:
	_story.goods.changed.disconnect(_on_goods_changed)
	super()


func _get_hint(confirm: String) -> String:
	if _focus == Focus.ACTIONS:
		return "%s: escolher    %s: voltar" % [
			confirm, _get_button_names(MenuInput.Command.BACK)
		]
	return "%s: escolher    %s e %s: abas    %s: organizar    %s: fechar" % [
		confirm, _get_button_names(MenuInput.Command.PREVIOUS),
		_get_button_names(MenuInput.Command.NEXT), _get_button_names(MenuInput.Command.JOURNAL),
		_get_button_names(MenuInput.Command.BACK),
	]


func _get_tab_names() -> Array[String]:
	return _TAB_NAMES


func _get_grid() -> Vector2i:
	return Vector2i(7, 7)


func _get_empty_text() -> String:
	return _EMPTY_TEXTS[_tab as Tab]


func _list_entries() -> Array[Dictionary]:
	var entries: Array[Dictionary] = []
	var stacks := _story.goods.get_bag(_get_owner()).get_stacks()
	for index in stacks.size():
		if _tab in [Tab.ALL, Tab.GROUP] or _get_tab_of(ItemCatalog.find(stacks[index].item)) == _tab:
			entries.append(stacks[index].merged({"owner": _get_owner(), "index": index}))
	return entries


func _show_entry(entry: Dictionary, is_short: bool) -> void:
	(_details as ItemDetails).show_item(
		ItemCatalog.find(entry.item), _get_hero(), entry.charges, is_short
	)


func _create_cell(entry: Dictionary) -> Control:
	var cell := ItemCell.new()
	var item := ItemCatalog.find(entry.item)
	cell.show_item(item, entry.charges if item.charges > 0 else entry.count)
	return cell


func _create_blank() -> Control:
	var cell := ItemCell.new()
	cell.show_blank()
	cell.modulate.a = 0.5
	return cell


func _execute_extra(command: MenuInput.Command) -> void:
	match command:
		MenuInput.Command.INVENTORY:
			_close()
		MenuInput.Command.JOURNAL:
			if _focus != Focus.ACTIONS:
				_story.goods.sort(_get_owner())
				_cursor = 0
				_tell("Tudo em ordem.")
				_refresh()


func _refresh_side() -> void:
	_hero_side.show_hero(_slot, _get_hero(), _story.goods)
	_hero_side.select(_gear_slot if _focus == Focus.SIDE else "")


func _has_side_selection() -> bool:
	return true


func _move_in_side(step: Vector2i) -> bool:
	var index := HeroSide.LAYOUT.find(_gear_slot)
	@warning_ignore("integer_division")
	var place := Vector2i(index % HeroSide.COLUMNS, index / HeroSide.COLUMNS) + step
	if not Rect2i(0, 0, HeroSide.COLUMNS, HeroSide.COLUMNS).has_point(place):
		return step.x < 0 or step.y > 0
	_gear_slot = HeroSide.LAYOUT[place.y * HeroSide.COLUMNS + place.x]
	return true


func _show_side_details() -> void:
	var equipment := _get_hero().sheet.equipment
	var item := equipment.get_item(_gear_slot)
	if item != null:
		(_details as ItemDetails).show_item(item, null, equipment.peek(_gear_slot).charges)
		return
	var held := equipment.get_item(Equipment.MAIN_HAND)
	if _gear_slot == Equipment.OFF_HAND and held != null and held.takes_both_hands():
		_details.show_text(
			Equipment.SLOT_NAMES[_gear_slot], "Ocupada: %s pede as duas mãos." % held.name
		)
	else:
		_details.show_text(Equipment.SLOT_NAMES[_gear_slot], "Nada equipado aqui.")


func _list_side_actions() -> Array[ShelfAction]:
	if _get_hero().sheet.equipment.get_item(_gear_slot) == null:
		return []
	return [ShelfAction.new(
		"Guardar na mochila",
		func(_choice: int) -> String: return _story.goods.unequip(_slot.index, _gear_slot)
	)]


func _list_actions(entry: Dictionary) -> Array[ShelfAction]:
	var item := ItemCatalog.find(entry.item)
	var actions: Array[ShelfAction] = []
	if item.is_essential():
		_tell("É do grupo inteiro: fica guardado até a história pedir.")
		return actions
	var goods := _story.goods
	var amount := ShelfAction.new("Quantos")
	for number in range(1, entry.count + 1):
		amount.options.append(str(number))
	var ask := func(method: Callable, extra := []) -> Callable:
		return func(_choice: int) -> String:
			return method.callv([entry.owner, entry.index, entry.item, amount.choice + 1] + extra)

	if entry.owner == PartyGoods.GROUP:
		actions.append(ShelfAction.new(
			"Pegar", ask.call(goods.give, [_slot.index]),
			ask.call(goods.find_give_problem, [_slot.index])
		))
	else:
		_add_equip_actions(actions, entry, item)
		_add_use_actions(actions, entry, item)
	if entry.count > 1:
		actions.append(amount)
	_add_give_action(actions, entry, amount)
	if entry.owner != PartyGoods.GROUP:
		if _story.heroes.size() > 1:
			actions.append(ShelfAction.new(
				"Deixar com o grupo", ask.call(goods.give, [PartyGoods.GROUP]),
				ask.call(goods.find_give_problem, [PartyGoods.GROUP])
			))
		if entry.count > 1:
			actions.append(ShelfAction.new("Separar", ask.call(goods.split)))
	var discard := ShelfAction.new(
		"Jogar fora", ask.call(goods.discard), ask.call(goods.find_discard_problem)
	)
	discard.is_final = true
	actions.append(discard)
	return actions


func _add_equip_actions(actions: Array[ShelfAction], entry: Dictionary, item: Item) -> void:
	var slots := Equipment.list_slots(item)
	for gear_slot in slots:
		var title := "Equipar"
		if slots.size() > 1:
			title = "Equipar: %s" % _get_slot_name(gear_slot)
		actions.append(ShelfAction.new(
			title,
			func(_choice: int) -> String:
				return _story.goods.equip(entry.owner, entry.index, entry.item, gear_slot),
			func(_choice: int) -> String:
				return _story.goods.find_equip_problem(
					entry.owner, entry.index, entry.item, gear_slot
				)
		))


func _add_use_actions(actions: Array[ShelfAction], entry: Dictionary, item: Item) -> void:
	if item.light > 0:
		actions.append(_create_use_action("Acender", entry, [_slot.index]))
	if item.use.is_empty():
		return
	actions.append(_create_use_action(item.use.verb, entry, [_slot.index]))
	var others := _list_others()
	if item.use.target == "ally" and not others.is_empty():
		actions.append(_create_use_action("Usar em", entry, others))


func _create_use_action(title: String, entry: Dictionary, targets: Array[int]) -> ShelfAction:
	var action := ShelfAction.new(
		title,
		func(choice: int) -> String:
			return _story.goods.use(
				entry.owner, entry.index, entry.item, targets[choice], _story.dice
			),
		func(choice: int) -> String:
			return _story.goods.find_use_problem(
				entry.owner, entry.index, entry.item, targets[choice]
			)
	)
	if targets != [_slot.index]:
		action.options = _get_names(targets)
	return action


func _add_give_action(
	actions: Array[ShelfAction], entry: Dictionary, amount: ShelfAction
) -> void:
	var others := _list_others()
	if others.is_empty():
		return
	actions.append(ShelfAction.new(
		"Dar a",
		func(choice: int) -> String:
			return _story.goods.give(
				entry.owner, entry.index, entry.item, amount.choice + 1, others[choice]
			),
		func(choice: int) -> String:
			return _story.goods.find_give_problem(
				entry.owner, entry.index, entry.item, amount.choice + 1, others[choice]
			),
		_get_names(others)
	))


func _get_owner() -> int:
	return PartyGoods.GROUP if _tab == Tab.GROUP else _slot.index


func _get_tab_of(item: Item) -> Tab:
	if item.is_equipment():
		return Tab.GEAR
	var is_usable := not item.use.is_empty() or not item.splash.is_empty() or item.light > 0
	if is_usable or item.category == ItemSchema.FOOD:
		return Tab.USABLE
	return Tab.OTHER


func _get_slot_name(gear_slot: String) -> String:
	match gear_slot:
		Equipment.LEFT_RING:
			return "mão esquerda"
		Equipment.RIGHT_RING:
			return "mão direita"
	return Equipment.SLOT_NAMES[gear_slot].to_lower()


## Vagas dos companheiros.
func _list_others() -> Array[int]:
	var others: Array[int] = []
	others.assign(_story.heroes.keys().filter(
		func(player: int) -> bool: return player != _slot.index
	))
	return others


func _get_names(players: Array[int]) -> Array[String]:
	var names: Array[String] = []
	for player in players:
		names.append(_story.heroes[player].character_name)
	return names


func _on_goods_changed(fact: Dictionary) -> void:
	var item := ItemCatalog.find(fact.item)
	match fact.what:
		"used":
			_tell(ItemTexts.describe_use(fact.results, _story.heroes[fact.to].character_name))
		"given":
			if fact.to == PartyGoods.GROUP:
				_tell("%s ficou com o grupo." % _count(item, fact.count))
			else:
				_tell("%s agora leva %s." % [
					_story.heroes[fact.to].character_name,
					BattleTexts.lower_first(_count(item, fact.count)),
				])
		"discarded":
			_tell("%s ficou para trás." % _count(item, fact.count))
		_:
			_tell("")


func _count(item: Item, amount: int) -> String:
	return item.name if amount == 1 else "%s ×%d" % [item.name, amount]


func _on_gear_clicked(gear_slot: String) -> void:
	if not _accepts_mouse():
		return
	var was_chosen := _focus == Focus.SIDE and gear_slot == _gear_slot
	_gear_slot = gear_slot
	_focus = Focus.SIDE
	_actions.clear()
	_refresh_selection()
	if was_chosen:
		_confirm()
