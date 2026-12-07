class_name Attributes
## Os seis atributos, seus modificadores e as duas formas de definir os valores iniciais.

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

const SHORT_NAMES: Dictionary[String, String] = {
	STRENGTH: "FOR",
	DEXTERITY: "DES",
	CONSTITUTION: "CON",
	INTELLIGENCE: "INT",
	WISDOM: "SAB",
	CHARISMA: "CAR",
}

const DESCRIPTIONS: Dictionary[String, String] = {
	STRENGTH: "Golpear, erguer e empurrar.",
	DEXTERITY: "Esquivar, mirar e se ocultar.",
	CONSTITUTION: "Resistir a golpes e cansaço.",
	INTELLIGENCE: "Estudar magia e enigmas.",
	WISDOM: "Notar perigos e ouvir a fé.",
	CHARISMA: "Convencer, liderar, encantar.",
}

## Limites de qualquer criatura. Um aventureiro para em `ADVENTURER_LIMIT`.
const MIN_SCORE := 1
const MAX_SCORE := 30
const ADVENTURER_LIMIT := 20

## Limites dos valores iniciais, antes do bônus da raça.
const MIN_VALUE := 8
const MAX_VALUE := 15
const TOTAL_POINTS := 27
## Conjunto padrão, um valor para cada atributo. Custa exatamente `TOTAL_POINTS`.
const STANDARD_SET: Array[int] = [15, 14, 13, 12, 10, 8]

## Pontos gastos para levar um atributo do mínimo até cada valor.
const _COSTS: Array[int] = [0, 1, 2, 3, 4, 5, 7, 9]


## Quanto o valor do atributo soma às rolagens, de -5 a +10.
static func get_modifier(score: int) -> int:
	# A divisão de inteiros arredondaria os negativos para cima.
	return floori((clampi(score, MIN_SCORE, MAX_SCORE) - 10) / 2.0)


static func is_valid_value(value: int) -> bool:
	return value >= MIN_VALUE and value <= MAX_VALUE


static func get_cost(value: int) -> int:
	return _COSTS[value - MIN_VALUE]


## Pontos para subir do valor atual para o seguinte.
static func get_raise_cost(value: int) -> int:
	return get_cost(value + 1) - get_cost(value)
