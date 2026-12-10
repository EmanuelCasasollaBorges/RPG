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

var _map: GameMap
## Por onde o grupo entrou no mapa.
var _place: Dictionary = {}
## Destino pedido pela história, à espera de as janelas fecharem.
var _next_place: Dictionary = {}
## Encontro pedido pela história, à espera de as janelas fecharem.
var _next_encounter := ""
## Acampamento pedido, à espera de as janelas fecharem.
var _next_camp := ""
## Uma viagem, ou a ida ao acampamento e a volta dele.
var _is_travelling := false
## Uma magia está a caminho de um objeto do mapa.
var _is_casting := false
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
@onready var _magic: MapMagic = $MapMagic
@onready var _sounds: WorldSounds = $WorldSounds
@onready var _encounters: EncounterKeeper = $EncounterKeeper
@onready var _camp: CampKeeper = $CampKeeper
@onready var _ui: AdventureUi = $AdventureUi
@onready var _saves: SaveKeeper = $SaveKeeper
@onready var _day: DayKeeper = $DayKeeper
@onready var _fade: ScreenFade = $ScreenFade
@onready var _pause_menu: PauseMenu = $PauseMenu
@onready var _tips: TipBoard = $TipBoard


func _ready() -> void:
	assert(PlayerRoster.is_everyone_ready(), "A aventura exige jogadores com personagem.")

	var saved := NextAdventure.take_saved()
	var loader := CampaignLoader.new()
	var campaign := loader.load_from(NextAdventure.campaign_directory)
	var problems := loader.problems.duplicate()
	if campaign != null and saved != null:
		problems = SaveChecker.find_problems(saved, campaign)
	if not problems.is_empty():
		push_error("Aventura recusada:\n%s" % "\n".join(problems))
		SceneRouter.go_to_main_menu()
		return

	_story.campaign = campaign
	NarrationManager.open(campaign.directory, campaign.language)
	if saved == null:
		for slot in PlayerRoster.get_occupied_slots():
			_story.heroes[slot.index] = slot.sheet.create_copy()
		_story.difficulty = DifficultySetting.load_preference()
	else:
		_story.resume(saved.state.story)
		DifficultySetting.save_preference(_story.difficulty)
	_connect_parts()
	_is_travelling = true
	_ui.is_on_hold = true
	_update_freeze()
	if saved == null:
		_begin()
	else:
		_resume(saved)


## A voz e o que esperava a vez não passam para outra tela nem para outra aventura.
func _exit_tree() -> void:
	NarrationManager.close()


func _connect_parts() -> void:
	_party.max_spread = _camera.get_max_spread()
	_party.spawn(PlayerRoster.get_occupied_slots())
	_group_exit.setup(_party)
	_group_exit.gathered.connect(_travel)
	_group_exit.missing_changed.connect(_ui.show_missing)
	_magic.setup(_story, _party, _get_objects)
	_sounds.setup(_story, _party, _camera, _creatures)
	_camp.setup(_story)
	_ui.setup(
		_story, _party, _list_objects, _cast_on_object, _saves.save,
		func() -> int: return int(_saves.played)
	)
	_ui.window_opened.connect(_on_window_opened)
	_ui.window_closed.connect(_on_window_closed)
	_ui.pause_requested.connect(_pause_menu.open)
	_encounters.setup(_story, _party, _camera, _creatures)
	_encounters.started.connect(_on_battle_started)
	_encounters.finished.connect(_on_battle_finished)
	_encounters.return_requested.connect(_on_return_requested)
	_encounters.get_stage().get_hud().pause_requested.connect(_pause_menu.open)
	_encounters.get_summary().pause_requested.connect(_pause_menu.open)
	_pause_menu.difficulty_changed.connect(_update_difficulty.unbind(1))
	_pause_menu.help_requested.connect(_ui.show_help)
	_pause_menu.recap_requested.connect(_ui.show_recap)
	var marks := GuideMarks.new()
	marks.name = "GuideMarks"
	add_child(marks)
	marks.setup(_story, _party, func() -> Dictionary: return _entities)
	_day.setup(_story, func() -> bool: return not _is_busy())
	_day.darkness_changed.connect(_on_darkness_changed)
	GameEvents.published.connect(_on_event_published)
	_master.setup(MasterDesk.new(_story))
	GameEvents.published.connect(_master.observe)
	_saves.setup(_story, _master, find_save_problem, _describe_party)
	_saves.finished.connect(_ui.show_save_result)
	_pause_menu.setup(_story, _saves.find_problem, _saves.save, _saves.get_minutes_since)
	_tips.setup(_story, func() -> bool:
		return not _is_travelling and _ui.allows_tips() and not _pause_menu.visible
	, func() -> bool: return _encounters.is_fighting)


