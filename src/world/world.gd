class_name World
extends Node2D
## Cena da aventura: liga campanha, história, mapa, grupo, câmera e interface.

const _NPC_SCENE := preload("res://src/world/entities/npc.tscn")
const _OBJECT_SCENE := preload("res://src/world/entities/map_object.tscn")

## Pasta da campanha que será jogada.
static var campaign_directory := "res://campaigns/missing_villager"

var _map: GameMap

@onready var _story: Story = $Story
@onready var _npcs: Node2D = $Entities
@onready var _objects: Node2D = $Objects
@onready var _party: Party = $Party
@onready var _camera: PartyCamera = $PartyCamera
@onready var _ui: AdventureUi = $AdventureUi
@onready var _pause_menu: PauseMenu = $PauseMenu


func _ready() -> void:
	assert(PlayerRoster.is_everyone_ready(), "A aventura exige jogadores com personagem.")

	var loader := CampaignLoader.new()
	var campaign := loader.load_from(campaign_directory)
	if campaign == null:
		push_error("Campanha recusada:\n%s" % "\n".join(loader.problems))
		SceneRouter.go_to_main_menu()
		return

	_story.campaign = campaign
	_open_map(campaign.start.map, campaign.start.entry)
	_ui.setup(_story, _party)
	_ui.window_opened.connect(_party.set.bind("is_frozen", true))
	_ui.window_closed.connect(_party.set.bind("is_frozen", false))
	_ui.pause_requested.connect(_pause_menu.open)
	GameEvents.publish(GameEvent.ADVENTURE_STARTED, {"campaign": campaign.id})
	GameEvents.publish(GameEvent.MAP_ENTERED, campaign.start)


func _open_map(map_id: String, entry: String) -> void:
	var definition: Dictionary = _story.campaign.maps[map_id]
	_map = (load(Campaign.get_scene_path(definition.scene)) as PackedScene).instantiate()
	_map.name = "Map"
	add_child(_map)
	for entity: Dictionary in definition.entities:
		_add_entity(entity)

	_party.max_spread = _camera.get_max_spread()
	_party.spawn(PlayerRoster.get_occupied_slots(), _map.get_entry_positions(entry))
	_camera.follow(_party, _map.get_bounds())


func _add_entity(definition: Dictionary) -> void:
	if not _story.is_met(definition["if"]):
		return
	var is_npc: bool = definition.kind == "npc"
	var entity: MapEntity = (_NPC_SCENE if is_npc else _OBJECT_SCENE).instantiate()
	var parent := _npcs if is_npc else _objects
	entity.setup(definition, _story)
	entity.position = parent.to_local(_map.get_spot_position(definition.spot))
	parent.add_child(entity)
	_map.light_up(entity)
