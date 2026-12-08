class_name AudioSchema
## Forma dos arquivos de `data/audio`. Ver `docs/AUDIO_DESIGN.md`.
##
## Volumes estão em decibéis, e tempos, em milissegundos, menos os de `pause` e `every`, em segundos.

## Canal do Godot de cada canal do jogo, como em `default_bus_layout.tres`.
const BUSES: Dictionary[String, StringName] = {
	AudioSettings.MASTER: &"Master",
	AudioSettings.MUSIC: &"Music",
	AudioSettings.EFFECTS: &"Effects",
	AudioSettings.AMBIENCE: &"Ambience",
	AudioSettings.INTERFACE: &"Interface",
	AudioSettings.VOICE: &"Voice",
}
## Duração em segundos das passagens que uma campanha pode pedir. Menor que zero, vale a de cada
## música ou ambiente.
const TRANSITIONS: Dictionary[String, float] = {"smooth": -1.0, "slow": 7.0, "cut": 0.1}
## No lugar de uma música ou de um ambiente, pede que nada toque.
const SILENCE := "silence"
## Da menor para a maior.
const PRIORITIES: Array[String] = ["low", "normal", "high", "top"]
## Lugares que não são de uma campanha: as telas antes da aventura.
const SCREENS: Array[String] = ["menu", "creation"]

const _ID := SchemaReader.ID
const _FILE := {"line": 80}
const _VOLUME := {"int": [-40, 12]}
const _FADE := {"int": [0, 20_000]}
const _RANGE := {"list_of": {"int": [0, 600]}, "min": 2, "max": 2}

const SOUND := {
	"required": {"id": _ID, "file": _FILE},
	"optional": {
		"count": [{"int": [1, 20]}, 1],
		"channel": [{"choice": ["effects", "interface", "ambience"]}, "effects"],
		"volume": [_VOLUME, 0],
		"pitch": [{"int": [0, 30]}, 0],
		"voices": [{"int": [1, 8]}, 2],
		"gap": [{"int": [0, 60_000]}, 0],
		"priority": [{"choice": PRIORITIES}, "normal"],
		"group": [_ID, ""],
		"ducks": [SchemaReader.BOOL, false],
		"loop": [SchemaReader.BOOL, false],
	},
}

const SET := {"required": {"id": _ID, "sounds": {"map_of": _ID}}, "optional": {}}

const TRACK := {
	"required": {"id": _ID, "file": _FILE, "title": {"line": 60}, "author": {"line": 40}},
	"optional": {"volume": [_VOLUME, 0]},
}

const PLAYLIST := {
	"required": {"id": _ID, "tracks": {"list_of": _ID}},
	"optional": {
		# Silêncio entre as faixas.
		"pause": [_RANGE, [0, 0]],
		"fade": [_FADE, 2500],
		# Toca uma faixa e para.
		"once": [SchemaReader.BOOL, false],
		# Na volta, continua a faixa de onde parou.
		"resume": [SchemaReader.BOOL, true],
	},
}

const AMBIENCE := {
	"required": {"id": _ID},
	"optional": {
		# Sons contínuos.
		"beds": [{"list_of": {
			"required": {"sound": _ID}, "optional": {"volume": [_VOLUME, 0]},
		}}, []],
		# Sons soltos, a cada tantos segundos.
		"calls": [{"list_of": {
			"required": {"sound": _ID, "every": _RANGE}, "optional": {"volume": [_VOLUME, 0]},
		}}, []],
		# Quanto os efeitos ecoam, em porcentagem.
		"echo": [{"int": [0, 60]}, 0],
		"fade": [_FADE, 2500],
	},
}

const SCENE := {
	"required": {"id": _ID},
	"optional": {
		"when": [{
			"required": {},
			"optional": {
				"setting": [{"list_of": _ID}, []],
				"mood": [{"list_of": _ID}, []],
				"period": [{"list_of": _ID}, []],
			},
		}, {"setting": [], "mood": [], "period": []}],
		"music": [_ID, ""],
		"ambience": [_ID, ""],
	},
}

const CUE := {
	"required": {"id": _ID, "on": SchemaReader.RECORD},
	"optional": {
		"sound": [_ID, ""],
		# Música que fica no lugar da trilha até um dos eventos de `until`.
		"music": [_ID, ""],
		"until": [{"list_of": SchemaReader.RECORD}, []],
	},
}