func _begin() -> void:
	var start: Dictionary = _story.campaign.start
	_open_map(start)
	GameEvents.publish(GameEvent.ADVENTURE_STARTED, {"campaign": _story.campaign.id})
	_arrive(start)


## Continua de onde o grupo estava. Se a campanha mudou depois do salvamento, o chão também pode ter
## mudado, e o grupo volta à entrada por onde chegou.
func _resume(saved: SavedAdventure) -> void:
	var party: Dictionary = saved.state.party
	_saves.resume(saved)
	_open_map({"map": _story.current_map, "entry": party.entry})
	for player in _story.heroes:
		_dress(player)
	if saved.campaign_version == _story.campaign.version:
		_place_party(party.positions)
	for entity: MapEntity in _entities.values():
		if entity is MapRegion:
			entity.is_quiet = true
	_master.load_state(saved.state.master)
	GameEvents.publish(GameEvent.ADVENTURE_RESUMED, {
		"campaign": _story.campaign.id, "map": _story.current_map
	})
	await _fade.reveal()
	for entity: MapEntity in _entities.values():
		if entity is MapRegion:
			entity.is_quiet = false
	_take_control()
	# Na tela, o mestre oferece contar o que já aconteceu. Os testes rodam sem tela.
	if DisplayServer.get_name() != "headless":
		_ui.offer_recap()


## Explica por que não se pode gravar agora, ou retorna vazio. Só em repouso a partida inteira está na
## história.
func find_save_problem() -> String:
	if _encounters.is_fighting or not _story.get_current_encounter().is_empty():
		return "Não dá para salvar durante uma luta."
	if _is_travelling or not _next_place.is_empty():
		return "Não dá para salvar no meio de uma viagem."
	if _is_casting:
		return "Há uma magia em curso."
	return _ui.find_save_problem()


func _describe_party() -> Dictionary:
	var positions := {}
	for character in _party.get_characters():
		var position := character.global_position.round()
		positions[str(character.slot.index)] = {"x": int(position.x), "y": int(position.y)}
	return {"entry": _place.entry, "positions": positions}


func _place_party(saved: Dictionary) -> void:
	var positions := _map.get_entry_positions(_place.entry)
	for player: String in saved:
		var position := Vector2(saved[player].x, saved[player].y)
		if _map.get_bounds().has_point(position):
			positions[int(player)] = position
	_party.place(positions)
	_camera.follow(_party, _map.get_bounds())


## Troca o mapa com a tela escura. Um pedido feito no meio de uma viagem é ignorado: vale o
## primeiro.
func _travel(place: Dictionary) -> void:
	if _is_travelling:
		return
	_next_place = {}
	_next_encounter = ""
	_next_camp = ""
	_story.cancel_encounter()
	_leave_map()
	_sounds.depart()
	await _fade.cover()
	_close_map()
	_open_map(place)
	_sounds.arrive()
	_arrive(place)


## Revela o mapa aberto e devolve o comando ao grupo.
func _arrive(place: Dictionary) -> void:
	GameEvents.publish(GameEvent.MAP_ENTERED, place)
	if _ui.put_cinematic_first():
		# A cena vem antes de o mapa aparecer.
		_ui.is_dark = true
		_take_control()
		_ui.is_dark = false
		_fade.reveal()
		return
	await _fade.reveal()
	_take_control()


func _take_control() -> void:
	_is_travelling = false
	_ui.is_on_hold = false
	_ui.offer_growth()
	_update_freeze()
	_refresh_entities()
	_start_next()


