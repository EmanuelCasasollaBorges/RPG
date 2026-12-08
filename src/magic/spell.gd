class_name Spell
extends RefCounted
## Uma magia do catálogo, igual para todos que a conhecem. É somente leitura.
##
## Quem a conhece e com que espaço a conjura é assunto de `Spellcasting`.

const SCHOOL_NAMES: Dictionary[String, String] = {
	"abjuration": "Abjuração", "conjuration": "Conjuração", "divination": "Adivinhação",
	"enchantment": "Encantamento", "evocation": "Evocação", "illusion": "Ilusão",
	"necromancy": "Necromancia", "transmutation": "Transmutação",
}
const TIME_NAMES: Dictionary[String, String] = {
	"action": "1 ação", "bonus": "1 ação bônus", "reaction": "1 reação", "ten_minutes": "10 minutos",
}
const COMPONENT_NAMES: Dictionary[String, String] = {
	"V": "verbal", "S": "gestual", "M": "material"
}
## Distância, em pés, de quem conjura pelo toque.
const TOUCH := 5

const _ICONS_DIRECTORY := "res://assets/icons/spells"
## Níveis de quem conjura em que o dano de um truque ganha mais dados.
const _CANTRIP_LEVELS: Array[int] = [5, 11, 17]

var id: String:
	get:
		return _data.id
var name: String:
	get:
		return _data.name
var description: String:
	get:
		return _data.description
var school: String:
	get:
		return _data.school
## 0 para um truque.
var level: int:
	get:
		return _data.level
var classes: Array:
	get:
		return _data.classes
var components: String:
	get:
		return _data.components
var material: String:
	get:
		return _data.material
## Item que se gasta, com `item` e `count`, ou vazio.
var cost: Dictionary:
	get:
		return _get_part("cost")
## Um dos tempos de `SpellSchema`.
var time: String:
	get:
		return _data.time
var is_ritual: bool:
	get:
		return _data.ritual
var duration: String:
	get:
		return _data.duration
var needs_concentration: bool:
	get:
		return _data.concentration
## Alcance em pés. 0 se for só quem conjura ou se a área partir dele.
var distance: int:
	get:
		return _data.range
var targets: Dictionary:
	get:
		return _get_part("targets")
var area: Dictionary:
	get:
		return _get_part("area")
## `melee`, `ranged` ou vazio.
var attack: String:
	get:
		return _data.attack
var favors_metal: bool:
	get:
		return _data.favors_metal
var save: Dictionary:
	get:
		return _get_part("save")
var effects: Array:
	get:
		return _data.effects
## Em que serve fora da luta.
var world: Array:
	get:
		return _data.world
var look: Dictionary:
	get:
		return _data.look
var higher_text: String:
	get:
		return _data.higher_text

var _data: Dictionary


func _init(data: Dictionary) -> void:
	_data = data


func is_cantrip() -> bool:
	return level == 0


## Dá para conjurá-la no meio de uma luta.
func is_for_battle() -> bool:
	return time != SpellSchema.TEN_MINUTES and not (targets.is_empty() and area.is_empty())


func has_effect(kind: String) -> bool:
	return effects.any(func(effect: Dictionary) -> bool: return effect.has(kind))


## O efeito desse tipo, ou vazio se não tiver.
func get_effect(kind: String) -> Dictionary:
	for effect: Dictionary in effects:
		if effect.has(kind):
			return effect
	return {}


## Verdadeiro se um espaço maior a deixa mais forte.
func grows_with_slot() -> bool:
	return not higher_text.is_empty()


func get_target_count(slot: int) -> int:
	if targets.is_empty():
		return 0
	return targets.count + targets.higher * maxi(slot - level, 0)


## Dados de um efeito com certo espaço. Os de um truque dependem do nível de quem conjura.
func get_dice(dice: String, higher: String, slot: int, caster_level: int, step := 1) -> String:
	var expression := DiceExpression.parse(dice)
	if is_cantrip():
		var extra := _CANTRIP_LEVELS.filter(
			func(needed: int) -> bool: return caster_level >= needed
		).size()
		expression.count *= 1 + extra
	elif not higher.is_empty():
		var more := DiceExpression.parse(higher)
		@warning_ignore("integer_division")
		expression.count += more.count * (maxi(slot - level, 0) / step)
	return str(expression)


func get_icon_path() -> String:
	return _ICONS_DIRECTORY.path_join(id + ".png")


func get_school_name() -> String:
	return SCHOOL_NAMES[school]


## Nível em texto, como "Truque de Evocação" ou "Evocação de nível 2".
func get_level_text() -> String:
	if is_cantrip():
		return "Truque de %s" % get_school_name()
	return "%s de nível %d" % [get_school_name(), level]


func _get_part(part: String) -> Dictionary:
	return {} if _data[part] == null else _data[part]
