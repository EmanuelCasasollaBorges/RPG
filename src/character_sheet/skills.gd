class_name Skills
## As 18 perícias e o atributo de cada uma. Nenhuma é de Constituição.

const ACROBATICS := "acrobatics"
const ANIMAL_HANDLING := "animal_handling"
const ARCANA := "arcana"
const ATHLETICS := "athletics"
const DECEPTION := "deception"
const HISTORY := "history"
const INSIGHT := "insight"
const INTIMIDATION := "intimidation"
const INVESTIGATION := "investigation"
const MEDICINE := "medicine"
const NATURE := "nature"
const PERCEPTION := "perception"
const PERFORMANCE := "performance"
const PERSUASION := "persuasion"
const RELIGION := "religion"
const SLEIGHT_OF_HAND := "sleight_of_hand"
const STEALTH := "stealth"
const SURVIVAL := "survival"

## Todas as perícias, em ordem alfabética do nome exibido.
const ALL: Array[String] = [
	ACROBATICS, ARCANA, ATHLETICS, PERFORMANCE, DECEPTION, STEALTH, HISTORY, INTIMIDATION, INSIGHT,
	INVESTIGATION, ANIMAL_HANDLING, MEDICINE, NATURE, PERCEPTION, PERSUASION, SLEIGHT_OF_HAND,
	RELIGION, SURVIVAL,
]

const NAMES: Dictionary[String, String] = {
	ACROBATICS: "Acrobacia",
	ARCANA: "Arcanismo",
	ATHLETICS: "Atletismo",
	PERFORMANCE: "Atuação",
	DECEPTION: "Enganação",
	STEALTH: "Furtividade",
	HISTORY: "História",
	INTIMIDATION: "Intimidação",
	INSIGHT: "Intuição",
	INVESTIGATION: "Investigação",
	ANIMAL_HANDLING: "Lidar com Animais",
	MEDICINE: "Medicina",
	NATURE: "Natureza",
	PERCEPTION: "Percepção",
	PERSUASION: "Persuasão",
	SLEIGHT_OF_HAND: "Prestidigitação",
	RELIGION: "Religião",
	SURVIVAL: "Sobrevivência",
}

const DESCRIPTIONS: Dictionary[String, String] = {
	ACROBATICS: "Manter o equilíbrio e cair de pé.",
	ARCANA: "Saber de magias e objetos mágicos.",
	ATHLETICS: "Escalar, saltar e nadar.",
	PERFORMANCE: "Encantar com música e histórias.",
	DECEPTION: "Mentir sem piscar.",
	STEALTH: "Passar sem ser visto nem ouvido.",
	HISTORY: "Lembrar de guerras, reis e lendas.",
	INTIMIDATION: "Conseguir pela ameaça.",
	INSIGHT: "Perceber o que alguém esconde.",
	INVESTIGATION: "Juntar pistas e deduzir.",
	ANIMAL_HANDLING: "Acalmar e entender animais.",
	MEDICINE: "Socorrer feridos e achar doenças.",
	NATURE: "Conhecer plantas, bichos e clima.",
	PERCEPTION: "Ver e ouvir o que passa despercebido.",
	PERSUASION: "Convencer com tato e boa-fé.",
	SLEIGHT_OF_HAND: "Mãos leves e truques.",
	RELIGION: "Conhecer deuses, ritos e símbolos.",
	SURVIVAL: "Seguir rastros e achar o caminho.",
}

const _ATTRIBUTES: Dictionary[String, String] = {
	ATHLETICS: Attributes.STRENGTH,
	ACROBATICS: Attributes.DEXTERITY,
	SLEIGHT_OF_HAND: Attributes.DEXTERITY,
	STEALTH: Attributes.DEXTERITY,
	ARCANA: Attributes.INTELLIGENCE,
	HISTORY: Attributes.INTELLIGENCE,
	INVESTIGATION: Attributes.INTELLIGENCE,
	NATURE: Attributes.INTELLIGENCE,
	RELIGION: Attributes.INTELLIGENCE,
	ANIMAL_HANDLING: Attributes.WISDOM,
	INSIGHT: Attributes.WISDOM,
	MEDICINE: Attributes.WISDOM,
	PERCEPTION: Attributes.WISDOM,
	SURVIVAL: Attributes.WISDOM,
	DECEPTION: Attributes.CHARISMA,
	INTIMIDATION: Attributes.CHARISMA,
	PERFORMANCE: Attributes.CHARISMA,
	PERSUASION: Attributes.CHARISMA,
}


static func get_attribute(skill: String) -> String:
	return _ATTRIBUTES[skill]


## Nomes das perícias em texto, como "Atletismo, Percepção".
static func join_names(skills: Array[String]) -> String:
	var names := PackedStringArray()
	for skill in skills:
		names.append(NAMES[skill])
	return ", ".join(names)
