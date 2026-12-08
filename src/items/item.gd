class_name Item
extends RefCounted
## Um item do catálogo, igual para todos que o têm. É somente leitura.
##
## Quantos alguém tem, e onde, é assunto de `Inventory` e de `Equipment`.

const CATEGORY_NAMES: Dictionary[String, String] = {
	"weapon": "Arma", "armor": "Armadura", "shield": "Escudo", "potion": "Poção",
	"consumable": "Consumível", "food": "Alimento", "tool": "Ferramenta", "material": "Material",
	"treasure": "Tesouro", "key": "Chave", "quest": "Item de missão", "artifact": "Item mágico",
}
const RARITY_NAMES: Dictionary[String, String] = {
	"common": "Comum", "uncommon": "Incomum", "rare": "Raro", "very_rare": "Muito raro",
	"legendary": "Lendário",
}

const _ICONS_DIRECTORY := "res://assets/icons/items"

var id: String:
	get:
		return _data.id
var name: String:
	get:
		return _data.name
var description: String:
	get:
		return _data.description
## Uma das categorias de `ItemSchema`.
var category: String:
	get:
		return _data.category
var rarity: String:
	get:
		return _data.rarity
## Peso de um, em gramas.
var weight: int:
	get:
		return _data.weight
## Preço de um, em peças de cobre.
var value: int:
	get:
		return _data.value
## Quantos cabem em um espaço da mochila.
var stack: int:
	get:
		return _data.stack
## Usos de um novo, ou 0 se não tiver usos contados.
var charges: int:
	get:
		return _data.charges
var classes: Array:
	get:
		return _data.classes
## Raio, em pés, da luz que dá a quem o acende, ou 0.
var light: int:
	get:
		return _data.light
var tool: String:
	get:
		return _data.tool
## Dados de cada papel do item, como no `ItemSchema`, ou um dicionário vazio.
var weapon: Dictionary:
	get:
		return _get_part("weapon")
var armor: Dictionary:
	get:
		return _get_part("armor")
var shield: Dictionary:
	get:
		return _get_part("shield")
var wear: Dictionary:
	get:
		return _get_part("wear")
var use: Dictionary:
	get:
		return _get_part("use")
var splash: Dictionary:
	get:
		return _get_part("splash")

var _data: Dictionary


func _init(data: Dictionary) -> void:
	_data = data


## É do grupo inteiro: ninguém o vende, joga fora ou leva sozinho.
func is_essential() -> bool:
	return category in ItemSchema.ESSENTIAL


## Serve para vestir ou empunhar.
func is_equipment() -> bool:
	return ["weapon", "armor", "shield", "wear"].any(
		func(part: String) -> bool: return _data[part] != null
	)


## Verdadeiro também para uma besta de mão: carregá-la exige a outra mão livre (SRD, p. 64).
func takes_both_hands() -> bool:
	return weapon.get("two_handed", false) or not weapon.get("ammunition", "").is_empty()


func is_ranged_weapon() -> bool:
	return not weapon.is_empty() and not weapon.range.is_empty()


func get_icon_path() -> String:
	return _ICONS_DIRECTORY.path_join(_data.icon + ".png")


func get_category_name() -> String:
	return CATEGORY_NAMES[category]


func get_rarity_name() -> String:
	return RARITY_NAMES[rarity]


func _get_part(part: String) -> Dictionary:
	return {} if _data[part] == null else _data[part]
