class_name SaveFormat
## Traduz uma aventura para o texto do arquivo e de volta, conferindo cada campo.
##
## Um formato antigo passa pelas migrações, uma por versão. Para mudar o formato, aumente `FORMAT` e
## acrescente a `_STEPS` a função que traz o anterior até ele.

const FORMAT := 1
## Migrações: a de posição 0 leva do formato 1 ao 2, e assim por diante. Cada uma recebe o conteúdo e
## retorna o novo.
static var _STEPS: Array[Callable] = []

const _BOOL := SchemaReader.BOOL
const _STRING := SchemaReader.STRING
const _RECORD := SchemaReader.RECORD
const _COUNT := {"int": [0, 1_000_000_000]}
## Vaga de um jogador, ou -1 para ninguém.
const _PLAYER := {"int": [-1, 3]}
const _NAMES := {"list_of": _STRING}
const _MARKS := {"map_of": _BOOL}
const _LEVEL := {"int": [0, 20]}

const _STACK := {
	"required": {"item": _STRING, "count": {"int": [1, 1_000_000]}, "charges": {"int": [-1, 1000]}},
	"optional": {},
}
const _PACK := {"required": {}, "optional": {"stacks": [{"list_of": _STACK}, []]}}

const _VITALITY := {
	"required": {
		"hit_points": {"int": [0, 10_000]},
		"temporary": {"int": [0, 10_000]},
		"exhaustion": {"int": [0, Conditions.EXHAUSTED_DEATH]},
		"conditions": {"map_of": _NAMES, "keys": Conditions.ALL},
		"is_dead": _BOOL,
		"boons": {"map_of": {
			"required": {"title": _STRING, "fields": _RECORD, "origin": _RECORD}, "optional": {},
		}},
	},
	"optional": {"wards": [_NAMES, []]},
}

const _GROWTH := {
	"required": {
		"style": _STRING, "increases": {"map_of": {"int": [0, 20]}, "keys": Attributes.ALL},
	},
	"optional": {
		"talents": [_NAMES, []], "armor_proficiencies": [_NAMES, []], "expertise": [_NAMES, []],
	},
}

const _MAGIC := {
	"required": {
		"race_cantrip": _STRING,
		"can_change": _BOOL,
		"concentration": {"maybe": {
			"required": {"spell": _STRING, "level": _LEVEL}, "optional": {},
		}},
	},
	"optional": {
		"cantrips": [_NAMES, []], "book": [_NAMES, []], "prepared": [_NAMES, []],
		"spent": [{"list_of": {"int": [0, 20]}, "max": 9}, []],
	},
}

const _HERO := {
	"required": {
		"sheet": _RECORD,
		"vitality": _VITALITY,
		"spent_hit_dice": _LEVEL,
		"equipment": {"map_of": _STACK, "keys": Equipment.SLOTS},
		"pack": _PACK,
		"level": {"int": [1, Progression.MAX_LEVEL]},
		"experience": _COUNT,
		"grown_level": _LEVEL,
		"growth": _GROWTH,
		"magic": _MAGIC,
		"talent_uses": {"map_of": _COUNT},
		"light": {"maybe": {
			"required": {
				"source": _STRING, "radius": _COUNT, "duration": {"choice": SpellSchema.DURATIONS},
			},
			"optional": {},
		}},
	},
	"optional": {},
}

const _REASON := {"required": {"reason": _STRING, "value": {"int": [-100, 100]}}, "optional": {}}
const _D20 := {
	"required": {
		"id": _STRING, "character": _STRING, "player": _PLAYER, "title": _STRING,
		"stance": {"int": [0, 2]}, "dice": {"list_of": {"int": [1, 100]}}, "kept": {"int": [0, 100]},
		"rerolled": {"int": [-1, 100]}, "total": {"int": [-1000, 1000]},
		"difficulty": {"int": [-1, 100]}, "is_success": _BOOL,
	},
	"optional": {
		"modifiers": [{"list_of": _REASON}, []], "advantages": [_NAMES, []],
		"disadvantages": [_NAMES, []],
	},
}
const _ROLL := {
	"required": {
		"request": _STRING, "character": _STRING, "player": _PLAYER, "purpose": _STRING,
		"expression": _STRING, "dice": {"list_of": {"int": [1, 1000]}},
		"kept": {"list_of": {"int": [0, 100]}}, "rerolled": {"int": [-1, 100]},
		"modifier": {"int": [-1000, 1000]}, "total": {"int": [-100_000, 100_000]},
	},
	"optional": {},
}

