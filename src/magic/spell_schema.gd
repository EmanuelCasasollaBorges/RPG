class_name SpellSchema
## Contrato dos arquivos de magias, como descrito em `SchemaReader`.
##
## Distâncias em pés. `higher` é o que cada nível de espaço acima do da magia acrescenta.

const MAX_NAME_LENGTH := 28
const MAX_TEXT_LENGTH := 260
## Maior nível de magia que existe nas regras.
const MAX_LEVEL := 9

const SCHOOLS: Array[String] = [
	"abjuration", "conjuration", "divination", "enchantment", "evocation", "illusion", "necromancy",
	"transmutation",
]

const ACTION := "action"
const BONUS := "bonus"
const REACTION := "reaction"
const TEN_MINUTES := "ten_minutes"
## Tempo para conjurar. O que demora mais que um turno só se faz fora da luta.
const TIMES: Array[String] = [ACTION, BONUS, REACTION, TEN_MINUTES]

const INSTANT := "instant"
const ROUND := "round"
const MINUTE := "minute"
const HOUR := "hour"
const EIGHT_HOURS := "eight_hours"
## Do mais curto ao mais longo. O que cada um dura no jogo está em `SpellLife`.
const DURATIONS: Array[String] = [INSTANT, ROUND, MINUTE, TEN_MINUTES, HOUR, EIGHT_HOURS]

const ENEMY := "enemy"
const ALLY := "ally"
const ANYONE := "any"
const SELF := "self"

const SPHERE := "sphere"
const CONE := "cone"
const CUBE := "cube"
const LINE := "line"
const SQUARE := "square"
const SHAPES: Array[String] = [SPHERE, CONE, CUBE, LINE, SQUARE]

const OBJECT := "object"
const PARTY := "party"
## Em que uma magia serve fora da luta.
const WORLD_TARGETS: Array[String] = [SELF, ALLY, PARTY, OBJECT]

## Momentos em que uma zona age.
const ZONE_TIMES: Array[String] = ["appear", "enter", "start", "end"]

const _NAME := {"line": MAX_NAME_LENGTH}
const _FEET := {"int": [0, 1000]}
const _COUNT := {"int": [1, 20]}

const _TARGETS := {
	"required": {"who": {"choice": [ENEMY, ALLY, ANYONE, SELF]}},
	"optional": {
		"count": [_COUNT, 1],
		"higher": [{"int": [0, 5]}, 0],
		# O mesmo alvo pode ser escolhido mais de uma vez.
		"repeat": [SchemaReader.BOOL, false],
		# Distância máxima entre os alvos. Com 0, tanto faz.
		"spread": [_FEET, 0],
		# Tipos de criatura que servem, ou que não servem.
		"kinds": [{"list_of": SchemaReader.ID}, []],
		"not_kinds": [{"list_of": SchemaReader.ID}, []],
		"unarmored": [SchemaReader.BOOL, false],
		# Só em quem está de pé, morrendo ou morto.
		"state": [{"choice": ["alive", "dying", "dead"]}, "alive"],
	},
}

## Uma área sem `range` na magia parte de quem conjura. `size` é o raio da esfera, o comprimento do
## cone e da linha e o lado do cubo e do quadrado.
const _AREA := {
	"required": {"shape": {"choice": SHAPES}, "size": {"int": [5, 200]}},
	# Contorna obstáculos.
	"optional": {"spreads": [SchemaReader.BOOL, false]},
}

const _SAVE := {
	"required": {"attribute": {"choice": Attributes.ALL}},
	"optional": {
		# Quem passa sofre metade do dano.
		"half": [SchemaReader.BOOL, false],
		# O alvo tenta de novo no fim de cada turno dele.
		"repeat": [SchemaReader.BOOL, false],
		"ignores_cover": [SchemaReader.BOOL, false],
	},
}

## Até quando dura algo que não dura tanto quanto a magia.
const _UNTIL := {"choice": ["caster_start", "caster_end", "target_start"]}

## Efeitos de quem cai, entra ou fica em uma zona.
const _ZONE_EFFECTS: Dictionary[String, Dictionary] = {
	"damage": {
		"required": {"damage": SchemaReader.DICE, "type": {"choice": Damage.ALL}},
		"optional": {"higher": [SchemaReader.DICE, ""]},
	},
	"condition": {"required": {"condition": {"choice": Conditions.ALL}}, "optional": {}},
}

const _ZONE := {
	"required": {
		"when": {"list_of": {"choice": ZONE_TIMES}},
		"effects": {"list_of": {"variant": _ZONE_EFFECTS, "what": "um efeito de zona"}},
	},
	"optional": {
		# Andar nela custa o dobro.
		"slows": [SchemaReader.BOOL, false],
		# Acompanha quem a conjurou.
		"follows": [SchemaReader.BOOL, false],
		"who": [{"choice": [ENEMY, ANYONE]}, ANYONE],
	},
}

