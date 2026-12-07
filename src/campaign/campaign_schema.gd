class_name CampaignSchema
## Contrato dos arquivos de campanha: campos, tipos e valores padrão.
##
## Cada objeto tem campos `required`, com seu tipo, e `optional`, com `[tipo, padrão]`. Um
## tipo é um valor de `Type`, outro objeto ou `{"list_of": tipo}`, que pode ter um `max` de
## itens. Listas obrigatórias precisam de ao menos um. O formato é explicado em
## `docs/CAMPANHAS.md`.

enum Type {
	ID,
	NAME,
	TEXT,
	OPTION_TEXT,
	OBJECTIVE_TEXT,
	NARRATION_TEXT,
	VERSION,
	COUNT,
	BOOL,
	MOOD,
	QUEST_KIND,
	QUEST_STATE,
	## Evento esperado, conferido com `GameEvent.SCHEMA`.
	EVENT_PATTERN,
	## Escolhas de `CharacterAppearance`.
	APPEARANCE,
	CONDITION,
	EFFECT,
	## O que conclui um objetivo.
	GOAL,
	ENTITY,
}

## Versão do formato que este jogo lê.
const FORMAT := 1
const MAX_NAME_LENGTH := 40
const MAX_TEXT_LENGTH := 400
## Respostas de diálogo. Com estes limites, a conversa sempre cabe na tela.
const MAX_OPTION_LENGTH := 90
const MAX_OPTIONS := 5
const MAX_NARRATION_LENGTH := 1200
## Climas de uma cena, à espera da trilha sonora.
const MOODS: Array[String] = ["calm", "cheerful", "mysterious", "tense", "sad", "triumphant"]
## Com estes limites, uma missão sempre cabe no diário.
const MAX_OBJECTIVE_LENGTH := 90
const MAX_OBJECTIVES := 10
const QUEST_KINDS: Array[String] = ["main", "side"]
## `inactive` reúne `locked` e `available`: a missão ainda não começou.
const QUEST_STATES: Array[String] = [
	"inactive", "locked", "available", "active", "completed", "failed"
]

const _IDS := {"list_of": Type.ID}
const _TEXTS := {"list_of": Type.TEXT}
const _CONDITIONS := {"list_of": Type.CONDITION}
const _EFFECTS := {"list_of": Type.EFFECT}

const _PLACE := {"required": {"map": Type.ID, "entry": Type.ID}, "optional": {}}

## Tranca: vale enquanto as condições forem verdade. Sem `if`, vale sempre.
const _LOCK := {"required": {"text": Type.TEXT}, "optional": {"if": [_CONDITIONS, []]}}

const _ITEM := {
	"required": {"id": Type.ID, "name": Type.NAME}, "optional": {"count": [Type.COUNT, 1]}
}

## O que o grupo recebe. `text` é a parte narrativa, como a gratidão de alguém. O resto só
## fica anotado, à espera do inventário e dos níveis.
const _REWARD := {
	"required": {},
	"optional": {
		"text": [Type.TEXT, ""],
		"gold": [Type.COUNT, 0],
		"experience": [Type.COUNT, 0],
		"items": [{"list_of": _ITEM}, []],
	},
}

const _CHAPTER := {
	"required": {
		"id": Type.ID, "name": Type.NAME, "description": Type.TEXT, "quests": _IDS
	},
	"optional": {},
}

const CAMPAIGN := {
	"required": {
		"format": Type.COUNT,
		"id": Type.ID,
		"name": Type.NAME,
		"description": Type.TEXT,
		"version": Type.VERSION,
		"start": _PLACE,
		"chapters": {"list_of": _CHAPTER},
	},
	"optional": {},
}

const _MAP := {
	"required": {"id": Type.ID, "name": Type.NAME, "scene": Type.ID},
	"optional": {"mood": [Type.MOOD, "calm"], "entities": [{"list_of": Type.ENTITY}, []]},
}

const _NPC := {
	"required": {
		"id": Type.ID, "name": Type.NAME, "race": Type.ID, "class": Type.ID, "dialogue": Type.ID
	},
	"optional": {"appearance": [Type.APPEARANCE, {}]},
}

const _DIALOGUE_START := {
	"required": {"node": Type.ID}, "optional": {"if": [_CONDITIONS, []]}
}

const _DIALOGUE_OPTION := {
	"required": {"text": Type.OPTION_TEXT},
	"optional": {"if": [_CONDITIONS, []], "effects": [_EFFECTS, []], "next": [Type.ID, ""]},
}