const _CHECKS := {
	"required": {
		"states": {"map_of": {"choice": CampaignSchema.CHECK_STATES}},
		"attempts": {"map_of": {"list_of": _PLAYER}},
	},
	"optional": {"history": [{"list_of": {
		"required": {"check": _STRING, "passed": _BOOL, "player": _PLAYER},
		"optional": {"results": [{"list_of": _D20}, []]},
	}}, []]},
}

const _REWARD := {
	"required": {"source": _STRING, "text": _STRING, "gold": _COUNT, "experience": _COUNT},
	"optional": {"items": [{"list_of": {
		"required": {"id": _STRING, "count": _COUNT}, "optional": {},
	}}, []]},
}

const _STORY := {
	"required": {
		"campaign": _STRING,
		"map": _STRING,
		"mood": {"choice": CampaignSchema.MOODS},
		"difficulty": {"choice": Difficulty.ALL},
		"clock": {"required": {"now": _COUNT}, "optional": {}},
		"flags": _MARKS,
		"decisions": {"map_of": _STRING},
		"quests": {
			"required": {
				"states": {"map_of": {"choice": ["active", "completed", "failed"]}},
				"done": _MARKS, "revealed": _MARKS,
			},
			"optional": {},
		},
		"announced_quests": _MARKS,
		"objects": {
			"required": {
				"states": {"map_of": _STRING}, "used": _MARKS, "unlocked": _MARKS, "enchanted": _MARKS,
			},
			"optional": {},
		},
		"told": _MARKS,
		"regions": _MARKS,
		"encounters": {"map_of": {"choice": CampaignSchema.ENCOUNTER_OUTCOMES}},
		"rests": _MARKS,
		"resting": {
			"required": {
				"last_long": {"int": [-1, 1_000_000_000]}, "short_count": _COUNT, "allowance": _STRING,
				"allowance_day": _COUNT, "nights": _MARKS, "talks": _MARKS,
			},
			"optional": {},
		},
		"checks": _CHECKS,
		"goods": {
			"required": {
				"purse": {"required": {"copper": _COUNT}, "optional": {}}, "stash": _PACK,
				"use_count": _COUNT,
			},
			"optional": {},
		},
		"magic": {"required": {"cast_count": _COUNT}, "optional": {}},
		"market": {"map_of": {
			"required": {"counts": {"map_of": {"int": [-1, 1_000_000]}}}, "optional": {},
		}},
		"heroes": {"map_of": _HERO, "keys": ["0", "1", "2", "3"]},
	},
	"optional": {
		"rewards": [{"list_of": _REWARD}, []],
		"journal": [_NAMES, []],
		# NPCs com quem o grupo conversou e a missão acompanhada. Vieram depois do formato 1.
		"met": [_MARKS, {}],
		"tracked": [_STRING, ""],
		"rolls": [{"list_of": _ROLL}, []],
		"soundscape": [{"map_of": _STRING, "keys": CampaignSchema.SOUND_KINDS}, {}],
		"ending": [_STRING, ""],
		"surrendered": [_MARKS, {}],
		"hazards": [_MARKS, {}],
		"atlas": [{
			"required": {"visited": _MARKS, "happened": _MARKS, "trips": {"map_of": _COUNT}},
			"optional": {},
		}, {"visited": {}, "happened": {}, "trips": {}}],
		# Por vaga, como texto: o nível de ajuda e as dicas vistas.
		"tutorial": [{
			"required": {},
			"optional": {
				"levels": [{"map_of": {"choice": Tutorial.LEVELS}}, {}],
				"seen": [{"map_of": _MARKS}, {}],
			},
		}, {"levels": {}, "seen": {}}],
	},
}

const _POINT := {
	"required": {"x": {"int": [-1_000_000, 1_000_000]}, "y": {"int": [-1_000_000, 1_000_000]}},
	"optional": {},
}

