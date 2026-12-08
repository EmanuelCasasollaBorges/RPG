class_name TalentSchema
## Contrato dos arquivos de `data/classes`: o que cada classe ganha em cada nível.
##
## Uma lista por nível começa no 1. A maior delas diz até que nível a classe está pronta.

const MAX_NAME_LENGTH := 28
const MAX_TEXT_LENGTH := 200
## Maior nível que os arquivos descrevem hoje. Para subir, basta completar as listas.
const READY_LEVELS := 5

const PASSIVE := "passive"
const FREE := "free"
const TIMES: Array[String] = [PASSIVE, FREE, "action", "bonus", "reaction"]

## Escolhas de quem sobe de nível.
const STYLE := "style"
const EXPERTISE := "expertise"
const ATTRIBUTE := "attribute"
const CANTRIPS := "cantrips"
const BOOK := "book"
const RACE_CANTRIP := "race_cantrip"

const _NAME := {"line": MAX_NAME_LENGTH}
const _TEXT := {"text": MAX_TEXT_LENGTH}
const _IDS := {"list_of": SchemaReader.ID}

const _OPTION := {
	"required": {"id": SchemaReader.ID, "name": _NAME, "description": _TEXT}, "optional": {}
}

const _CHOICE := {
	"required": {"kind": {"choice": [STYLE, EXPERTISE, ATTRIBUTE]}, "count": {"int": [1, 4]}},
	"optional": {"options": [{"list_of": _OPTION}, []], "suggested": [_IDS, []]},
}

const _TALENT := {
	"required": {
		"id": SchemaReader.ID, "name": _NAME, "description": _TEXT, "icon": SchemaReader.ID,
		"level": {"int": [1, 20]},
	},
	"optional": {
		"time": [{"choice": TIMES}, PASSIVE],
		# Usos em cada nível, e o descanso que os devolve.
		"uses": [{"list_of": {"int": [0, 20]}} , []],
		"recovery": [{"choice": ["", "short", "long"]}, ""],
		# Outro talento, dono dos usos que este gasta.
		"spends": [SchemaReader.ID, ""],
		"dice": [{"list_of": SchemaReader.DICE}, []],
		# Vem do caminho, e não da classe.
		"from_path": [SchemaReader.BOOL, false],
		# Armaduras que passa a dominar.
		"armor": [{"list_of": {"choice": ["light", "medium", "heavy", "shield"]}}, []],
		"choice": [_CHOICE, null],
	},
}

const _ALWAYS := {"required": {"level": {"int": [1, 20]}, "spells": _IDS}, "optional": {}}

const _CASTING := {
	"required": {
		"attribute": {"choice": Attributes.ALL},
		"cantrips": {"list_of": {"int": [0, 10]}},
		# Espaços de cada nível de magia, em cada nível da classe.
		"slots": {"list_of": {"list_of": {"int": [0, 10]}}},
		"suggested_cantrips": _IDS,
		"suggested_spells": _IDS,
	},
	"optional": {
		# Magias que entram no livro a cada nível. Sem livro, prepara-se qualquer uma da classe.
		"book": [{"list_of": {"int": [0, 10]}}, []],
		# Sempre preparadas, sem contar no limite.
		"always": [{"list_of": _ALWAYS}, []],
	},
}

const CLASS := {
	"required": {
		"id": SchemaReader.ID,
		"path": {
			"required": {"level": {"int": [1, 20]}, "name": _NAME, "description": _TEXT},
			"optional": {},
		},
		"talents": {"list_of": _TALENT},
	},
	"optional": {"casting": [_CASTING, null]},
}
