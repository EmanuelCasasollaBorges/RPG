class_name World
extends Node2D
## Cena da aventura: liga campanha, história, mestre, mapa, grupo, câmera e interface, e leva o
## grupo de um mapa a outro.

## Cena de cada tipo de entidade. Os outros tipos são objetos.
const _ENTITY_SCENES: Dictionary[String, PackedScene] = {
	"npc": preload("res://src/world/entities/npc.tscn"),
	"region": preload("res://src/world/entities/map_region.tscn"),
}
const _OBJECT_SCENE := preload("res://src/world/entities/map_object.tscn")
const _TORCH_SCENE := preload("res://src/world/light/torch.tscn")

## Pasta da campanha que será jogada.
static var campaign_directory := "res://campaigns/missing_villager"

var _map: GameMap
## Por onde o grupo entrou no mapa.
var _place: Dictionary = {}
## Destino pedido pela história, à espera de as janelas fecharem.
var _next_place: Dictionary = {}
## Encontro pedido pela história, à espera de as janelas fecharem.
var _next_encounter := ""
var _is_travelling := false
## Entidades no mapa, pela posição na lista da campanha.
var _entities: Dictionary[int, MapEntity] = {}

@onready var _story: Story = $Story
@onready var _master: GameMaster = $GameMaster
@onready var _npcs: Node2D = $Entities
@onready var _objects: Node2D = $Objects
@onready var _creatures: Node2D = $Creatures
@onready var _party: Party = $Party
@onready var _camera: PartyCamera = $PartyCamera
@onready var _group_exit: GroupExit = $GroupExit
@onready var _encounters: EncounterKeeper = $EncounterKeeper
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
	for slot in PlayerRoster.get_occupied_slots():
		_story.heroes[slot.index] = slot.sheet.create_copy()
	_story.difficulty = DifficultySetting.load_preference()
	_party.max_spread = _camera.get_max_spread()
	_party.spawn(PlayerRoster.get_occupied_slots())
	_group_exit.setup(_party)
	_group_exit.gathered.connect(_travel)
	_group_exit.missing_changed.connect(_ui.show_missing)
	_ui.setup(_story, _party, _list_objects_near)
	_ui.window_opened.connect(_update_freeze)
	_ui.window_closed.connect(_on_window_closed)
	_ui.pause_requested.connect(_pause_menu.open)
	_encounters.setup(_story, _party, _camera, _creatures)
	_encounters.started.connect(_on_battle_started)
	_encounters.finished.connect(_on_battle_finished)
	_encounters.return_requested.connect(_on_return_requested)
	_encounters.get_stage().get_hud().pause_requested.connect(_pause_menu.open)
	_encounters.get_summary().pause_requested.connect(_pause_menu.open)
	_pause_menu.difficulty_changed.connect(_update_difficulty.unbind(1))
	GameEvents.published.connect(_on_event_published)
	_master.setup(MasterDesk.new(_story))
	GameEvents.published.connect(_master.observe)

	_is_travelling = true
	_ui.is_on_hold = true
	_update_freeze()
	_open_map(campaign.start)
	GameEvents.publish(GameEvent.ADVENTURE_STARTED, {"campaign": campaign.id})
	_arrive(campaign.start)


## Troca o mapa com a tela escura. Um pedido feito no meio de uma viagem é ignorado: vale o
## primeiro.
func _travel(place: Dictionary) -> void:
	if _is_travelling:
		return
	_is_travelling = true
	_next_place = {}
	_next_encounter = ""
	_story.cancel_encounter()
	_group_exit.cancel()
	_ui.is_on_hold = true
	_update_freeze()
	await _fade.cover()
	_close_map()
	_open_map(place)
	_arrive(place)


## Revela o mapa aberto e devolve o comando ao grupo.
func _arrive(place: Dictionary) -> void:
	GameEvents.publish(GameEvent.MAP_ENTERED, place)
	await _fade.reveal()
	_is_travelling = false
	_ui.is_on_hold = false
	_update_freeze()
	_refresh_entities()
	_start_next()


func _open_map(place: Dictionary) -> void:
	var definition: Dictionary = _story.campaign.maps[place.map]
	_story.current_map = place.map
	_place = place
	_map = (load(Campaign.get_scene_path(definition.scene)) as PackedScene).instantiate()
	_map.name = "Map"
	add_child(_map)
	for index: int in definition.entities.size():
		if _story.is_met(definition.entities[index]["if"]):
			_add_entity(index)
	_encounters.open(_map)
	_party.place(_map.get_entry_positions(place.entry))
	_update_torches()
	_camera.follow(_party, _map.get_bounds())


## O estado dos objetos continua na história; aqui só saem de cena.
func _close_map() -> void:
	_entities.clear()
	_encounters.close()
	for node: Node in (
		[_map] + _npcs.get_children() + _objects.get_children() + _creatures.get_children()
	):
		node.get_parent().remove_child(node)
		node.queue_free()


