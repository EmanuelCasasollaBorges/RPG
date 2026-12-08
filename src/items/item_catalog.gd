class_name ItemCatalog
## Todos os itens: os do jogo, lidos de `data/items` na primeira consulta, e os da campanha aberta.

const DIRECTORY := "res://data/items"

static var _items: Dictionary[String, Item] = {}
static var _campaign_items: Dictionary[String, Item] = {}


## Item com o identificador, ou `null` se não existir.
static func find(id: String) -> Item:
	_load()
	return _campaign_items.get(id) if _campaign_items.has(id) else _items.get(id)


## O mesmo, sem contar os da campanha aberta.
static func find_common(id: String) -> Item:
	_load()
	return _items.get(id)


## Identificadores dos itens do jogo.
static func get_ids() -> Array[String]:
	_load()
	return _items.keys()


## Troca os itens próprios da campanha. `elements` são os dados já conferidos, pelo identificador.
static func open_campaign(elements: Dictionary) -> void:
	_campaign_items.clear()
	for id: String in elements:
		_campaign_items[id] = Item.new(elements[id])


static func _load() -> void:
	if not _items.is_empty():
		return
	var catalog := JsonCatalog.new()
	var elements := catalog.load_from(DIRECTORY, ItemSchema.ITEM)
	for problem in catalog.problems + find_problems(elements, elements):
		push_error("Catálogo de itens: %s" % problem)
	for id: String in elements:
		_items[id] = Item.new(elements[id])


## Problemas que a forma de cada item não mostra. `known` são todos os itens que podem ser citados.
static func find_problems(elements: Dictionary, known: Dictionary) -> Array[String]:
	var problems: Array[String] = []
	for id: String in elements:
		var data: Dictionary = elements[id]
		for part: String in ["weapon", "armor", "shield"]:
			if (data.category == part) != (data[part] != null):
				problems.append("%s: 'category' e '%s' não combinam." % [id, part])
		if data.weapon != null:
			_check_weapon(id, data.weapon, known, problems)
		if data.charges > 0 and data.stack > 1:
			problems.append("%s: um item com 'charges' não se empilha." % id)
		if data.stack > 1 and (data.armor != null or data.shield != null or data.wear != null):
			problems.append("%s: o que se veste não se empilha." % id)
		if data.category in ItemSchema.ESSENTIAL and data.value > 0:
			problems.append("%s: o que não se vende não tem 'value'." % id)
		for class_id: String in data.classes:
			if CharacterCatalog.find_class(class_id) == null:
				problems.append("%s: não existe a classe '%s'." % [id, class_id])
		if not ResourceLoader.exists(Item.new(data).get_icon_path()):
			problems.append("%s: não existe o ícone '%s'." % [id, data.icon])
	return problems


static func _check_weapon(
	id: String, weapon: Dictionary, known: Dictionary, problems: Array[String]
) -> void:
	if not weapon.ammunition.is_empty():
		if not known.has(weapon.ammunition):
			problems.append("%s: não existe a munição '%s'." % [id, weapon.ammunition])
		if weapon.range.is_empty():
			problems.append("%s: só uma arma com 'range' usa munição." % id)
	if not weapon.base.is_empty() and not known.has(weapon.base):
		problems.append("%s: não existe a arma '%s'." % [id, weapon.base])
	if not weapon.versatile.is_empty() and weapon.two_handed:
		problems.append("%s: 'versatile' é para quem pode usar uma só mão." % id)
