class_name Campaign
extends RefCounted
## Definição de uma campanha: o livro da aventura, igual para todas as partidas.
##
## É somente leitura. O que muda enquanto se joga, como missões em andamento, pertence ao
## estado da partida e nunca é guardado aqui. Criada pelo `CampaignLoader`, já conferida.

const _SCENES_DIRECTORY := "res://src/world/maps"
const _CAMPS_DIRECTORY := "res://src/world/camps"
const _LOOKS_DIRECTORY := "res://src/world/entities/looks"
const _PROPS_DIRECTORY := "res://src/world/props"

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
## Frases da recapitulação do mestre: `decisions` e `texts`.
var recaps: Dictionary:
	get:
		return _definition.recaps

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
var checks: Dictionary:
	get:
		return _definition.checks
var items: Dictionary:
	get:
		return _definition.items
var shops: Dictionary:
	get:
		return _definition.shops
var camps: Dictionary:
	get:
		return _definition.camps
var inns: Dictionary:
	get:
		return _definition.inns
## Lugares e estradas do mapa da região, como no `CampaignSchema`.
var places: Dictionary:
	get:
		return _definition.places
var roads: Dictionary:
	get:
		return _definition.roads
## Nome e desenhos do mapa da região, ou `null` se a campanha não tiver um.
var region: Variant:
	get:
		return _definition.region
## Descansos curtos entre dois longos.
var short_rests: int:
	get:
		return _definition.short_rests
## Com `start`, a hora do começo, e `pace`, ou `null` se a campanha não conta o tempo.
var clock: Variant:
	get:
		return _definition.clock
## Peças de ouro que cada personagem traz.
var gold: int:
	get:
		return _definition.gold
## Idioma dos textos, como `pt_BR`.
var language: String:
	get:
		return _definition.language
## Conta o peso do que cada um carrega.
var has_carry_limit: bool:
	get:
		return _definition.carry_limit

## Pasta da campanha, de onde vêm as imagens e as vozes.
var directory: String

var _definition: Dictionary
var _dialogues: Dictionary[String, Dialogue] = {}
var _quests: Dictionary[String, Quest] = {}
var _objects: Dictionary[String, Dictionary] = {}
## Mapa de cada objeto e de cada região.
var _object_maps: Dictionary[String, String] = {}


func _init(definition: Dictionary, source_directory := "") -> void:
	directory = source_directory
	_definition = PlainData.copy_read_only(definition)
	for dialogue_id: String in _definition.dialogues:
		_dialogues[dialogue_id] = Dialogue.new(_definition.dialogues[dialogue_id])
	for quest_id: String in _definition.quests:
		_quests[quest_id] = Quest.new(_definition.quests[quest_id])
	for map_id: String in _definition.maps:
		for entity: Dictionary in _definition.maps[map_id].entities:
			if CampaignSchema.OBJECT_STATES.has(entity.kind):
				_objects[entity.id] = entity
			if entity.has("id"):
				_object_maps[entity.id] = map_id


## Caminho do cenário com o nome, que pode não existir.
static func get_scene_path(scene_name: String) -> String:
	return _SCENES_DIRECTORY.path_join(scene_name + ".tscn")


static func get_camp_scene_path(scene_name: String) -> String:
	return _CAMPS_DIRECTORY.path_join(scene_name + ".tscn")


## Caminhos dos nós de um cenário, como `./Entries/start`, sem precisar abri-lo. Vazio se ele não
## existir.
static func list_scene_nodes(scene_name: String) -> Dictionary[String, bool]:
	var nodes: Dictionary[String, bool] = {}
	var scene_path := get_scene_path(scene_name)
	if ResourceLoader.exists(scene_path):
		var state := (load(scene_path) as PackedScene).get_state()
		for index in state.get_node_count():
			nodes[String(state.get_node_path(index))] = true
	return nodes


## Caminho da cena de um objeto de cenário, como `tree` ou `barrel`, ou vazio se ela não existir. Os
## de fora vêm antes dos de dentro de casa.
static func get_prop_path(prop: String) -> String:
	for folder: String in [_PROPS_DIRECTORY, _PROPS_DIRECTORY.path_join("interior")]:
		var path := folder.path_join(prop + ".tscn")
		if ResourceLoader.exists(path):
			return path
	return ""


## Mapa da pasta da campanha que o mapa usa, ou `null` se ele usa um cenário do jogo.
func get_layout(map_id: String) -> Variant:
	var path: String = maps[map_id].layout
	return null if path.is_empty() else _definition.layouts[path]


## Caminhos das entradas e dos pontos do mapa, como `./Entries/start`, venha ele de um cenário do
## jogo ou da pasta da campanha.
func list_map_nodes(map_id: String) -> Dictionary[String, bool]:
	var layout: Variant = get_layout(map_id)
	if layout != null:
		return MapLayouts.list_nodes(layout)
	return list_scene_nodes(maps[map_id].scene)


## Caminho da aparência de um objeto, que pode não existir. Sem `look`, vale a do seu tipo.
static func get_look_path(object: Dictionary) -> String:
	var look: String = object.kind if object.look.is_empty() else object.look
	if look != object.kind:
		look = "%s_%s" % [object.kind, look]
	return _LOOKS_DIRECTORY.path_join(look + ".tscn")


## Ficha nova com o nome e a aparência do NPC.
func create_npc_sheet(npc_id: String) -> CharacterSheet:
	var npc: Dictionary = npcs[npc_id]
	var sheet := CharacterSheet.new()
	sheet.character_name = npc.name
	sheet.race = CharacterCatalog.find_race(npc.race)
	sheet.character_class = CharacterCatalog.find_class(npc["class"])
	if not npc.equipment.is_empty():
		sheet.equipment = Equipment.create(npc.equipment)
	for option: String in npc.appearance:
		sheet.appearance.set_choice(option, npc.appearance[option])
	return sheet


## Verdadeiro se o jogador pode ver a dificuldade do teste.
func shows_difficulty(check_id: String) -> bool:
	var choice: Variant = checks[check_id].show_difficulty
	return _definition.show_difficulty if choice == null else choice


## Diálogo com o identificador, ou `null` se não existir.
func find_dialogue(dialogue_id: String) -> Dialogue:
	return _dialogues.get(dialogue_id)


## Missão com o identificador, ou `null` se não existir.
func find_quest(quest_id: String) -> Quest:
	return _quests.get(quest_id)


## Problemas dos efeitos, já lidos pelo `CampaignReader`, como se fizessem parte da campanha. Serve
## para conferir o que não veio dela.
func find_effect_problems(effects: Array) -> Array[String]:
	return CampaignValidator.new().find_effect_problems(_definition, effects)


## Identificadores de todas as missões, na ordem dos capítulos.
func get_quest_ids() -> Array[String]:
	var ids: Array[String] = []
	for chapter: Dictionary in chapters:
		ids.append_array(chapter.quests)
	return ids


## Objeto de mapa com o identificador, ou um dicionário vazio se não existir.
func find_object(object_id: String) -> Dictionary:
	return _objects.get(object_id, {})


func get_object_ids() -> Array[String]:
	return _objects.keys()


## Verdadeiro se há um objeto, uma porta ou uma região com o identificador em algum mapa.
func has_entity(entity_id: String) -> bool:
	return _object_maps.has(entity_id)


## Mapa em que o objeto ou a região está.
func get_object_map(object_id: String) -> String:
	return _object_maps[object_id]
