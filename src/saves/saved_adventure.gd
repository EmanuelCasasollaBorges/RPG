class_name SavedAdventure
extends RefCounted
## Uma aventura gravada: o que a lista mostra e o estado para continuar dela.

enum Status {
	READY,
	## O arquivo se perdeu, e valeu a cópia de segurança.
	RECOVERED,
	## Nenhuma cópia pôde ser lida.
	DAMAGED,
	## Feita por uma versão mais nova do jogo.
	NEWER,
}

## Nome do arquivo, sem a extensão.
var id := ""
var status := Status.READY
## Segundos desde 1970, e segundos de jogo.
var saved_at := 0
var played := 0
var campaign_id := ""
var campaign_version := ""
var campaign_name := ""
## Nomes do mapa e do capítulo, como estavam na campanha.
var place := ""
var chapter := ""
## `story`, `party` e `master`, como descrito em `docs/SAVE_DESIGN.md`.
var state: Dictionary = {}

var difficulty: String:
	get:
		return state.story.difficulty


func is_usable() -> bool:
	return status in [Status.READY, Status.RECOVERED]


## Explica o que há de errado com o arquivo, ou retorna vazio.
func get_problem() -> String:
	match status:
		Status.RECOVERED:
			return "O arquivo se perdeu. Vale a cópia anterior."
		Status.DAMAGED:
			return "Os arquivos desta aventura estão danificados."
		Status.NEWER:
			return "Feita por uma versão mais nova do jogo."
	return ""


## Fichas dos heróis, pela vaga, com o nível e o equipamento desta aventura. São cópias, para
## mostrar: sem a campanha aberta, os itens próprios dela ficam de fora.
func create_sheets() -> Dictionary[int, CharacterSheet]:
	var sheets: Dictionary[int, CharacterSheet] = {}
	for player: String in state.story.heroes:
		var saved: Dictionary = state.story.heroes[player]
		var sheet := CharacterSheet.from_dict(saved.sheet)
		var known := {}
		for slot: String in saved.equipment:
			if ItemCatalog.find(saved.equipment[slot].item) != null:
				known[slot] = saved.equipment[slot]
		sheet.equipment.load_dict(known)
		sheets[int(player)] = sheet
	return sheets
