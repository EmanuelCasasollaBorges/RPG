class_name NarrationSchema
## O que uma campanha pode dizer sobre a voz de um texto, e o que cada escolha vale.

const DEFAULT_LANGUAGE := "pt_BR"

## Jeitos de falar. Quem gera a voz os traduz: ver `tools/voice/narrator.json`.
const STYLES: Array[String] = [
	"calm", "mystery", "suspense", "danger", "discovery", "victory", "tragedy", "ending",
]
## Da menor para a maior.
const PRIORITIES: Array[String] = ["low", "normal", "high"]
## Quanto a música e o ambiente abaixam durante a voz, em decibéis.
const DUCKS: Dictionary[String, Dictionary] = {
	"none": {},
	"soft": {AudioSettings.MUSIC: -6.0, AudioSettings.AMBIENCE: -3.0},
	"normal": {AudioSettings.MUSIC: -12.0, AudioSettings.AMBIENCE: -6.0},
	"deep": {AudioSettings.MUSIC: -20.0, AudioSettings.AMBIENCE: -12.0},
	"silence": {AudioSettings.MUSIC: -60.0, AudioSettings.AMBIENCE: -24.0},
}

const MAX_SUBTITLES := 60
## Maior duração aceita de uma fala, em milissegundos.
const MAX_TIME := 600_000

static var VOICE := {
	"required": {},
	"optional": {
		# Nunca é falado.
		"off": [SchemaReader.BOOL, false],
		# Gravação própria. Sem ela, vale a do índice, feita pelo gerador.
		"file": [{"file": ContentFiles.SOUNDS}, ""],
		# Quando começa cada frase da gravação própria, em milissegundos. Sem isso, é estimado.
		"subtitles": [{"list_of": {
			"required": {"at": {"int": [0, MAX_TIME]}, "text": {"line": 300}}, "optional": {},
		}, "max": MAX_SUBTITLES}, []],
		# Idioma da voz, como `pt_BR`. Sem ele, o da campanha.
		"language": [SchemaReader.LANGUAGE, ""],
		"style": [{"choice": STYLES}, "calm"],
		"priority": [{"choice": PRIORITIES}, "normal"],
		"duck": [{"choice": DUCKS.keys()}, "normal"],
	},
}

## O que vale para um texto sem nada escrito.
const DEFAULT_VOICE := {
	"off": false, "file": "", "subtitles": [], "language": "", "style": "calm",
	"priority": "normal", "duck": "normal",
}
