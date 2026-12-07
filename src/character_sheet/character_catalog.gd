class_name CharacterCatalog
## Raças e classes disponíveis, na ordem em que são exibidas.

const RACES: Array[CharacterRace] = [
	preload("res://src/character_sheet/races/human.tres"),
	preload("res://src/character_sheet/races/elf.tres"),
	preload("res://src/character_sheet/races/dwarf.tres"),
	preload("res://src/character_sheet/races/halfling.tres"),
]

const CLASSES: Array[CharacterClass] = [
	preload("res://src/character_sheet/classes/warrior.tres"),
	preload("res://src/character_sheet/classes/mage.tres"),
	preload("res://src/character_sheet/classes/rogue.tres"),
	preload("res://src/character_sheet/classes/cleric.tres"),
]


## Raça com o identificador, ou `null` se não existir.
static func find_race(id: String) -> CharacterRace:
	for race in RACES:
		if race.id == id:
			return race
	return null


## Classe com o identificador, ou `null` se não existir.
static func find_class(id: String) -> CharacterClass:
	for character_class in CLASSES:
		if character_class.id == id:
			return character_class
	return null
