class_name TalentCatalog
## O que cada classe ganha em cada nível, lido de `data/classes` na primeira consulta.

const DIRECTORY := "res://data/classes"

static var _classes: Dictionary = {}
static var _talents: Dictionary[String, Array] = {}


## Talentos de uma classe até o nível, na ordem em que vêm.
static func list_until(class_id: String, level: int) -> Array[Talent]:
	_load()
	var found: Array[Talent] = []
	found.assign(_talents[class_id].filter(
		func(talent: Talent) -> bool: return talent.level <= level
	))
	return found


## Os que vêm exatamente nesse nível.
static func list_at(class_id: String, level: int) -> Array[Talent]:
	return list_until(class_id, level).filter(
		func(talent: Talent) -> bool: return talent.level == level
	)


static func find(class_id: String, talent_id: String) -> Talent:
	for talent in list_until(class_id, Progression.MAX_LEVEL):
		if talent.id == talent_id:
			return talent
	return null


## Arquétipo, tradição ou domínio da classe: `level`, `name` e `description`.
static func get_path_of(class_id: String) -> Dictionary:
	_load()
	return _classes[class_id].path


## Como a classe conjura, como no `TalentSchema`, ou vazio.
static func get_casting(class_id: String) -> Dictionary:
	_load()
	var casting: Variant = _classes[class_id].casting
	return {} if casting == null else casting


## Espaços de cada nível de magia, a partir do 1.
static func get_slots(class_id: String, level: int) -> Array:
	var casting := get_casting(class_id)
	return [] if casting.is_empty() else casting.slots[_clamp(casting.slots, level)]


static func get_cantrip_count(class_id: String, level: int) -> int:
	var casting := get_casting(class_id)
	return 0 if casting.is_empty() else casting.cantrips[_clamp(casting.cantrips, level)]


## Magias que entram no livro ao chegar ao nível.
static func get_book_gain(class_id: String, level: int) -> int:
	var book: Array = get_casting(class_id).get("book", [])
	return 0 if level > book.size() else book[level - 1]


## Problemas que a forma de cada classe não mostra.
static func find_problems(elements: Dictionary) -> Array[String]:
	var problems: Array[String] = []
	for character_class in CharacterCatalog.CLASSES:
		if not elements.has(character_class.id):
			problems.append("falta a classe '%s'." % character_class.id)
	for class_id: String in elements:
		if CharacterCatalog.find_class(class_id) == null:
			problems.append("não existe a classe '%s'." % class_id)
		var known: Array = elements[class_id].talents.map(
			func(data: Dictionary) -> String: return data.id
		)
		for data: Dictionary in elements[class_id].talents:
			var where := "%s > %s" % [class_id, data.id]
			if known.count(data.id) > 1:
				problems.append("%s: talento repetido." % where)
			if not data.spends.is_empty() and data.spends not in known:
				problems.append("%s: não existe o talento '%s'." % [where, data.spends])
			if data.uses.is_empty() != data.recovery.is_empty():
				problems.append("%s: 'uses' e 'recovery' andam juntos." % where)
			for values: Array in [data.uses, data.dice]:
				if not values.is_empty() and values.size() < TalentSchema.READY_LEVELS:
					problems.append("%s: faltam níveis." % where)
			if not ResourceLoader.exists(Talent.new(data).get_icon_path()):
				problems.append("%s: falta o ícone '%s'." % [where, data.icon])
		if elements[class_id].casting != null:
			_check_casting(class_id, elements[class_id].casting, problems)
	return problems


static func _check_casting(
	class_id: String, casting: Dictionary, problems: Array[String]
) -> void:
	for field: String in ["cantrips", "slots"]:
		if casting[field].size() < TalentSchema.READY_LEVELS:
			problems.append("%s: faltam níveis em '%s'." % [class_id, field])
	if not casting.book.is_empty() and casting.book.size() < TalentSchema.READY_LEVELS:
		problems.append("%s: faltam níveis em 'book'." % class_id)


static func _clamp(values: Array, level: int) -> int:
	return mini(level, values.size()) - 1


static func _load() -> void:
	if not _classes.is_empty():
		return
	var catalog := JsonCatalog.new()
	var elements := catalog.load_from(DIRECTORY, TalentSchema.CLASS)
	for problem in catalog.problems + find_problems(elements):
		push_error("Catálogo de talentos: %s" % problem)
	_classes = elements
	for class_id: String in elements:
		_talents[class_id] = elements[class_id].talents.map(
			func(data: Dictionary) -> Talent: return Talent.new(data)
		)
