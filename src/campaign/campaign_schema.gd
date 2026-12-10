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
	CHECK_TEXT,
	## Motivo de uma vantagem ou desvantagem.
	REASON_TEXT,
	DIFFICULTY,
	CHECK_KIND,
	CHECK_WHO,
	CHECK_RETRY,
	CHECK_STATE,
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
const MAX_SHOTS := 12
const MAX_SUBTITLE_LENGTH := 110
const MAX_CONSEQUENCES := 32
## Segue sozinha, com alguém confirmando ou com todos confirmando.
const NARRATION_ENDS: Array[String] = ["continue", "anyone", "everyone"]
## Climas de uma cena, que a trilha sonora acompanha.
const MOODS: Array[String] = ["calm", "cheerful", "mysterious", "tense", "sad", "triumphant"]
## Com estes limites, uma missão sempre cabe no diário.
const MAX_OBJECTIVE_LENGTH := 90
const MAX_OBJECTIVES := 10
const QUEST_KINDS: Array[String] = ["main", "side"]
## `inactive` reúne `locked` e `available`: a missão ainda não começou.
const QUEST_STATES: Array[String] = [
	"inactive", "locked", "available", "active", "completed", "failed"
]

## Com estes limites, um teste sempre cabe na janela.
const MAX_CHECK_LENGTH := 200
const MAX_REASON_LENGTH := 30
const MAX_REASONS := 3
const MAX_DIFFICULTY := 30
const CHECK_KINDS: Array[String] = ["ability", "save"]
## Quem rola: quem agiu, qualquer um que se ofereça ou todos.
const CHECK_WHO: Array[String] = ["actor", "anyone", "group"]
## Depois de uma falha: nunca mais, uma vez por personagem ou à vontade.
const CHECK_RETRIES: Array[String] = ["never", "each", "always"]
const CHECK_STATES: Array[String] = ["untried", "passed", "failed"]

## `over` reúne `won` e `avoided`: o caminho está livre. Quem fugiu ainda pode encontrá-los de novo.
## `surrendered`: vencido com algum inimigo rendido, o que também conta como `won`.
const ENCOUNTER_STATES: Array[String] = [
	"pending", "won", "avoided", "fled", "over", "surrendered"
]
const ENCOUNTER_OUTCOMES: Array[String] = ["won", "avoided", "fled"]
## Tamanhos de grupo previstos em cada quantidade de inimigos, de 1 a 4 heróis.
const PARTY_SIZES := 4
## Inimigos ao mesmo tempo. Com este limite, a ordem dos turnos cabe na tela.
const MAX_ENEMIES := 8
const MAX_GOODS := 40

## Partes do dia, na ordem. Cada uma começa na hora que está em `docs/REST_DESIGN.md`.
const PERIODS: Array[String] = ["morning", "afternoon", "dusk", "night"]
## Ambientes dos mapas.
const SETTINGS: Array[String] = ["village", "forest", "tavern", "house", "cave", "road", "castle"]
## Ambientes que tomam o lugar do mapa por um tempo.
const CAMP_SETTING := "camp"
const BATTLE_SETTING := "battle"
## O que se ouve em uma cena.
const SOUND_KINDS: Array[String] = ["music", "ambience"]
## No lugar de uma música ou de um ambiente, volta aos que a cena teria sem o pedido.
const SCENE_SOUND := "scene"
## Hora em que a aventura começa, sem `clock`.
const DEFAULT_START_HOUR := 8

## Mapa da região: largura e altura, em quadrinhos, nas proporções da tela.
const REGION_SIZE := Vector2i(96, 54)
const PLACE_KINDS: Array[String] = [
	"village", "town", "farm", "forest", "cave", "mine", "ruin", "tower", "camp", "castle", "shrine",
	"landmark",
]
## Desenhos do mapa da região: áreas (`forest`, `lake`, `marsh`, `fields`), linhas (`river`) e
## sequências de símbolos (`mountains`, `hills`).
const FEATURE_KINDS: Array[String] = [
	"forest", "lake", "marsh", "fields", "river", "mountains", "hills"
]
const MAX_ROAD_HOURS := 72

