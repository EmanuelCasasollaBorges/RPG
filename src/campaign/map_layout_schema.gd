class_name MapLayoutSchema
## Contrato dos mapas que vêm na pasta da campanha, como texto, no lugar de um cenário do jogo.
##
## O chão é uma grade de letras, uma por casa. Cada letra é um terreno, pela legenda padrão do
## estilo ou pela do próprio mapa. Objetos do cenário, entradas, pontos e sons ficam em casas da
## grade, contadas a partir de 0, da esquerda para a direita e de cima para baixo. O formato está em
## `docs/CAMPAIGN_ARCHITECTURE.md`.

## Estilos: ao ar livre, com hora e clima; caverna, com paredes de pedra; e interior, com paredes de
## casa e casas de 32 pixels.
const STYLES: Array[String] = ["outdoor", "cave", "interior"]
const TILE_SIZES: Dictionary[String, int] = {"outdoor": 64, "cave": 64, "interior": 32}
const MAX_WIDTH := 96
const MAX_HEIGHT := 72
const MIN_SIZE := 4
const MAX_PROPS := 800
const MAX_SOUNDS := 32
const MAX_ENTRIES := 12
const MAX_SPOTS := 80

## Terrenos de cada estilo. Os que impedem a passagem estão em `BLOCKING`.
const TERRAINS: Dictionary[String, Array] = {
	"outdoor": [
		"grass", "path", "sand", "water", "bridge", "cliff", "rock", "void", "tree", "stone", "fence",
		"dead_tree",
	],
	"cave": ["floor", "rubble", "wall", "water", "void", "rock", "mushrooms", "bridge"],
	"interior": ["wood", "stone", "dirt", "wall", "void"],
}
const BLOCKING: Array[String] = [
	"water", "cliff", "rock", "void", "wall", "tree", "stone", "fence", "dead_tree"
]
## Legenda de cada estilo. A do mapa acrescenta letras ou muda o que uma letra quer dizer.
const LEGENDS: Dictionary[String, Dictionary] = {
	"outdoor": {
		".": "grass", ",": "path", ":": "sand", "~": "water", "=": "bridge", "^": "cliff",
		"#": "rock", " ": "void", "T": "tree", "o": "stone", "|": "fence", "x": "dead_tree",
	},
	"cave": {
		".": "floor", ",": "rubble", "#": "wall", "~": "water", " ": "void", "o": "rock",
		"m": "mushrooms", "=": "bridge",
	},
	"interior": {".": "wood", ":": "stone", "_": "dirt", "#": "wall", " ": "void"},
}
## Paredes dos interiores: reboco claro de casa ou pedra.
const WALLS: Array[String] = ["plaster", "stone"]
## Cores do lugar, aplicadas ao chão e às plantas.
const TINTS: Array[String] = ["none", "autumn", "moor", "ash", "dusk", "crypt", "frost"]
## Plantas espalhadas sozinhas sobre a grama, sem corpo.
const PLANTS: Array[String] = [
	"grass_small", "grass_large", "bush_small", "bush", "mushroom_small", "mushroom", "stone_small",
	"pumpkin_small",
]
## Como os quatro jogadores se arrumam em uma entrada.
const SPREADS: Array[String] = ["square", "row", "column"]

const _CELL := {"list_of": {"int": [0, MAX_WIDTH - 1]}, "min": 2, "max": 2}
const _OFFSET := {"list_of": {"int": [-64, 64]}, "min": 2, "max": 2}

const _PROP := {
	"required": {"prop": SchemaReader.ID, "at": _CELL},
	"optional": {
		# Pixels a partir do meio da casa, para ajustes finos.
		"offset": [_OFFSET, [0, 0]],
		"flip": [SchemaReader.BOOL, false],
	},
}

const _ENTRY := {
	"required": {"at": _CELL},
	"optional": {"spread": [{"choice": SPREADS}, "square"]},
}

const _SOUND := {
	"required": {"sound": SchemaReader.ID, "at": _CELL},
	"optional": {"reach": [{"int": [64, 3000]}, 500]},
}

const _SCATTER := {
	"required": {"density": {"int": [1, 60]}},
	"optional": {
		"seed": [{"int": [0, 999_999]}, 1],
		"plants": [{"list_of": {"choice": PLANTS}, "max": 9}, []],
	},
}

static var LAYOUT := {
	"required": {
		"style": {"choice": STYLES},
		"rows": {"list_of": {"line": MAX_WIDTH}, "min": MIN_SIZE, "max": MAX_HEIGHT},
		"entries": {"map_of": _ENTRY},
	},
	"optional": {
		"legend": [{"map_of": {"choice": _all_terrains()}}, {}],
		"walls": [{"choice": WALLS}, "plaster"],
		"tint": [{"choice": TINTS}, "none"],
		# Um interior escuro, como uma cripta, pede luz como uma caverna.
		"dark": [SchemaReader.BOOL, false],
		# Névoa baixa, que corre sobre o mapa ao ar livre.
		"mist": [SchemaReader.BOOL, false],
		"props": [{"list_of": _PROP, "max": MAX_PROPS}, []],
		"scatter": [_SCATTER, null],
		"spots": [{"map_of": _CELL}, {}],
		"sounds": [{"list_of": _SOUND, "max": MAX_SOUNDS}, []],
	},
}


static func _all_terrains() -> Array[String]:
	var all: Array[String] = []
	for style: String in TERRAINS:
		for terrain: String in TERRAINS[style]:
			if terrain not in all:
				all.append(terrain)
	return all


## Terreno de cada letra para o estilo e a legenda do mapa.
static func get_legend(layout: Dictionary) -> Dictionary:
	var legend: Dictionary = LEGENDS[layout.style].duplicate()
	legend.merge(layout.legend, true)
	return legend


## Terreno de uma casa, ou `void` fora da grade.
static func get_terrain(layout: Dictionary, legend: Dictionary, cell: Vector2i) -> String:
	if cell.y < 0 or cell.y >= layout.rows.size():
		return "void"
	var row: String = layout.rows[cell.y]
	if cell.x < 0 or cell.x >= row.length():
		return "void"
	return legend.get(row[cell.x], "void")


static func get_size(layout: Dictionary) -> Vector2i:
	return Vector2i(String(layout.rows[0]).length(), layout.rows.size())


## Onde cada um dos quatro jogadores surge, a partir do meio da casa da entrada, em pixels. Nos
## interiores, de casas menores, ficam mais juntos.
static func get_entry_offsets(style: String, spread: String) -> Array[Vector2]:
	var step := 20.0 if style == "interior" else 44.0
	var offsets: Array[Vector2] = []
	for index in 4:
		match spread:
			"row":
				offsets.append(Vector2((index - 1.5) * step, 0))
			"column":
				offsets.append(Vector2(0, (index - 1.5) * step))
			_:
				offsets.append(Vector2((index % 2 - 0.5) * step, (floori(index / 2.0) - 0.5) * step))
	return offsets


## Em interiores, "stone" é piso de pedra; só ao ar livre ele é uma pedra no caminho.
static func is_blocking(terrain: String, style := "") -> bool:
	if style == "interior" and terrain == "stone":
		return false
	return terrain in BLOCKING