const _SAVE := {
	"required": {
		"format": {"int": [1, 1000]},
		"id": _STRING,
		"saved_at": {"int": [0, 100_000_000_000]},
		"played": _COUNT,
		"campaign": {
			"required": {"id": _STRING, "version": _STRING, "name": _STRING}, "optional": {},
		},
		"summary": {"required": {"place": _STRING, "chapter": _STRING}, "optional": {}},
		"state": {
			"required": {
				"story": _STORY,
				"party": {
					"required": {
						"entry": _STRING, "positions": {"map_of": _POINT, "keys": ["0", "1", "2", "3"]},
					},
					"optional": {},
				},
				"master": _RECORD,
			},
			"optional": {},
		},
	},
	"optional": {},
}


static func encode(adventure: SavedAdventure) -> String:
	# As chaves mantêm a ordem: o diário mostra as missões como elas começaram.
	return JSON.stringify({
		"format": FORMAT,
		"id": adventure.id,
		"saved_at": adventure.saved_at,
		"played": adventure.played,
		"campaign": {
			"id": adventure.campaign_id, "version": adventure.campaign_version,
			"name": adventure.campaign_name,
		},
		"summary": {"place": adventure.place, "chapter": adventure.chapter},
		"state": adventure.state,
	}, "", false)


## Aventura do texto. O estado dela diz se pôde ser lida, e os motivos entram em `problems`.
static func decode(text: String, problems: Array[String] = []) -> SavedAdventure:
	var adventure := SavedAdventure.new()
	adventure.status = SavedAdventure.Status.DAMAGED
	var json := JSON.new()
	if json.parse(text) != OK or json.data is not Dictionary:
		problems.append("o conteúdo não é um JSON válido.")
		return adventure
	var format: Variant = json.data.get("format")
	if format is not float or format < 1:
		problems.append("falta a versão do formato.")
		return adventure
	if format > FORMAT:
		adventure.status = SavedAdventure.Status.NEWER
		problems.append("o formato %d é mais novo que o deste jogo." % format)
		return adventure
	var reader := SchemaReader.new()
	var data: Variant = reader.read(migrate(json.data, FORMAT, _STEPS), _SAVE, "salvamento")
	if reader.problems.is_empty():
		_check_heroes(data.state, reader)
	if not reader.problems.is_empty():
		problems.append_array(reader.problems)
		return adventure
	adventure.status = SavedAdventure.Status.READY
	adventure.id = data.id
	adventure.saved_at = data.saved_at
	adventure.played = data.played
	adventure.campaign_id = data.campaign.id
	adventure.campaign_version = data.campaign.version
	adventure.campaign_name = data.campaign.name
	adventure.place = data.summary.place
	adventure.chapter = data.summary.chapter
	adventure.state = data.state
	return adventure


## Leva o conteúdo até o formato `target`, um passo de cada vez. Não muda o original.
static func migrate(data: Dictionary, target: int, steps: Array[Callable]) -> Dictionary:
	var migrated := data.duplicate(true)
	for format in range(int(data.format), target):
		migrated = steps[format - 1].call(migrated)
		migrated.format = format + 1
	return migrated


## A ficha e os bônus têm as próprias regras, que o leitor não conhece.
static func _check_heroes(state: Dictionary, reader: SchemaReader) -> void:
	var heroes: Dictionary = state.story.heroes
	if heroes.is_empty():
		reader.problems.append("salvamento: não há nenhum herói.")
	for player: String in heroes:
		var hero: Dictionary = heroes[player]
		if CharacterSheet.from_dict(hero.sheet) == null:
			reader.problems.append("salvamento: a ficha do herói %s não é válida." % player)
		if not state.party.positions.has(player):
			reader.problems.append("salvamento: falta a posição do herói %s." % player)
		for key: String in hero.vitality.boons:
			var boon: Dictionary = hero.vitality.boons[key]
			_check_boon(boon, reader, "herói %s > %s" % [player, key])


## Um campo vazio é o valor padrão, que o leitor não aceita onde espera dados.
static func _check_boon(boon: Dictionary, reader: SchemaReader, path: String) -> void:
	var fields := {}
	for field: String in boon.fields:
		if not Boons.FIELDS.optional.has(field) or boon.fields[field] != Boons.FIELDS.optional[field][1]:
			fields[field] = boon.fields[field]
	boon.fields = reader.read(fields, Boons.FIELDS, path)