func _add_entity(index: int) -> void:
	var definition: Dictionary = _get_entity_definitions()[index]
	var scene: PackedScene = _ENTITY_SCENES.get(definition.kind, _OBJECT_SCENE)
	var entity: MapEntity = scene.instantiate()
	var parent := _npcs if entity is Npc else _objects
	entity.setup(definition, _story)
	entity.position = parent.to_local(_map.get_spot_position(definition.spot))
	parent.add_child(entity)
	_map.light_up(entity)
	_entities[index] = entity


## Objetos que uma magia do jogador alcança, pela distância em pés.
func _list_objects_near(player: int, feet: int) -> Array[Dictionary]:
	var objects: Array[MapObject] = []
	for entity: MapEntity in _entities.values():
		if entity is MapObject:
			objects.append(entity)
	for character in _party.get_characters():
		if character.slot.index == player:
			return SpellReach.list_objects(character, objects, feet)
	return []


func _get_entity_definitions() -> Array:
	return _story.campaign.maps[_story.current_map].entities


## Traz e leva entidades conforme a história mudou. Só com o grupo livre: ninguém some no meio de
## uma conversa.
func _refresh_entities() -> void:
	if _party.is_frozen or _story.current_map.is_empty():
		return
	var definitions := _get_entity_definitions()
	for index in definitions.size():
		var is_wanted := _story.is_met(definitions[index]["if"])
		if is_wanted and not _entities.has(index):
			_add_entity(index)
			_entities[index].appear()
		elif not is_wanted and _entities.has(index):
			_entities[index].leave()
			_entities.erase(index)
	_encounters.refresh()


## Nos lugares escuros, cada personagem carrega uma luz.
func _update_torches() -> void:
	for character in _party.get_characters():
		var torch := character.get_node_or_null("Torch")
		if torch == null and _map.is_dark():
			character.add_child(_TORCH_SCENE.instantiate())
		elif torch != null:
			torch.visible = _map.is_dark()


## Mostra no corpo o que o herói veste nesta partida.
func _dress(player: int) -> void:
	for character in _party.get_characters():
		if character.slot.index == player:
			character.visual.display(_story.heroes[player])


func _update_freeze() -> void:
	_party.is_frozen = _is_travelling or _ui.has_window() or _encounters.is_fighting


func _is_busy() -> bool:
	return _is_travelling or _ui.has_window() or _encounters.is_fighting


func _on_window_closed() -> void:
	_update_freeze()
	_start_next()


## Com o grupo livre, começa o que a história pediu: primeiro a luta, que é deste mapa, e depois a
## viagem.
func _start_next() -> void:
	if _is_busy():
		return
	if not _next_encounter.is_empty():
		var encounter_id := _next_encounter
		_next_encounter = ""
		_encounters.fight(encounter_id)
	elif not _next_place.is_empty():
		_travel(_next_place)
	else:
		_refresh_entities()


func _on_battle_started(npcs: Array[String]) -> void:
	_group_exit.cancel()
	_show_npcs(npcs, false)
	_ui.is_on_hold = true
	_update_freeze()


func _on_battle_finished() -> void:
	_update_difficulty()
	_show_npcs([], true)
	_ui.is_on_hold = false
	_update_freeze()
	for entity: MapEntity in _entities.values():
		if entity is MapRegion:
			entity.announce_late()
	_start_next()


## Esconde os NPCs da lista ou mostra todos.
func _show_npcs(npcs: Array[String], is_visible: bool) -> void:
	for index: int in _entities:
		var npc: String = _get_entity_definitions()[index].get("npc", "")
		if not npc.is_empty() and (is_visible or npc in npcs):
			_entities[index].visible = is_visible


## A derrota devolve o grupo à entrada do mapa, com a história como estava antes da luta.
func _on_return_requested() -> void:
	_update_difficulty()
	_travel(_place)


## A dificuldade escolhida na pausa vale para os próximos encontros. No meio de uma luta, espera o
## fim.
func _update_difficulty() -> void:
	var difficulty := DifficultySetting.load_preference()
	if difficulty != _story.difficulty and not _encounters.is_fighting:
		_story.difficulty = difficulty
		_encounters.rebuild()


func _on_event_published(event: GameEvent) -> void:
	if not event.is_request():
		# Adiado, porque um fato pode chegar no meio de um passo da física.
		_refresh_entities.call_deferred()
	match event.type:
		GameEvent.EQUIPMENT_CHANGED:
			_dress(event.data.player)
		GameEvent.CHECKPOINT_RESTORED:
			for player in _story.heroes:
				_dress(player)
		GameEvent.EXIT_REQUESTED:
			var object := _story.campaign.find_object(event.data.object)
			var position := _map.get_spot_position(object.spot)
			_group_exit.request(object.to, position, event.data.player)
		GameEvent.TRAVEL_REQUESTED:
			if not _is_busy():
				_travel(event.data)
			elif not _is_travelling and _next_place.is_empty():
				_next_place = event.data
		GameEvent.ENCOUNTER_REQUESTED:
			_next_encounter = event.data.encounter
			# Adiado, para o que mais o mesmo acontecimento causar vir antes da luta.
			_start_next.call_deferred()