const _IDS := {"list_of": Type.ID}
const _TRANSITION := {"choice": ["smooth", "slow", "cut"]}
const _TEXTS := {"list_of": Type.TEXT}
const _CONDITIONS := {"list_of": Type.CONDITION}
const _EFFECTS := {"list_of": Type.EFFECT}

const _PLACE := {"required": {"map": Type.ID, "entry": Type.ID}, "optional": {}}

## Tranca: vale enquanto as condições forem verdade. Sem `if`, vale sempre. Passar no teste de
## `check` também a abre.
const _LOCK := {
	"required": {"text": Type.TEXT},
	"optional": {"if": [_CONDITIONS, []], "check": [Type.ID, ""]},
}

## Como um objeto reage a uma magia lançada nele, uma só vez. Vale a primeira cujo `if` for verdade.
const _REACTION := {
	"required": {"spell": Type.ID},
	"optional": {
		"if": [_CONDITIONS, []],
		"pages": [_TEXTS, []],
		"effects": [_EFFECTS, []],
		# Quem conjura também usa o objeto, mesmo trancado.
		"use": [Type.BOOL, false],
	},
}

## Magia que há em um objeto. Só aparece a quem conjurou algo que a sente.
const _AURA := {
	"required": {"school": {"choice": SpellSchema.SCHOOLS}, "text": Type.TEXT},
	"optional": {"effects": [_EFFECTS, []]},
}

## Um item do jogo ou da campanha.
const _ITEM := {"required": {"id": Type.ID}, "optional": {"count": [{"int": [1, 999]}, 1]}}

## O que o grupo recebe. `text` é a parte narrativa, como a gratidão de alguém.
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
	# O que o capítulo foi, contado depois que acaba, na recapitulação do mestre.
	"optional": {"recap": [Type.TEXT, ""]},
}

## Frases da recapitulação: cada escolha de cada decisão e as que ligam as partes.
const _RECAPS := {
	"required": {},
	"optional": {
		"decisions": [{"map_of": {"map_of": Type.TEXT}}, {}],
		"texts": [{"map_of": Type.TEXT}, {}],
	},
}

## Com ele, o tempo passa enquanto o grupo explora, e os mapas ao ar livre seguem a hora.
const _CLOCK := {
	"required": {},
	"optional": {
		"start": [{"int": [0, 23]}, DEFAULT_START_HOUR],
		# Minutos da aventura a cada minuto de exploração.
		"pace": [{"int": [0, 600]}, 40],
	},
}

static var CAMPAIGN := {
	"required": {
		"format": Type.COUNT,
		"id": Type.ID,
		"name": Type.NAME,
		"description": Type.TEXT,
		"version": Type.VERSION,
		"start": _PLACE,
		"chapters": {"list_of": _CHAPTER},
	},
	"optional": {
		"show_difficulty": [Type.BOOL, true],
		# Peças de ouro que cada personagem traz para o grupo.
		"gold": [{"int": [0, 10_000]}, 0],
		# Conta o peso do que cada um carrega.
		"carry_limit": [Type.BOOL, true],
		"clock": [_CLOCK, null],
		# Descansos curtos entre dois longos.
		"short_rests": [{"int": [0, 9]}, 2],
		# Idioma dos textos, e das vozes que os acompanham.
		"language": [SchemaReader.LANGUAGE, NarrationSchema.DEFAULT_LANGUAGE],
		"recaps": [_RECAPS, {"decisions": {}, "texts": {}}],
		"region": [_REGION, null],
	},
}

## Música e ambiente no lugar dos que o jogo escolheria. Vale a primeira opção, com `if` verdadeiro,
## que tem cada um.
const _SOUNDS := {"list_of": {
	"required": {},
	"optional": {"if": [_CONDITIONS, []], "music": [Type.ID, ""], "ambience": [Type.ID, ""]},
}, "max": 12}

const _JSON_FILES: Array[String] = ["json"]

const _REGION_POINT := {"list_of": {"int": [0, 96]}, "min": 2, "max": 2}

const _FEATURE := {
	"required": {
		"kind": {"choice": FEATURE_KINDS},
		"points": {"list_of": _REGION_POINT, "min": 1, "max": 48},
	},
	"optional": {"name": [Type.NAME, ""]},
}

