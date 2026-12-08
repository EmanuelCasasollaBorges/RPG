class_name Boons
extends RefCounted
## Bônus e penalidades passageiros de uma criatura, como os de uma magia.
##
## Cada um tem uma chave, como `bless`: o mesmo duas vezes não se soma, e o novo substitui o antigo. O
## que cada um muda está em `FIELDS`. Quanto tempo dura é assunto de quem o deu.

signal hit_points_changed(difference: int)

## Campos de um bônus, como descrito em `SchemaReader`.
const FIELDS := {
	"required": {},
	"optional": {
		"armor_class": [{"int": [-10, 10]}, 0],
		# O bônus na armadura só vale para quem não veste nenhuma.
		"unarmored": [SchemaReader.BOOL, false],
		# Dado somado a ataques, resistências e testes de habilidade.
		"attack_die": [SchemaReader.DICE, ""],
		"save_die": [SchemaReader.DICE, ""],
		"check_die": [SchemaReader.DICE, ""],
		# Os dados são subtraídos.
		"is_penalty": [SchemaReader.BOOL, false],
		# Acaba assim que for usado uma vez.
		"once": [SchemaReader.BOOL, false],
		# Deslocamento a mais ou a menos, em pés.
		"speed": [{"int": [-60, 60]}, 0],
		"no_reactions": [SchemaReader.BOOL, false],
		# Quem o ataca tem vantagem, ou desvantagem.
		"exposed": [SchemaReader.BOOL, false],
		"blurred": [SchemaReader.BOOL, false],
		# Precisa fugir de quem o impôs.
		"turned": [SchemaReader.BOOL, false],
		# Magias que não lhe fazem nada.
		"blocks": [{"list_of": SchemaReader.ID}, []],
		"save_advantages": [{"list_of": {"choice": Attributes.ALL}}, []],
		"death_advantage": [SchemaReader.BOOL, false],
		# Toda cura rende o máximo.
		"max_healing": [SchemaReader.BOOL, false],
		# Pontos de vida a mais, no máximo e nos atuais.
		"hit_points": [{"int": [0, 100]}, 0],
	},
}

var _active: Dictionary[String, Dictionary] = {}


## `origin` é de onde veio, em dados simples: quem o deu, até quando, com ou sem concentração.
func add(key: String, title: String, fields: Dictionary, origin := {}) -> void:
	var complete := {}
	for field: String in FIELDS.optional:
		complete[field] = fields.get(field, FIELDS.optional[field][1])
	var before := _sum("hit_points")
	_active[key] = {"title": title, "fields": complete, "origin": origin.duplicate()}
	_notice_hit_points(before)


## Retorna `false` se ele não existia.
func remove(key: String) -> bool:
	if not _active.has(key):
		return false
	var before := _sum("hit_points")
	_active.erase(key)
	_notice_hit_points(before)
	return true


func has(key: String) -> bool:
	return _active.has(key)


## Cada bônus, pela chave, com `title`, `fields` e `origin`.
func get_all() -> Dictionary[String, Dictionary]:
	return _active


## Chaves dos que têm certos dados de origem.
func find_from(origin: Dictionary) -> Array[String]:
	var keys: Array[String] = []
	for key in _active:
		var known: Dictionary = _active[key].origin
		if origin.keys().all(func(field: String) -> bool: return known.get(field) == origin[field]):
			keys.append(key)
	return keys


## Verdadeiro se algum dos que estão valendo tem o campo.
func is_any(field: String) -> bool:
	return _active.values().any(func(boon: Dictionary) -> bool: return boon.fields[field])


func blocks(spell: String) -> bool:
	return _active.values().any(
		func(boon: Dictionary) -> bool: return spell in boon.fields.blocks
	)


func get_armor_bonus(is_unarmored: bool) -> int:
	var bonus := 0
	for boon: Dictionary in _active.values():
		if is_unarmored or not boon.fields.unarmored:
			bonus += boon.fields.armor_class
	return bonus


func get_speed_bonus() -> int:
	return _sum("speed")


func get_hit_point_bonus() -> int:
	return _sum("hit_points")


func affect_attack(test: D20Test) -> void:
	_add_dice(test, "attack_die")


func affect_check(test: D20Test) -> void:
	_add_dice(test, "check_die")


func affect_save(test: D20Test, attribute: String) -> void:
	_add_dice(test, "save_die")
	for boon: Dictionary in _active.values():
		if attribute in boon.fields.save_advantages:
			test.add_advantage(boon.title)


func affect_death_save(test: D20Test) -> void:
	_add_dice(test, "save_die")
	for boon: Dictionary in _active.values():
		if boon.fields.death_advantage:
			test.add_advantage(boon.title)


## Muda um ataque de outro contra a criatura. `sees` diz se quem ataca a vê.
func affect_attack_against(test: D20Test, sees := true) -> void:
	for boon: Dictionary in _active.values():
		if boon.fields.exposed:
			test.add_advantage("Alvo: %s" % boon.title)
		if boon.fields.blurred and sees:
			test.add_disadvantage("Alvo: %s" % boon.title)


## Encerra os que valiam para um só ataque contra a criatura.
func spend_exposure() -> void:
	for key: String in _active.keys():
		if _active[key].fields.exposed and _active[key].fields.once:
			remove(key)


func _add_dice(test: D20Test, field: String) -> void:
	for key in _active:
		var boon := _active[key]
		if not boon.fields[field].is_empty():
			test.add_die(
				boon.title, DiceExpression.parse(boon.fields[field]), boon.fields.is_penalty,
				remove.bind(key) if boon.fields.once else Callable()
			)


func _sum(field: String) -> int:
	var total := 0
	for boon: Dictionary in _active.values():
		total += boon.fields[field]
	return total


func _notice_hit_points(before: int) -> void:
	var difference := _sum("hit_points") - before
	if difference != 0:
		hit_points_changed.emit(difference)


func to_dict() -> Dictionary:
	return _active.duplicate(true)


func load_dict(data: Dictionary) -> void:
	for key: String in _active.keys():
		remove(key)
	for key: String in data:
		add(key, data[key].title, data[key].fields, data[key].origin)
