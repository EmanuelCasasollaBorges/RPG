class_name Growth
extends RefCounted
## O que um personagem ganhou e escolheu ao subir de nível. É da partida, e não vai para o arquivo.

## Estilos de luta do guerreiro (SRD, p. 24).
const ARCHERY := "archery"
const DEFENSE := "defense"
const DUELING := "dueling"
const GREAT_WEAPON := "great_weapon"
const PROTECTION := "protection"
const TWO_WEAPONS := "two_weapons"
const STYLES: Array[String] = [
	ARCHERY, DEFENSE, DUELING, GREAT_WEAPON, PROTECTION, TWO_WEAPONS
]

## Limite de um atributo melhorado desse jeito.
const MAX_ATTRIBUTE := 20

## Identificadores dos talentos que tem, como no `TalentCatalog`.
var talents: Array[String] = []
## Categorias de armadura que um talento ensinou.
var armor_proficiencies: Array[String] = []
## Um dos `STYLES`, ou vazio.
var style := ""
## Perícias e ferramentas em que soma a proficiência em dobro.
var expertise: Array[String] = []
## Pontos somados a cada atributo.
var increases: Dictionary[String, int] = {}


func has(talent: String) -> bool:
	return talent in talents


func get_increase(attribute: String) -> int:
	return increases.get(attribute, 0)


func to_dict() -> Dictionary:
	return {
		"talents": talents.duplicate(), "armor_proficiencies": armor_proficiencies.duplicate(),
		"style": style, "expertise": expertise.duplicate(), "increases": increases.duplicate(),
	}


func load_dict(data: Dictionary) -> void:
	talents.assign(data.talents)
	armor_proficiencies.assign(data.armor_proficiencies)
	style = data.style
	expertise.assign(data.expertise)
	increases.assign(data.increases)


func create_copy() -> Growth:
	var copy := Growth.new()
	copy.load_dict(to_dict())
	return copy