## Nome e desenhos do mapa da região. Os lugares e as estradas são coleções.
const _REGION := {
	"required": {"name": Type.NAME},
	"optional": {"features": [{"list_of": _FEATURE, "max": 60}, []]},
}

## Um lugar do mapa da região. Com `map`, o grupo pode viajar até ele e chega por `entry`; `inside`
## são outros mapas que ficam nele, como o interior de uma casa. Sem `known_if`, só aparece depois de
## visitado; com uma lista, quando ela for verdade (vazia, desde o começo).
const _REGION_PLACE := {
	"required": {"id": Type.ID, "name": Type.NAME, "kind": {"choice": PLACE_KINDS}, "at": _REGION_POINT},
	"optional": {
		"description": [Type.TEXT, ""],
		"map": [Type.ID, ""],
		"entry": [Type.ID, ""],
		"inside": [_IDS, []],
		"known_if": [_CONDITIONS, null],
	},
}

## O que pode acontecer no caminho, uma só vez. `chance` vai de 1 a 100. Um efeito `travel` interrompe
## a viagem no lugar para onde leva.
const _ROAD_EVENT := {
	"required": {"id": Type.ID, "effects": _EFFECTS},
	"optional": {"if": [_CONDITIONS, []], "chance": [{"int": [1, 100]}, 100]},
}

## Uma estrada entre dois lugares, nos dois sentidos. Aparece quando os dois são conhecidos e
## `known_if` for verdade. `points` são as curvas, de `from` para `to`.
const _ROAD := {
	"required": {
		"id": Type.ID, "from": Type.ID, "to": Type.ID, "hours": {"int": [1, MAX_ROAD_HOURS]},
	},
	"optional": {
		"name": [Type.NAME, ""],
		"known_if": [_CONDITIONS, []],
		"points": [{"list_of": _REGION_POINT, "max": 24}, []],
		"events": [{"list_of": _ROAD_EVENT, "max": 12}, []],
	},
}

## Um mapa usa um cenário do jogo, `scene`, ou um mapa da pasta da campanha, `layout`.
const _MAP := {
	"required": {"id": Type.ID, "name": Type.NAME},
	"optional": {
		"scene": [Type.ID, ""],
		"layout": [{"file": _JSON_FILES}, ""],
		"mood": [Type.MOOD, "calm"],
		"setting": [{"choice": SETTINGS}, "road"],
		"sounds": [_SOUNDS, []],
		"entities": [{"list_of": Type.ENTITY}, []],
	},
}

const _NPC := {
	"required": {
		"id": Type.ID, "name": Type.NAME, "race": Type.ID, "class": Type.ID, "dialogue": Type.ID
	},
	"optional": {
		"appearance": [Type.APPEARANCE, {}],
		# Item de cada lugar de `Equipment`. Sem ele, o personagem usa o inicial da classe.
		"equipment": [{"map_of": Type.ID, "keys": Equipment.SLOTS}, {}],
	},
}

const _DIALOGUE_START := {
	"required": {"node": Type.ID}, "optional": {"if": [_CONDITIONS, []]}
}

## Teste pedido por uma resposta, e a fala que vem depois de cada resultado.
const _OPTION_CHECK := {
	"required": {"id": Type.ID, "success": Type.ID, "failure": Type.ID}, "optional": {}
}

const _DIALOGUE_OPTION := {
	"required": {"text": Type.OPTION_TEXT},
	"optional": {
		"if": [_CONDITIONS, []],
		"effects": [_EFFECTS, []],
		"next": [Type.ID, ""],
		"check": [_OPTION_CHECK, null],
	},
}

const _DIALOGUE_NODE := {
	"required": {"id": Type.ID, "text": Type.TEXT},
	"optional": {
		"effects": [_EFFECTS, []],
		"options": [{"list_of": _DIALOGUE_OPTION, "max": MAX_OPTIONS}, []],
		"group_vote": [Type.BOOL, false],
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
		# Lugar do mapa da região que o objetivo marca enquanto estiver aberto.
		"place": [Type.ID, ""],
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
		# O que o grupo viveu nela, contado depois que acaba.
		"recap": [Type.TEXT, ""],
	},
}

## Quantos inimigos há para 1, 2, 3 e 4 heróis.
const _AMOUNTS := {
	"list_of": {"int": [0, MAX_ENEMIES]}, "min": PARTY_SIZES, "max": PARTY_SIZES
}

