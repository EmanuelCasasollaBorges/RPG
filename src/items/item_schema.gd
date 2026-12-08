class_name ItemSchema
## Contrato dos arquivos de itens, do jogo ou de uma campanha, como descrito em `SchemaReader`.
##
## Pesos em gramas, com 1 libra igual a 500 g. Valores em peças de cobre: 100 fazem uma de ouro.

const MAX_NAME_LENGTH := 28
const MAX_TEXT_LENGTH := 200

const WEAPON := "weapon"
const ARMOR := "armor"
const SHIELD := "shield"
const POTION := "potion"
const CONSUMABLE := "consumable"
const FOOD := "food"
const TOOL := "tool"
const MATERIAL := "material"
const TREASURE := "treasure"
const KEY := "key"
const QUEST := "quest"
const ARTIFACT := "artifact"

const CATEGORIES: Array[String] = [
	WEAPON, ARMOR, SHIELD, POTION, CONSUMABLE, FOOD, TOOL, MATERIAL, TREASURE, KEY, QUEST, ARTIFACT,
]
## São do grupo inteiro: ninguém os vende, joga fora ou leva sozinho.
const ESSENTIAL: Array[String] = [KEY, QUEST]
## Ferramentas que um teste pode pedir, com os nomes de `D20Test`.
const TOOLS: Array[String] = ["thieves_tools"]
## Ameaças a que um item ajuda a resistir, com os nomes de `D20Test`.
const WARDS: Array[String] = ["poison", "charm", "fear"]
const RARITIES: Array[String] = ["common", "uncommon", "rare", "very_rare", "legendary"]

const _NAME := {"line": MAX_NAME_LENGTH}
const _FEET := {"int": [5, 1000]}
## Distância normal e distância longa, em pés.
const _RANGE := {"list_of": _FEET, "min": 2, "max": 2}
const _BONUS := {"int": [0, 3]}

## Uma arma com `range` só serve de longe. Uma com `thrown` serve de perto e também se arremessa.
const _WEAPON := {
	"required": {
		"category": {"choice": ["simple", "martial"]},
		"damage": SchemaReader.DICE,
		"type": {"choice": Damage.ALL},
	},
	"optional": {
		# Dano com as duas mãos, de quem tiver a outra livre.
		"versatile": [SchemaReader.DICE, ""],
		"finesse": [SchemaReader.BOOL, false],
		"light": [SchemaReader.BOOL, false],
		"heavy": [SchemaReader.BOOL, false],
		"two_handed": [SchemaReader.BOOL, false],
		# Um só tiro por ação, não importa quantos ataques se possa fazer.
		"loading": [SchemaReader.BOOL, false],
		"reach": [_FEET, 5],
		"thrown": [_RANGE, []],
		"range": [_RANGE, []],
		"ammunition": [SchemaReader.ID, ""],
		# Bônus mágico no ataque e no dano.
		"bonus": [_BONUS, 0],
		# Arma comum de que esta é uma versão, para saber quem a domina.
		"base": [SchemaReader.ID, ""],
		# Desenho na mão de alguém, entre os de `CharacterLayers`, e o que voa até o alvo.
		"art": [SchemaReader.ID, ""],
		"projectile": [SchemaReader.ID, ""],
	},
}

const _ARMOR := {
	"required": {"category": {"choice": ["light", "medium", "heavy"]}, "base": {"int": [10, 20]}},
	"optional": {
		"strength": [{"int": [1, 20]}, 0],
		"noisy": [SchemaReader.BOOL, false],
		"bonus": [_BONUS, 0],
		# Classe cuja roupa mais se parece com esta armadura.
		"look": [SchemaReader.ID, ""],
	},
}

const _SHIELD := {"required": {"armor_class": {"int": [1, 5]}}, "optional": {}}

