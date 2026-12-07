class_name Campaign
extends RefCounted
## Definição de uma campanha: o livro da aventura, igual para todas as partidas.
##
## É somente leitura. O que muda enquanto se joga, como missões em andamento, pertence ao
## estado da partida e nunca é guardado aqui. Criada pelo `CampaignLoader`, já conferida.

const _SCENES_DIRECTORY := "res://src/world/maps"

var id: String:
	get:
		return _definition.id
var name: String:
	get:
		return _definition.name
var description: String:
	get:
		return _definition.description
## Versão do conteúdo, escolhida pelo autor, como "1.0.0".
var version: String:
	get:
		return _definition.version
## Onde a aventura começa: `map` e `entry`.
var start: Dictionary:
	get:
		return _definition.start
## Capítulos, na ordem da história.
var chapters: Array:
	get:
		return _definition.chapters

# Elementos por identificador. Os campos de cada um estão no `CampaignSchema`.
var maps: Dictionary:
	get:
		return _definition.maps
var npcs: Dictionary:
	get:
		return _definition.npcs
var encounters: Dictionary:
	get:
		return _definition.encounters
var narrations: Dictionary:
	get:
		return _definition.narrations

var _definition: Dictionary
var _dialogues: Dictionary[String, Dialogue] = {}
var _quests: Dictionary[String, Quest] = {}


func _init(definition: Dictionary) -> void:
	_definition = PlainData.copy_read_only(definition)
	for dialogue_id: String in _definition.dialogues:
		_dialogues[dialogue_id] = Dialogue.new(_definition.dialogues[dialogue_id])
	for quest_id: String in _definition.quests:
		_quests[quest_id] = Quest.new(_definition.quests[quest_id])


## Caminho do cenário com o nome, que pode não existir.
static func get_scene_path(scene_name: String) -> String:
	return _SCENES_DIRECTORY.path_join(scene_name + ".tscn")


## Ficha nova com o nome e a aparência do NPC.
func create_npc_sheet(npc_id: String) -> CharacterSheet:
	var npc: Dictionary = npcs[npc_id]
	var sheet := CharacterSheet.new()
	sheet.character_name = npc.name
	sheet.race = CharacterCatalog.find_race(npc.race)
	sheet.character_class = CharacterCatalog.find_class(npc["class"])
	for option: String in npc.appearance:
		sheet.appearance.set_choice(option, npc.appearance[option])
	return sheet


## Diálogo com o identificador, ou `null` se não existir.
func find_dialogue(dialogue_id: String) -> Dialogue:
	return _dialogues.get(dialogue_id)


## Missão com o identificador, ou `null` se não existir.
func find_quest(quest_id: String) -> Quest:
	return _quests.get(quest_id)