## Inimigos de uma espécie. `story` e `challenge` trocam as quantidades nessas dificuldades.
const _ENEMY := {
	"required": {"creature": Type.ID, "count": _AMOUNTS},
	"optional": {
		"name": [Type.NAME, ""],
		"spot": [Type.ID, ""],
		# Alguém que já está no mapa, com quem se pode conversar, e que entra na luta.
		"npc": [Type.ID, ""],
		"story": [_AMOUNTS, null],
		"challenge": [_AMOUNTS, null],
		"behavior": [{"choice": CreatureSchema.BEHAVIORS}, ""],
		"group": [Type.ID, ""],
		"round": [{"int": [1, 20]}, 1],
	},
}

## Objeto do mapa que serve de arma na luta: fere quem estiver perto e não resistir.
const _BATTLE_OBJECT := {
	"required": {
		"object": Type.ID,
		"action": Type.NAME,
		"damage": SchemaReader.DICE,
		"type": {"choice": Damage.ALL},
		"save": {"choice": Attributes.ALL},
		"difficulty": Type.DIFFICULTY,
	},
	"optional": {
		"radius": [{"int": [5, 30]}, 5],
		"uses": [{"int": [1, 9]}, 1],
		"condition": [{"choice": Conditions.ALL}, ""],
	},
}

static var _ENCOUNTER := {
	"required": {
		"id": Type.ID,
		"name": Type.NAME,
		"description": Type.TEXT,
		"map": Type.ID,
		"spot": Type.ID,
		"enemies": {"list_of": _ENEMY, "max": MAX_ENEMIES},
	},
	"optional": {
		"when": [Type.EVENT_PATTERN, {}],
		"if": [_CONDITIONS, []],
		# Voz da descrição.
		"voice": [NarrationSchema.VOICE, NarrationSchema.DEFAULT_VOICE],
		# Os inimigos já aparecem no mapa antes da luta.
		"visible": [Type.BOOL, true],
		# Os inimigos estão escondidos e podem pegar o grupo de surpresa.
		"ambush": [Type.BOOL, false],
		# O grupo é que pega os inimigos de surpresa.
		"surprised_if": [_CONDITIONS, []],
		"goal": [{"variant": BATTLE_GOALS, "what": "um objetivo de luta"}, null],
		"retreat": [Type.BOOL, true],
		# Música da luta, no lugar da comum.
		"music": [Type.ID, ""],
		# Porcentagem da força dos inimigos que, ao restar, põe todos em fuga.
		"flee_at": [{"int": [0, 99]}, 0],
		"objects": [{"list_of": _BATTLE_OBJECT, "max": 4}, []],
		"reward": [_REWARD, null],
		"victory_text": [Type.TEXT, ""],
		"retreat_text": [Type.TEXT, ""],
		"defeat_text": [Type.TEXT, ""],
		"on_victory": [_EFFECTS, []],
		"on_retreat": [_EFFECTS, []],
		"on_avoid": [_EFFECTS, []],
	},
}

## Objetivos de uma luta que não precisam de vencer todos.
const BATTLE_GOALS: Dictionary[String, Dictionary] = {
	"defeat": {"required": {"defeat": Type.ID}, "optional": {}},
	"survive": {"required": {"survive": {"int": [1, 20]}}, "optional": {}},
}

const _REASON := {"required": {"text": Type.REASON_TEXT}, "optional": {"if": [_CONDITIONS, []]}}

const _CHECK := {
	"required": {
		"id": Type.ID,
		"name": Type.NAME,
		"text": Type.CHECK_TEXT,
		"difficulty": Type.DIFFICULTY,
		"success_text": Type.CHECK_TEXT,
		"failure_text": Type.CHECK_TEXT,
	},
	"optional": {
		"kind": [Type.CHECK_KIND, "ability"],
		"attribute": [Type.ID, ""],
		"skill": [Type.ID, ""],
		"tool": [Type.ID, ""],
		"against": [Type.ID, ""],
		"when": [Type.EVENT_PATTERN, {}],
		"if": [_CONDITIONS, []],
		"who": [Type.CHECK_WHO, "anyone"],
		"only": [_CONDITIONS, []],
		"advantage": [{"list_of": _REASON, "max": MAX_REASONS}, []],
		"disadvantage": [{"list_of": _REASON, "max": MAX_REASONS}, []],
		"help": [Type.BOOL, true],
		"retry": [Type.CHECK_RETRY, "never"],
		# Sem este campo, vale o da campanha.
		"show_difficulty": [Type.BOOL, null],
		"on_success": [_EFFECTS, []],
		"on_failure": [_EFFECTS, []],
		"decisive": [Type.BOOL, false],
	},
}