## O que se ganha ao vestir. Um item com `attunement` exige sintonia, e há um limite deles.
const _WEAR := {
	"required": {"slot": {"choice": ["cloak", "amulet", "ring", "hands", "boots"]}},
	"optional": {
		"attunement": [SchemaReader.BOOL, false],
		"armor_class": [_BONUS, 0],
		"saves": [_BONUS, 0],
		"checks": [_BONUS, 0],
		# O atributo passa a ser este, se for menor.
		"attributes": [{"map_of": {"int": [1, 30]}, "keys": Attributes.ALL}, {}],
		"advantages": [{"list_of": {"choice": Skills.ALL}}, []],
		"resistances": [{"list_of": {"choice": Damage.ALL}}, []],
		"immunities": [{"list_of": {"choice": Damage.ALL}}, []],
		"condition_immunities": [{"list_of": {"choice": Conditions.ALL}}, []],
	},
}

## Efeitos de usar um item, pelo campo que identifica cada um. Quem os executa é o combate ou o
## herói.
const USE_EFFECTS: Dictionary[String, Dictionary] = {
	"heal": {"required": {"heal": SchemaReader.DICE}, "optional": {}},
	"temporary": {"required": {"temporary": {"int": [1, 100]}}, "optional": {}},
	"cure": {"required": {"cure": {"choice": Conditions.ALL}}, "optional": {}},
	"stabilize": {"required": {"stabilize": SchemaReader.BOOL}, "optional": {}},
	# Vantagem para resistir a uma ameaça até o próximo descanso ou o fim da próxima luta.
	"ward": {"required": {"ward": {"choice": WARDS}}, "optional": {}},
}

const _USE := {
	"required": {"effects": {"list_of": {"variant": USE_EFFECTS, "what": "um efeito de item"}}},
	"optional": {
		# Em si, ou também em um companheiro ao lado.
		"target": [{"choice": ["self", "ally"]}, "ally"],
		"time": [{"choice": ["action", "bonus"]}, "action"],
		"verb": [_NAME, "Usar"],
	},
}

## Frasco que se joga em alguém, como um ataque improvisado à distância.
const _SPLASH := {
	"required": {"type": {"choice": Damage.ALL}},
	"optional": {
		"damage": [SchemaReader.DICE, ""],
		# Só fere criaturas destes tipos. Vazio, se ferir qualquer uma.
		"only": [{"list_of": SchemaReader.ID}, []],
		# Dano no começo de cada turno do alvo, até ele gastar a ação e passar em um teste.
		"burn": [SchemaReader.DICE, ""],
		"difficulty": [{"int": [1, 30]}, 10],
		"range": [_FEET, 20],
	},
}

const ITEM := {
	"required": {
		"id": SchemaReader.ID,
		"name": _NAME,
		"description": {"text": MAX_TEXT_LENGTH},
		"category": {"choice": CATEGORIES},
		"icon": SchemaReader.ID,
	},
	"optional": {
		"rarity": [{"choice": RARITIES}, "common"],
		"weight": [{"int": [0, 100_000]}, 0],
		"value": [{"int": [0, 1_000_000]}, 0],
		# Quantos cabem em um espaço da mochila.
		"stack": [{"int": [1, 999]}, 1],
		# Usos de um item que não se gasta de uma vez.
		"charges": [{"int": [1, 50]}, 0],
		# Classes que podem equipar ou usar. Vazio, se forem todas.
		"classes": [{"list_of": SchemaReader.ID}, []],
		"weapon": [_WEAPON, null],
		"armor": [_ARMOR, null],
		"shield": [_SHIELD, null],
		"wear": [_WEAR, null],
		"use": [_USE, null],
		"splash": [_SPLASH, null],
		# Raio, em pés, da luz que dá a quem o acende fora da luta. Dura até o próximo descanso.
		"light": [_FEET, 0],
		# Ferramenta que o item é, entre as de `D20Test`.
		"tool": [{"choice": TOOLS}, ""],
	},
}
