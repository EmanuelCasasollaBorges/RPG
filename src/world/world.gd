class_name World
extends Node2D
## Cena da aventura: liga campanha, história, mapa, grupo, câmera e interface, e leva o grupo
## de um mapa a outro.

const _NPC_SCENE := preload("res://src/world/entities/npc.tscn")
const _OBJECT_SCENE := preload("res://src/world/entities/map_object.tscn")
const _TORCH_SCENE := preload("res://src/world/light/torch.tscn")

## Pasta da campanha que será jogada.
static var campaign_directory := "res://campaigns/missing_villager"

var _map: GameMap
## Destino pedido pela história, à espera de as janelas fecharem.
var _next_place: Dictionary = {}
var _is_travelling := false

@onready var _story: Story = $Story
@onready var _npcs: Node2D = $Entities
@onready var _objects: Node2D = $Objects
@onready var _party: Party = $Party
@onready var _camera: PartyCamera = $PartyCamera
@onready var _group_exit: GroupExit = $GroupExit
@onready var _ui: AdventureUi = $AdventureUi
@onready var _fade: ScreenFade = $ScreenFade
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
	_party.max_spread = _camera.get_max_spread()
	_party.spawn(PlayerRoster.get_occupied_slots())
	_group_exit.setup(_party)
	_group_exit.gathered.connect(_travel)
	_group_exit.missing_changed.connect(_ui.show_missing)
	_ui.setup(_story, _party)
	_ui.window_opened.connect(_update_freeze)
	_ui.window_closed.connect(_on_window_closed)
	_ui.pause_requested.connect(_pause_menu.open)
	GameEvents.published.connect(_on_event_published)

	_open_map(campaign.start)
	GameEvents.publish(GameEvent.ADVENTURE_STARTED, {"campaign": campaign.id})
	GameEvents.publish(GameEvent.MAP_ENTERED, campaign.start)
	_fade.reveal()


## Troca o mapa com a tela escura. Um pedido feito no meio de uma viagem é ignorado: vale o
## primeiro.
func _travel(place: Dictionary) -> void:
	if _is_travelling:
		return
	_is_travelling = true
	_next_place = {}
	_group_exit.cancel()
	_ui.is_on_hold = true
	_update_freeze()
	await _fade.cover()
	_close_map()
	_open_map(place)
	GameEvents.publish(GameEvent.MAP_ENTERED, place)
	await _fade.reveal()
	_is_travelling = false
	_ui.is_on_hold = false
	_update_freeze()


func _open_map(place: Dictionary) -> void:
	var definition: Dictionary = _story.campaign.maps[place.map]
	_map = (load(Campaign.get_scene_path(definition.scene)) as PackedScene).instantiate()
	_map.name = "Map"
	add_child(_map)
	for entity: Dictionary in definition.entities:
		_add_entity(entity)
	_party.place(_map.get_entry_positions(place.entry))
	_update_torches()
	_camera.follow(_party, _map.get_bounds())


## O estado dos objetos continua na história; aqui só saem de cena.
func _close_map() -> void:
	for node: Node in [_map] + _npcs.get_children() + _objects.get_children():
		node.get_parent().remove_child(node)
		node.queue_free()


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


## Nos lugares escuros, cada personagem carrega uma luz.
func _update_torches() -> void:
	for character in _party.get_characters():
		var torch := character.get_node_or_null("Torch")
		if torch == null and _map.is_dark():
			character.add_child(_TORCH_SCENE.instantiate())
		elif torch != null:
			torch.visible = _map.is_dark()


func _update_freeze() -> void:
	_party.is_frozen = _is_travelling or _ui.has_window()


func _on_window_closed() -> void:
	_update_freeze()
	if not _next_place.is_empty():
		_travel(_next_place)


func _on_event_published(event: GameEvent) -> void:
	match event.type:
		GameEvent.EXIT_REQUESTED:
			var object := _story.campaign.find_object(event.data.object)
			var position := _map.get_spot_position(object.spot)
			_group_exit.request(object.to, position, event.data.player)
		GameEvent.TRAVEL_REQUESTED:
			if _ui.has_window() and _next_place.is_empty():
				_next_place = event.data
			elif not _ui.has_window():
				_travel(event.data)