## Parte da imagem que a câmera mostra: o centro, em porcentagem, e a aproximação. Com 100, a imagem
## cobre a tela.
const _FRAMING := {
	"required": {},
	"optional": {
		"x": [{"int": [0, 100]}, 50], "y": [{"int": [0, 100]}, 50],
		"zoom": [{"int": [100, 300]}, 100],
	},
}

## Uma tomada de uma cena.
static var _SHOT := {
	"required": {},
	"optional": {
		"image": [{"file": ContentFiles.IMAGES}, ""],
		"text": [Type.TEXT, ""],
		# O texto continua o parágrafo da tomada anterior, em vez de começar outro.
		"continues": [Type.BOOL, false],
		"voice": [NarrationSchema.VOICE, NarrationSchema.DEFAULT_VOICE],
		# Letreiro no meio da tela. `chapter` usa o nome de um capítulo.
		"title": [Type.NAME, ""],
		"subtitle": [{"line": MAX_SUBTITLE_LENGTH}, ""],
		"chapter": [Type.ID, ""],
		# A câmera passa de um enquadramento ao outro. Sem `to`, fica parada.
		"from": [_FRAMING, {"x": 50, "y": 50, "zoom": 100}],
		"to": [_FRAMING, null],
		# Duração mínima, em milissegundos. A voz ou a leitura podem pedir mais.
		"time": [{"int": [0, 30_000]}, 0],
		"fade": [{"choice": ["cross", "black", "cut"]}, "cross"],
		"music": [Type.ID, ""],
		"sound": [Type.ID, ""],
	},
}

## Fim da campanha: o resumo que aparece depois da narração.
const _CLOSING := {
	"required": {},
	"optional": {
		"title": [Type.NAME, "Fim"],
		# O que veio do que o grupo fez. Só aparece o que tiver as condições verdadeiras.
		"consequences": [{"list_of": {
			"required": {"text": Type.TEXT}, "optional": {"if": [_CONDITIONS, []]},
		}, "max": MAX_CONSEQUENCES}, []],
		"credits": [{"list_of": {"line": MAX_SUBTITLE_LENGTH}, "max": 16}, []],
	},
}

static var _NARRATION := {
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
		"voice": [NarrationSchema.VOICE, NarrationSchema.DEFAULT_VOICE],
		# Conta em uma cena, com estas tomadas. O texto é o delas.
		"shots": [{"list_of": _SHOT, "max": MAX_SHOTS}, []],
		# Música enquanto ela estiver na tela, ou `silence`. Depois, volta a da cena.
		"music": [Type.ID, ""],
		# O grupo pode pular a cena.
		"skip": [Type.BOOL, true],
		# O que é preciso para seguir depois do fim. Vazio, uma cena segue sozinha, e uma janela
		# espera alguém.
		"then": [{"choice": NARRATION_ENDS}, ""],
		"closing": [_CLOSING, null],
	},
}

## Algo à venda. Sem `count`, nunca acaba. `price`, em peças de cobre, troca o do catálogo.
const _GOOD := {
	"required": {"item": Type.ID},
	"optional": {
		"count": [{"int": [1, 999]}, 0],
		"price": [{"int": [1, 1_000_000]}, 0],
		"if": [_CONDITIONS, []],
	},
}

## Desconto ou aumento, em porcentagem, e o motivo que aparece na loja.
const _PRICE_RULE := {
	"required": {"text": Type.REASON_TEXT, "percent": {"int": [-50, 100]}, "if": _CONDITIONS},
	"optional": {},
}

const _SHOP := {
	"required": {
		"id": Type.ID, "name": Type.NAME, "npc": Type.ID,
		"stock": {"list_of": _GOOD, "max": MAX_GOODS},
	},
	"optional": {
		# Categorias que a loja também compra.
		"buys": [{"list_of": {"choice": ItemSchema.CATEGORIES}}, []],
		"prices": [{"list_of": _PRICE_RULE, "max": MAX_REASONS}, []],
	},
}