## Efeitos, pelo campo que identifica cada um. Quem os executa é o combate ou o grupo.
const EFFECTS: Dictionary[String, Dictionary] = {
	# O dano de um truque cresce com o nível de quem o conjura.
	"damage": {
		"required": {"damage": SchemaReader.DICE, "type": {"choice": Damage.ALL}},
		"optional": {"higher": [SchemaReader.DICE, ""]},
	},
	"heal": {
		"required": {"heal": SchemaReader.DICE},
		# Com `modifier`, soma o atributo de conjuração.
		"optional": {"higher": [SchemaReader.DICE, ""], "modifier": [SchemaReader.BOOL, true]},
	},
	"temporary": {
		"required": {"temporary": SchemaReader.DICE},
		"optional": {"higher_amount": [{"int": [0, 50]}, 0]},
	},
	"condition": {
		"required": {"condition": {"choice": Conditions.ALL}},
		# Acaba se o alvo atacar ou conjurar.
		"optional": {"is_fragile": [SchemaReader.BOOL, false]},
	},
	"cure": {"required": {"cure": {"list_of": {"choice": Conditions.ALL}}}, "optional": {}},
	"grant": {
		"required": {"grant": Boons.FIELDS},
		# `higher_amount` aumenta os pontos de vida do bônus.
		"optional": {"until": [_UNTIL, ""], "higher_amount": [{"int": [0, 50]}, 0]},
	},
	# Soma de pontos de vida que adormece, começando por quem tem menos.
	"sleep": {
		"required": {"sleep": SchemaReader.DICE},
		"optional": {"higher": [SchemaReader.DICE, ""]},
	},
	"push": {"required": {"push": {"int": [5, 60]}}, "optional": {}},
	"teleport": {"required": {"teleport": {"int": [5, 500]}}, "optional": {}},
	"zone": {"required": {"zone": _ZONE}, "optional": {}},
	# Ataca ao surgir e, depois, uma vez por turno, com a ação bônus. `step` é de quantos em quantos
	# níveis o dano cresce.
	"weapon": {
		"required": {"weapon": SchemaReader.DICE, "type": {"choice": Damage.ALL}},
		"optional": {
			"higher": [SchemaReader.DICE, ""], "step": [{"int": [1, 5]}, 1],
			"speed": [{"int": [5, 100]}, 20],
		},
	},
	"stabilize": {"required": {"stabilize": SchemaReader.BOOL}, "optional": {}},
	# Pontos de vida de quem volta da morte.
	"revive": {"required": {"revive": {"int": [1, 100]}}, "optional": {}},
	# Encerra as magias até este nível, e as maiores com um teste.
	"dispel": {"required": {"dispel": {"int": [1, 9]}}, "optional": {}},
	# Raio da luz forte, em pés.
	"light": {"required": {"light": {"int": [5, 120]}}, "optional": {}},
	# O que passa a ser sentido em volta.
	"sense": {"required": {"sense": {"choice": ["magic"]}}, "optional": {}},
	# Mexe em objetos a esta distância.
	"hand": {"required": {"hand": {"int": [5, 120]}}, "optional": {}},
	# Só muda um objeto que diga como reage.
	"open": {"required": {"open": SchemaReader.BOOL}, "optional": {}},
}

## Item que a magia exige e gasta.
const _COST := {"required": {"item": SchemaReader.ID}, "optional": {"count": [_COUNT, 1]}}

## O que se vê, com os nomes de `SpellArt`.
const _LOOK := {
	"required": {"color": {"line": 6}},
	"optional": {
		"projectile": [SchemaReader.ID, ""],
		"impact": [SchemaReader.ID, ""],
		"area": [SchemaReader.ID, ""],
		"aura": [SchemaReader.ID, ""],
		# Família de sons, de `data/audio/sets`, sem o `spell_` do começo.
		"sound": [SchemaReader.ID, ""],
	},
}

const SPELL := {
	"required": {
		"id": SchemaReader.ID,
		"name": _NAME,
		# Nome no SRD, para conferir.
		"srd": {"line": 40},
		"description": {"text": MAX_TEXT_LENGTH},
		"school": {"choice": SCHOOLS},
		# 0 para um truque.
		"level": {"int": [0, MAX_LEVEL]},
		"classes": {"list_of": SchemaReader.ID},
		"components": {"choice": ["V", "S", "VS", "VM", "VSM"]},
		"range": _FEET,
		"effects": {"list_of": {"variant": EFFECTS, "what": "um efeito de magia"}},
		"look": _LOOK,
	},
	"optional": {
		# O que mais acontece com um espaço maior, em poucas palavras.
		"higher_text": [{"line": 80}, ""],
		"material": [{"line": 80}, ""],
		"cost": [_COST, null],
		"time": [{"choice": TIMES}, ACTION],
		"ritual": [SchemaReader.BOOL, false],
		"duration": [{"choice": DURATIONS}, INSTANT],
		"concentration": [SchemaReader.BOOL, false],
		# Quem se escolhe na luta. Sem `targets` nem `area`, não serve nela.
		"targets": [_TARGETS, null],
		"area": [_AREA, null],
		"attack": [{"choice": ["melee", "ranged"]}, ""],
		# Vantagem no ataque contra quem usa metal.
		"favors_metal": [SchemaReader.BOOL, false],
		"save": [_SAVE, null],
		"world": [{"list_of": {"choice": WORLD_TARGETS}}, []],
	},
}