const _DIALOGUE_NODE := {
	"required": {"id": Type.ID, "text": Type.TEXT},
	"optional": {
		"effects": [_EFFECTS, []],
		"options": [{"list_of": _DIALOGUE_OPTION, "max": MAX_OPTIONS}, []],
		"next": [Type.ID, ""],
	},
}

const _DIALOGUE := {
	"required": {
		"id": Type.ID,
		"starts": {"list_of": _DIALOGUE_START},
		"nodes": {"list_of": _DIALOGUE_NODE},
	},
	"optional": {},
}

const _OBJECTIVE := {
	"required": {"id": Type.ID, "text": Type.OBJECTIVE_TEXT},
	"optional": {
		"after": [_IDS, []],
		"optional": [Type.BOOL, false],
		"hidden": [Type.BOOL, false],
		"goal": [Type.GOAL, {}],
		"done_when": [Type.EVENT_PATTERN, {}],
		"effects": [_EFFECTS, []],
	},
}

const _QUEST := {
	"required": {
		"id": Type.ID,
		"name": Type.NAME,
		"description": Type.TEXT,
		"objectives": {"list_of": _OBJECTIVE, "max": MAX_OBJECTIVES},
	},
	"optional": {
		"kind": [Type.QUEST_KIND, "main"],
		"requires": [_CONDITIONS, []],
		"reward": [_REWARD, null],
		"on_complete": [_EFFECTS, []],
		"on_fail": [_EFFECTS, []],
	},
}

const _ENEMY := {"required": {"name": Type.NAME, "count": Type.COUNT}, "optional": {}}

const _ENCOUNTER := {
	"required": {
		"id": Type.ID,
		"name": Type.NAME,
		"description": Type.TEXT,
		"map": Type.ID,
		"spot": Type.ID,
		"when": Type.EVENT_PATTERN,
		"enemies": {"list_of": _ENEMY},
	},
	"optional": {"if": [_CONDITIONS, []], "on_victory": [_EFFECTS, []]},
}

const _NARRATION := {
	"required": {"id": Type.ID, "when": Type.EVENT_PATTERN},
	"optional": {
		"if": [_CONDITIONS, []],
		"after": [_IDS, []],
		"title": [Type.NAME, ""],
		"text": [Type.NARRATION_TEXT, ""],
		"wait": [Type.BOOL, false],
		"record": [Type.BOOL, false],
		"repeat": [Type.BOOL, false],
		"effects": [_EFFECTS, []],
	},
}

## Elementos da campanha. O nome é também o da pasta em que ficam os arquivos.
const COLLECTIONS: Dictionary[String, Dictionary] = {
	"maps": _MAP,
	"npcs": _NPC,
	"dialogues": _DIALOGUE,
	"quests": _QUEST,
	"encounters": _ENCOUNTER,
	"narrations": _NARRATION,
}

## Estados de cada tipo de objeto. O primeiro é o inicial, e o segundo, o de depois do uso.
const OBJECT_STATES: Dictionary[String, Array] = {
	"door": ["closed", "open"],
	"chest": ["closed", "open"],
	"sign": ["unread", "read"],
	"book": ["unread", "read"],
	"lever": ["off", "on"],
	"clue": ["hidden", "found"],
	"campfire": ["unlit", "lit"],
	"exit": ["unused", "used"],
}

## O que pode ser colocado em um mapa, pelo valor de `kind`.
static var ENTITIES: Dictionary[String, Dictionary] = {
	"npc": {
		"required": {"kind": Type.ID, "spot": Type.ID, "npc": Type.ID},
		"optional": {"if": [_CONDITIONS, []]},
	},
	"region": {
		"required": {"kind": Type.ID, "spot": Type.ID, "id": Type.ID},
		"optional": {"if": [_CONDITIONS, []], "radius": [Type.COUNT, 96]},
	},
	"door": _create_object({}, {"pages": [_TEXTS, []], "to": [_PLACE, null]}),
	"chest": _create_object(
		{"pages": _TEXTS},
		{"empty_text": [Type.TEXT, "Está vazio."], "loot": [_REWARD, null]}
	),
	"sign": _create_object({"pages": _TEXTS}),
	"book": _create_object({"pages": _TEXTS}),
	"lever": _create_object({}, {
		"pages": [_TEXTS, []], "toggles": [Type.BOOL, false], "effects_off": [_EFFECTS, []]
	}),
	"clue": _create_object({"pages": _TEXTS}),
	"campfire": _create_object({}, {
		"pages": [_TEXTS, []], "rest_text": [Type.TEXT, "O grupo se aquece junto ao fogo."]
	}),
	"exit": _create_object({"to": _PLACE}, {"pages": [_TEXTS, []]}),
}