## Conversa do grupo junto ao fogo. `{hero}` é o nome de quem cumpre as condições, ou de qualquer um.
const _TALK := {
	"required": {"id": Type.ID, "name": Type.OBJECTIVE_TEXT, "pages": _TEXTS},
	# Os efeitos só acontecem na primeira vez.
	"optional": {"if": [_CONDITIONS, []], "effects": [_EFFECTS, []]},
}

## Algo que pode acontecer, uma só vez, durante um descanso longo.
static var _NIGHT := {
	"required": {"id": Type.ID, "text": Type.NARRATION_TEXT},
	"optional": {
		"title": [Type.NAME, ""],
		"if": [_CONDITIONS, []],
		# Acorda o grupo no meio da noite, e o descanso não vale.
		"interrupts": [Type.BOOL, false],
		# Só acontece se o mestre pedir. O do jogo pede depois que as outras noites acabam.
		"asked": [Type.BOOL, false],
		"effects": [_EFFECTS, []],
		"voice": [NarrationSchema.VOICE, NarrationSchema.DEFAULT_VOICE],
	},
}

## Campos comuns aos lugares em que o grupo descansa.
static var _REST_PLACE := {
	# Sem as condições, o lugar recusa o grupo com `closed_text`.
	"if": [_CONDITIONS, []],
	"closed_text": [Type.TEXT, "Agora não dá para descansar aqui."],
	"text": [Type.TEXT, ""],
	"rests": [{"list_of": {"choice": Hero.RESTS}}, Hero.RESTS],
	"talks": [{"list_of": _TALK, "max": 8}, []],
	"nights": [{"list_of": _NIGHT, "max": 12}, []],
}

## Acampamento em volta de uma fogueira do mapa.
static var _CAMP := {
	"required": {"id": Type.ID, "name": Type.NAME, "object": Type.ID},
	"optional": {
		# Há comida no lugar. Sem isso, cada um come do que o grupo levar.
		"meal": [Type.BOOL, false],
		# Cenário, de `src/world/camps`.
		"scene": [Type.ID, "clearing"],
		"sounds": [_SOUNDS, []],
	}.merged(_REST_PLACE),
}

## Hospedagem. O preço é por pessoa, em peças de cobre.
static var _INN := {
	"required": {"id": Type.ID, "name": Type.NAME, "price": {"int": [0, 100_000]}},
	"optional": {
		"meal": [Type.BOOL, true],
		"prices": [{"list_of": _PRICE_RULE, "max": MAX_REASONS}, []],
		# Com estas condições, a noite é de graça, por `free_text`.
		"free_if": [_CONDITIONS, []],
		"free_text": [Type.REASON_TEXT, "Por conta da casa"],
	}.merged(_REST_PLACE),
}