## O grupo se reúne junto ao fogo, no cenário do acampamento. A janela abre com ele à vista.
func _make_camp(camp_id: String) -> void:
	_next_camp = ""
	_leave_map()
	await _fade.cover()
	if _story.resting.enter_camp(camp_id).is_empty():
		_show_map(false)
		var site := _camp.open(camp_id)
		_day.open(site)
		_camera.follow(site, site.get_bounds(), CampWindow.FREE_AREA)
	await _fade.reveal()
	if _camp.is_open():
		_is_travelling = false
		_ui.is_on_hold = false
	else:
		_take_control()


func _break_camp() -> void:
	_leave_map()
	await _fade.cover()
	_camp.close()
	_show_map(true)
	_day.open(_map)
	_on_darkness_changed()
	_camera.follow(_party, _map.get_bounds())
	await _fade.reveal()
	_take_control()


## Ninguém comanda nada até `_take_control`.
func _leave_map() -> void:
	_is_travelling = true
	_group_exit.cancel()
	_ui.is_on_hold = true
	_update_freeze()


func _show_map(is_shown: bool) -> void:
	for node: CanvasItem in [_map, _npcs, _objects, _creatures, _party, _magic]:
		node.visible = is_shown


func _open_map(place: Dictionary) -> void:
	var definition: Dictionary = _story.campaign.maps[place.map]
	_story.current_map = place.map
	_place = place
	_map = MapBuilder.create_map(_story.campaign, place.map)
	_map.name = "Map"
	add_child(_map)
	_day.open(_map)
	_sounds.open(_map)
	for index: int in definition.entities.size():
		if _story.is_met(definition.entities[index]["if"]):
			_add_entity(index)
	_encounters.open(_map)
	_party.place(_map.get_entry_positions(place.entry))
	_magic.refresh(_map.is_dark())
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


func _get_objects() -> Array[MapObject]:
	var objects: Array[MapObject] = []
	for entity: MapEntity in _entities.values():
		if entity is MapObject:
			objects.append(entity)
	return objects


## Objetos ao alcance de uma magia. Do acampamento, não se vê nenhum.
func _list_objects(player: int, feet: int) -> Array[Dictionary]:
	return [] if _camp.is_open() else _magic.list_objects(player, feet)


## O grupo espera a magia chegar ao objeto.
func _cast_on_object(object_id: String, player: int, spell_id: String, slot: int) -> void:
	# Fechar a janela pode ter começado outra coisa, como uma luta.
	if _is_busy():
		return
	_is_casting = true
	_update_freeze()
	await _magic.cast_on_object(object_id, player, spell_id, slot)
	_is_casting = false
	_on_window_closed()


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
	_magic.refresh(_map.is_dark())


## Mostra no corpo o que o herói veste nesta partida.
func _dress(player: int) -> void:
	for character in _party.get_characters():
		if character.slot.index == player:
			character.visual.display(_story.heroes[player])


func _update_freeze() -> void:
	_party.is_frozen = _is_busy()
	_magic.is_on_hold = _ui.has_window()


func _is_busy() -> bool:
	return (
		_is_travelling or _is_casting or _camp.is_open() or _ui.has_window() or _encounters.is_fighting
	)


func _on_window_opened() -> void:
	_update_freeze()
	if _story.resting.is_at_inn():
		_camera.turn_to(_party, CampWindow.FREE_AREA)


func _on_window_closed() -> void:
	if _camp.is_open():
		_break_camp()
		return
	if _camera.free_area.has_area() and not _encounters.is_fighting:
		_camera.turn_to(_party)
	_update_freeze()
	_start_next()


## Com o grupo livre, começa o que a história pediu: primeiro a luta, que é deste mapa, depois a
## viagem e por último o acampamento.
func _start_next() -> void:
	if _is_busy():
		return
	if not _next_encounter.is_empty():
		var encounter_id := _next_encounter
		_next_encounter = ""
		_encounters.fight(encounter_id)
	elif not _next_place.is_empty():
		_travel(_next_place)
	elif not _next_camp.is_empty():
		_make_camp(_next_camp)
	else:
		_refresh_entities()


func _on_darkness_changed() -> void:
	# Na volta do acampamento, o mapa se ajusta à hora.
	if _camp.is_open():
		return
	_magic.refresh(_map.is_dark())
	_encounters.rebuild()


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
			_update_difficulty()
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
		GameEvent.CAMP_REQUESTED:
			_next_camp = event.data.camp
			_start_next.call_deferred()
