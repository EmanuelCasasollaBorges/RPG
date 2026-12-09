class_name Creature
extends RefCounted
## Uma criatura do catálogo: estatísticas, comportamento e aparência, iguais em todas as campanhas.
##
## É somente leitura. A vida e o lugar de cada uma em uma luta são do combate.

const _SHEETS_DIRECTORY := "res://assets/creatures"

var id: String:
	get:
		return _data.id
var name: String:
	get:
		return _data.name
## Nome de um grupo delas.
var plural: String:
	get:
		return _data.name + "s" if _data.plural.is_empty() else _data.plural
var description: String:
	get:
		return _data.description
## Um dos `CreatureSchema.KINDS`.
var kind: String:
	get:
		return _data.kind
## Um dos tamanhos de `BodySize`.
var size: String:
	get:
		return _data.size
var armor_class: int:
	get:
		return _data.armor_class
var hit_points: int:
	get:
		return _data.hit_points
## Deslocamento por rodada, em pés.
var speed: int:
	get:
		return _data.speed
## Cada ataque, como no `CreatureSchema`.
var attacks: Array:
	get:
		return _data.attacks
var multiattack: Array:
	get:
		return _data.multiattack
var condition_immunities: Array:
	get:
		return _data.condition_immunities
var behavior: String:
	get:
		return _data.behavior
## Nível de desafio, como "1/4".
var challenge: String:
	get:
		return _data.challenge
var experience: int:
	get:
		return _data.experience
## Quadros de cada animação, como no `CreatureSchema`.
var art: Dictionary:
	get:
		return _data.art
## Magias, como no `CreatureSchema`, ou vazio.
var spellcasting: Dictionary:
	get:
		return _data.spellcasting
## Família de sons, ou vazio.
var sounds: String:
	get:
		return _data.sounds

var _data: Dictionary


func _init(data: Dictionary) -> void:
	_data = data


func get_attribute(attribute: String) -> int:
	return _data.attributes[attribute]


func get_modifier(attribute: String) -> int:
	return Attributes.get_modifier(get_attribute(attribute))


func get_skill_bonus(skill: String) -> int:
	return _data.skills.get(skill, get_modifier(Skills.get_attribute(skill)))


func get_save_bonus(attribute: String) -> int:
	return _data.saves.get(attribute, get_modifier(attribute))


## Nível de desafio em número, como 0.25.
func get_challenge_value() -> float:
	var parts := challenge.split("/")
	return parts[0].to_float() / (parts[1].to_float() if parts.size() > 1 else 1.0)


func has_trait(trait_id: String) -> bool:
	return trait_id in _data.traits


func is_undead() -> bool:
	return _data.kind == "undead"


func create_defenses() -> Defenses:
	var defenses := Defenses.new()
	defenses.resistances.assign(_data.resistances)
	defenses.vulnerabilities.assign(_data.vulnerabilities)
	defenses.immunities.assign(_data.immunities)
	return defenses


func is_caster() -> bool:
	return not _data.spellcasting.is_empty()


## Cor que tinge o desenho. Branco, se não houver.
func get_tint() -> Color:
	var tint: Array = art.tint
	if tint.is_empty():
		return Color.WHITE
	return Color8(tint[0], tint[1], tint[2], tint[3] if tint.size() > 3 else 255)


## Escala do desenho, com 1 para o tamanho da folha.
func get_scale() -> float:
	return art.scale / 100.0


func get_sheet_path() -> String:
	return _SHEETS_DIRECTORY.path_join(art.sheet + ".png")
