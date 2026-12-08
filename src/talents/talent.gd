class_name Talent
extends RefCounted
## Um talento de classe, igual para todos que o têm. É somente leitura.
##
## O catálogo diz quando ele vem e quantas vezes se usa. O que ele faz está nas regras e no combate,
## que o conhecem pelo identificador.

const TIME_NAMES: Dictionary[String, String] = {
	"passive": "Sempre ativo", "free": "Sem custo", "action": "1 ação", "bonus": "1 ação bônus",
	"reaction": "1 reação",
}

const _ICONS_DIRECTORY := "res://assets/icons/talents"

var id: String:
	get:
		return _data.id
var name: String:
	get:
		return _data.name
var description: String:
	get:
		return _data.description
## Nível em que vem.
var level: int:
	get:
		return _data.level
## Um dos tempos de `TalentSchema`.
var time: String:
	get:
		return _data.time
## `short`, `long` ou vazio, se não tiver usos contados.
var recovery: String:
	get:
		return _data.recovery
## Talento dono dos usos que este gasta. Costuma ser ele mesmo.
var uses_from: String:
	get:
		return _data.id if _data.spends.is_empty() else _data.spends
var is_from_path: bool:
	get:
		return _data.from_path
var armor: Array:
	get:
		return _data.armor
## Escolha que ele pede, como no `TalentSchema`, ou vazio.
var choice: Dictionary:
	get:
		return {} if _data.choice == null else _data.choice

var _data: Dictionary


func _init(data: Dictionary) -> void:
	_data = data


## Vezes que se usa até o próximo descanso.
func get_uses(class_level: int) -> int:
	return _get_for(_data.uses, class_level, 0)


## Dados que rola, ou vazio.
func get_dice(class_level: int) -> String:
	return _get_for(_data.dice, class_level, "")


func find_option(option_id: String) -> Dictionary:
	for option: Dictionary in choice.get("options", []):
		if option.id == option_id:
			return option
	return {}


func get_icon_path() -> String:
	return _ICONS_DIRECTORY.path_join(_data.icon + ".png")


## Acima do último nível descrito, vale o último valor.
static func _get_for(values: Array, class_level: int, missing: Variant) -> Variant:
	return missing if values.is_empty() else values[mini(class_level, values.size()) - 1]