## Condições, pelo campo que identifica cada uma. Uma lista exige que todas sejam verdade.
const CONDITIONS: Dictionary[String, Dictionary] = {
	"flag": {"required": {"flag": Type.ID}, "optional": {"is": [Type.BOOL, true]}},
	"quest": {"required": {"quest": Type.ID, "is": Type.QUEST_STATE}, "optional": {}},
	"objective": {
		"required": {"objective": Type.ID, "of": Type.ID}, "optional": {"is": [Type.BOOL, true]}
	},
	"object": {"required": {"object": Type.ID, "is": Type.ID}, "optional": {}},
	"decision": {"required": {"decision": Type.ID, "is": Type.ID}, "optional": {}},
	"race": {"required": {"race": Type.ID}, "optional": {}},
	"class": {"required": {"class": Type.ID}, "optional": {}},
	"attribute": {"required": {"attribute": Type.ID, "min": Type.COUNT}, "optional": {}},
	"any": {"required": {"any": _CONDITIONS}, "optional": {}},
	"not": {"required": {"not": Type.CONDITION}, "optional": {}},
}

## Efeitos, pelo campo que identifica cada um.
const EFFECTS: Dictionary[String, Dictionary] = {
	"set_flag": {"required": {"set_flag": Type.ID}, "optional": {}},
	"clear_flag": {"required": {"clear_flag": Type.ID}, "optional": {}},
	"start_quest": {"required": {"start_quest": Type.ID}, "optional": {}},
	"fail_quest": {"required": {"fail_quest": Type.ID}, "optional": {}},
	"complete_objective": {
		"required": {"complete_objective": Type.ID, "of": Type.ID}, "optional": {}
	},
	"reveal_objective": {
		"required": {"reveal_objective": Type.ID, "of": Type.ID}, "optional": {}
	},
	"decide": {"required": {"decide": Type.ID, "as": Type.ID}, "optional": {}},
	"reward": {"required": {"reward": _REWARD, "id": Type.ID}, "optional": {}},
	"set_object": {"required": {"set_object": Type.ID, "to": Type.ID}, "optional": {}},
	"journal": {"required": {"journal": Type.TEXT}, "optional": {}},
	"narrate": {
		"required": {"narrate": Type.NARRATION_TEXT},
		"optional": {"title": [Type.NAME, ""], "wait": [Type.BOOL, false]},
	},
	"mood": {"required": {"mood": Type.MOOD}, "optional": {}},
	"travel": {"required": {"travel": _PLACE}, "optional": {}},
}

## Metas dos objetivos, pelo campo que identifica cada uma.
const GOALS: Dictionary[String, Dictionary] = {
	"talk": {"required": {"talk": Type.ID}, "optional": {}},
	"return": {"required": {"return": Type.ID}, "optional": {}},
	"find": {"required": {"find": Type.ID}, "optional": {}},
	"investigate": {"required": {"investigate": Type.ID}, "optional": {}},
	"open": {"required": {"open": Type.ID}, "optional": {}},
	"activate": {"required": {"activate": Type.ID}, "optional": {}},
	"visit": {"required": {"visit": Type.ID}, "optional": {}},
	"reach": {"required": {"reach": Type.ID}, "optional": {}},
	"decide": {"required": {"decide": Type.ID}, "optional": {}},
}

## Tipos de objeto que servem a cada meta sobre objetos.
const GOAL_OBJECT_KINDS: Dictionary[String, Array] = {
	"investigate": ["clue", "sign", "book"],
	"open": ["chest", "door"],
	"activate": ["lever", "campfire"],
}


## Campos comuns a todos os objetos, somados aos próprios de um tipo.
static func _create_object(required := {}, optional := {}) -> Dictionary:
	return {
		"required": {
			"kind": Type.ID, "spot": Type.ID, "id": Type.ID, "name": Type.NAME
		}.merged(required),
		"optional": {
			"if": [_CONDITIONS, []],
			"look": [Type.ID, ""],
			"state": [Type.ID, ""],
			"action": [Type.NAME, ""],
			"locked": [_LOCK, null],
			"effects": [_EFFECTS, []],
		}.merged(optional),
	}