## Elementos da campanha. O nome é também o da pasta em que ficam os arquivos.
static var COLLECTIONS: Dictionary[String, Dictionary] = {
	"maps": _MAP,
	"npcs": _NPC,
	"dialogues": _DIALOGUE,
	"quests": _QUEST,
	"encounters": _ENCOUNTER,
	"narrations": _NARRATION,
	"checks": _CHECK,
	# Só os da própria campanha. Os do jogo já existem em todas.
	"items": ItemSchema.ITEM,
	"shops": _SHOP,
	"camps": _CAMP,
	"inns": _INN,
	"places": _REGION_PLACE,
	"roads": _ROAD,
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
		"pages": [_TEXTS, []], "rest_text": [Type.TEXT, "O grupo se aquece junto ao fogo."],
		# Descanso que este fogo permite, uma só vez. Sem ele, só o texto.
		"rest": [{"choice": Hero.RESTS}, ""],
		# Ninguém precisa gastar a própria comida.
		"meal": [Type.BOOL, false],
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
	"proficient": {"required": {"proficient": Type.ID}, "optional": {}},
	"passive": {"required": {"passive": Type.ID, "min": Type.COUNT}, "optional": {}},
	"check": {"required": {"check": Type.ID, "is": Type.CHECK_STATE}, "optional": {}},
	"encounter": {
		"required": {"encounter": Type.ID, "is": {"choice": ENCOUNTER_STATES}}, "optional": {}
	},
	# O grupo já descansou no lugar ou no momento com esse identificador.
	"rested": {"required": {"rested": Type.ID}, "optional": {"is": [Type.BOOL, true]}},
	# Quem age leva o item, ou ele está na bolsa do grupo. Sem ninguém agindo, basta alguém ter.
	"item": {
		"required": {"item": Type.ID},
		"optional": {"count": [{"int": [1, 999]}, 1], "is": [Type.BOOL, true]},
	},
	# Alguém do grupo leva uma luz forte, como uma tocha acesa.
	"light": {"required": {"light": Type.BOOL}, "optional": {}},
	# Quem age consegue conjurar a magia agora.
	"can_cast": {"required": {"can_cast": Type.ID}, "optional": {}},
	# O grupo tem ao menos tantas peças de ouro.
	"gold": {"required": {"gold": {"int": [1, 10_000]}}, "optional": {}},
	# Parte do dia.
	"time": {
		"required": {"time": {"choice": PERIODS}}, "optional": {"is": [Type.BOOL, true]}
	},
	# Já é esse dia da aventura, ou depois dele.
	"day": {"required": {"day": {"int": [1, 10_000]}}, "optional": {}},
	"any": {"required": {"any": _CONDITIONS}, "optional": {}},
	"not": {"required": {"not": Type.CONDITION}, "optional": {}},
}

## Efeitos, pelo campo que identifica cada um.
static var EFFECTS: Dictionary[String, Dictionary] = {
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
		"optional": {
			"title": [Type.NAME, ""], "wait": [Type.BOOL, false],
			"voice": [NarrationSchema.VOICE, NarrationSchema.DEFAULT_VOICE],
		},
	},
	"mood": {"required": {"mood": Type.MOOD}, "optional": {}},
	# Valem até o grupo mudar de mapa.
	"music": {"required": {"music": Type.ID}, "optional": {"transition": [_TRANSITION, "smooth"]}},
	"ambience": {
		"required": {"ambience": Type.ID}, "optional": {"transition": [_TRANSITION, "smooth"]}
	},
	"sound": {"required": {"sound": Type.ID}, "optional": {}},
	"travel": {"required": {"travel": _PLACE}, "optional": {}},
	"check": {"required": {"check": Type.ID}, "optional": {}},
	"damage": {
		"required": {"damage": {"int": [1, 100]}, "type": {"choice": Damage.ALL}, "id": Type.ID},
		"optional": {},
	},
	"start_encounter": {"required": {"start_encounter": Type.ID}, "optional": {}},
	"avoid_encounter": {"required": {"avoid_encounter": Type.ID}, "optional": {}},
	# O grupo descansa uma só vez por `id`.
	"rest": {
		"required": {"rest": {"choice": Hero.RESTS}, "id": Type.ID},
		"optional": {"meal": [Type.BOOL, false]},
	},
	"open_shop": {"required": {"open_shop": Type.ID}, "optional": {}},
	"restock": {"required": {"restock": Type.ID}, "optional": {}},
	"open_inn": {"required": {"open_inn": Type.ID}, "optional": {}},
	# Um descanso além dos limites, no máximo um por dia.
	"allow_rest": {"required": {"allow_rest": {"choice": Hero.RESTS}}, "optional": {}},
	# O grupo entrega itens, se os tiver.
	"take_item": {
		"required": {"take_item": Type.ID}, "optional": {"count": [{"int": [1, 999]}, 1]}
	},
	# Só em uma resposta que exija `gold`, para ninguém pagar o que não tem.
	"pay": {"required": {"pay": {"int": [1, 10_000]}}, "optional": {}},
	# Quem responde conjura a magia e gasta o espaço. Só em uma resposta que exija `can_cast`.
	"cast": {"required": {"cast": Type.ID}, "optional": {}},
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
	"overcome": {"required": {"overcome": Type.ID}, "optional": {}},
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
			"check": [Type.ID, ""],
			"effects": [_EFFECTS, []],
			"spells": [{"list_of": _REACTION, "max": 4}, []],
			"aura": [_AURA, null],
		}.merged(optional),
	}
