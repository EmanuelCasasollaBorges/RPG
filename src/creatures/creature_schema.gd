class_name CreatureSchema
## Contrato dos arquivos de criaturas, como descrito em `SchemaReader`.

const MAX_NAME_LENGTH := 24
const MAX_TEXT_LENGTH := 240

const KINDS: Array[String] = ["beast", "giant", "humanoid", "monstrosity", "undead"]
const BEHAVIORS: Array[String] = ["aggressive", "defensive", "stealthy", "ranged"]
## Traços que o combate conhece.
const TRAITS: Array[String] = [
	"aggressive", "keen_senses", "martial_advantage", "metal_armor", "nimble_escape",
	"pack_tactics", "undead_fortitude",
]

const _NAME := {"line": MAX_NAME_LENGTH}
const _SCORE := {"int": [1, 30]}
const _BONUS := {"int": [-5, 20]}
const _FEET := {"int": [5, 1000]}

## O que acontece com quem é acertado, se não resistir.
const _HIT_EFFECT := {
	"required": {
		"save": {"choice": Attributes.ALL}, "difficulty": _SCORE,
		"condition": {"choice": Conditions.ALL},
	},
	"optional": {},
}

## Um ataque com `range`, normal e longo, é feito à distância. Os outros têm o alcance de `reach`.
const _ATTACK := {
	"required": {
		"id": SchemaReader.ID, "name": _NAME, "bonus": _BONUS, "damage": SchemaReader.DICE,
		"type": {"choice": Damage.ALL},
	},
	"optional": {
		"reach": [_FEET, 5],
		"range": [{"list_of": _FEET, "min": 2, "max": 2}, []],
		"on_hit": [_HIT_EFFECT, null],
		"projectile": [SchemaReader.ID, ""],
		# Arma usada, com os nomes de `Weapons` ou `bite`, para quem mostra e toca o golpe.
		"art": [SchemaReader.ID, ""],
	},
}

## Primeiro quadro e quantidade, na folha de 4 linhas: de costas, para a esquerda, de frente e para
## a direita.
const _FRAMES := {"list_of": {"int": [0, 200]}, "min": 2, "max": 2}

const _ART := {
	"required": {
		"sheet": SchemaReader.ID,
		"frame": {"list_of": {"int": [16, 512]}, "min": 2, "max": 2},
		# Altura, no quadro, em que a criatura toca o chão.
		"feet": {"int": [1, 512]},
		"height": {"int": [1, 512]},
		"walk": _FRAMES,
		"rest": _FRAMES,
		"attack": _FRAMES,
		"fall": _FRAMES,
	},
	"optional": {
		"shoot": [_FRAMES, []],
		# Meio da cabeça no quadro virado para a esquerda, para o retrato de um quadrúpede. Sem ele,
		# o retrato é de frente.
		"portrait": [{"list_of": {"int": [0, 512]}, "min": 2, "max": 2}, []],
		# Cor que tinge a folha, em vermelho, verde, azul e, se quiser, opacidade, de 0 a 255. Uma
		# folha serve a várias criaturas parecidas.
		"tint": [{"list_of": {"int": [0, 255]}, "min": 3, "max": 4}, []],
		# Tamanho do desenho, em porcentagem da folha.
		"scale": [{"int": [50, 250]}, 100],
	},
}

## Magias do bloco de estatísticas do SRD, com os números já calculados. `slots` tem os espaços de
## cada nível, a partir do 1.
const _SPELLCASTING := {
	"required": {
		"attribute": {"choice": Attributes.ALL},
		"level": {"int": [1, 20]},
		"difficulty": {"int": [8, 30]},
		"bonus": _BONUS,
		"slots": {"list_of": {"int": [0, 9]}, "max": 9},
	},
	"optional": {
		"cantrips": [{"list_of": SchemaReader.ID}, []],
		"spells": [{"list_of": SchemaReader.ID}, []],
	},
}

const CREATURE := {
	"required": {
		"id": SchemaReader.ID,
		"name": _NAME,
		"description": {"text": MAX_TEXT_LENGTH},
		"kind": {"choice": KINDS},
		"size": {"choice": BodySize.ALL},
		"armor_class": _SCORE,
		"hit_points": {"int": [1, 1000]},
		"hit_dice": SchemaReader.DICE,
		"speed": {"int": [0, 200]},
		"attributes": {"map_of": _SCORE, "keys": Attributes.ALL},
		"attacks": {"list_of": _ATTACK},
		"behavior": {"choice": BEHAVIORS},
		"challenge": {"line": 4},
		"experience": {"int": [0, 100_000]},
		"art": _ART,
	},
	"optional": {
		"plural": [_NAME, ""],
		"proficiency": [{"int": [2, 9]}, 2],
		"skills": [{"map_of": _BONUS, "keys": Skills.ALL}, {}],
		"saves": [{"map_of": _BONUS, "keys": Attributes.ALL}, {}],
		# Ataques feitos com uma só ação, na ordem.
		"multiattack": [{"list_of": SchemaReader.ID}, []],
		"resistances": [{"list_of": {"choice": Damage.ALL}}, []],
		"vulnerabilities": [{"list_of": {"choice": Damage.ALL}}, []],
		"immunities": [{"list_of": {"choice": Damage.ALL}}, []],
		"condition_immunities": [{"list_of": {"choice": Conditions.ALL}}, []],
		"traits": [{"list_of": {"choice": TRAITS}}, []],
		"spellcasting": [_SPELLCASTING, {}],
		# Família de sons, de `data/audio/sets`.
		"sounds": [SchemaReader.ID, ""],
	},
}
