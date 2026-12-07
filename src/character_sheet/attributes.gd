class_name Attributes
## Os seis atributos e as regras de compra de pontos.

const STRENGTH := "strength"
const DEXTERITY := "dexterity"
const CONSTITUTION := "constitution"
const INTELLIGENCE := "intelligence"
const WISDOM := "wisdom"
const CHARISMA := "charisma"

## Todos os atributos, na ordem em que são exibidos.
const ALL: Array[String] = [
	STRENGTH, DEXTERITY, CONSTITUTION, INTELLIGENCE, WISDOM, CHARISMA
]

const NAMES: Dictionary[String, String] = {
	STRENGTH: "Força",
	DEXTERITY: "Destreza",
	CONSTITUTION: "Constituição",
	INTELLIGENCE: "Inteligência",
	WISDOM: "Sabedoria",
	CHARISMA: "Carisma",
}

const DESCRIPTIONS: Dictionary[String, String] = {
	STRENGTH: "Golpear, erguer e empurrar.",
	DEXTERITY: "Esquivar, mirar e se ocultar.",
	CONSTITUTION: "Resistir a golpes e cansaço.",
	INTELLIGENCE: "Estudar magia e enigmas.",
	WISDOM: "Notar perigos e ouvir a fé.",
	CHARISMA: "Convencer, liderar, encantar.",
}

const MIN_VALUE := 8
const MAX_VALUE := 15
const TOTAL_POINTS := 27

## Pontos gastos para levar um atributo do mínimo até cada valor.
const _COSTS: Array[int] = [0, 1, 2, 3, 4, 5, 7, 9]


static func is_valid_value(value: int) -> bool:
	return value >= MIN_VALUE and value <= MAX_VALUE


static func get_cost(value: int) -> int:
	return _COSTS[value - MIN_VALUE]


## Pontos para subir do valor atual para o seguinte.
static func get_raise_cost(value: int) -> int:
	return get_cost(value + 1) - get_cost(value)
