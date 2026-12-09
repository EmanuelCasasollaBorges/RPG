class_name EncounterKeeper
extends Node
## Encontros do mapa aberto: mostra quem espera o grupo, conduz a luta e devolve o grupo à história.
##
## Antes de cada luta guarda um retrato da história, na memória. É para ele que se volta em uma
## derrota, até existir o salvamento da campanha.

## A luta tomou a tela. O mundo deve parar o resto e esconder os NPCs que entraram nela.
signal started(npcs: Array[String])
## O grupo volta a andar pelo mapa.
signal finished
## A história voltou para antes da luta, e o grupo, para a entrada do mapa.
signal return_requested

## Resultado de uma luta na história.
const _OUTCOMES: Dictionary[String, String] = {Battle.VICTORY: "won", Battle.RETREAT: "fled"}
const _AFTER_TIME := 0.8
## Afastamento máximo da câmera na luta, para heróis e inimigos caberem na tela da TV.
const _FARTHEST_ZOOM := 0.7

var is_fighting: bool:
	get:
		return _is_fighting

var _story: Story
var _party: Party
var _camera: PartyCamera
## Onde ficam os corpos, ordenados com as outras entidades.
var _parent: Node2D
var _map: GameMap
var _groups: Dictionary[String, EncounterBodies] = {}
var _is_fighting := false
## Lutas desde o começo da partida. Uma nova tentativa usa dados novos.
var _attempts := 0

@onready var _stage: BattleStage = $BattleStage
@onready var _summary: BattleSummary = $Windows/BattleSummary


func setup(story: Story, party: Party, camera: PartyCamera, parent: Node2D) -> void:
	_story = story
	_party = party
	_camera = camera
	_parent = parent


func get_stage() -> BattleStage:
	return _stage


func get_summary() -> BattleSummary:
	return _summary


## Mostra os encontros visíveis de um mapa que acabou de abrir.
func open(map: GameMap) -> void:
	_map = map
	_groups.clear()
	for encounter_id in _list_visible():
		_add_group(encounter_id)


## O mapa vai fechar, e os corpos saem com as outras entidades.
func close() -> void:
	_map = null
	_groups.clear()


## Traz e leva inimigos conforme a história mudou.
func refresh() -> void:
	if _map == null or _is_fighting:
		return
	var wanted := _list_visible()
	for encounter_id: String in _groups.keys():
		if encounter_id not in wanted:
			_groups[encounter_id].leave()
			_groups.erase(encounter_id)
	for encounter_id in wanted:
		if not _groups.has(encounter_id):
			_add_group(encounter_id).appear()


## Refaz os inimigos à vista, como depois de mudar a dificuldade.
func rebuild() -> void:
	if _map == null or _is_fighting:
		return
	for group: EncounterBodies in _groups.values():
		group.queue_free()
	_groups.clear()
	open(_map)


## Luta contra os inimigos do encontro já pedido à história.
func fight(encounter_id: String) -> void:
	_is_fighting = true
	_attempts += 1
	if not _groups.has(encounter_id):
		_add_group(encounter_id).appear()
	_groups[encounter_id].begin()
	started.emit(_groups[encounter_id].list_npcs())
	var encounter: Dictionary = _story.campaign.encounters[encounter_id]
	var saved := _story.save()
	var positions: Dictionary[int, Vector2] = {}
	var characters: Dictionary[int, PlayerCharacter] = {}
	for character in _party.get_characters():
		positions[character.slot.index] = character.global_position
		characters[character.slot.index] = character
		character.is_in_battle = true
	var battle := BattleSetup.create(
		encounter, _story, _map, positions, _groups[encounter_id], _attempts
	)
	_camera.turn_to(_stage, BattleHud.FREE_AREA, _FARTHEST_ZOOM)
	var outcome := await _stage.play(
		battle, encounter, _story.difficulty, _map, characters, _groups[encounter_id]
	)
	if not BattleStage.is_instant:
		await get_tree().create_timer(_AFTER_TIME, false).timeout
	_summary.open(battle, encounter, _describe_reward(encounter_id, outcome))
	var choice: String = await _summary.chosen

	_stage.close()
	_camera.turn_to(_party)
	_remove_group(encounter_id, choice)
	for character in _party.get_characters():
		_release(character)
	match choice:
		BattleSummary.CONTINUE:
			Arsenal.leave(battle)
			for player in positions:
				_story.get_hero(player).leave_battle()
				characters[player].visual.display(_story.heroes[player])
			_story.magic.settle()
			_is_fighting = false
			_story.close_encounter(_OUTCOMES[outcome], battle.count_surrendered() > 0)
			finished.emit()
		BattleSummary.RETRY:
			_restore(encounter_id, saved)
			for player in positions:
				characters[player].global_position = positions[player]
				characters[player].visual.display(_story.heroes[player])
				characters[player].reset_physics_interpolation()
			if not _story.request_encounter(encounter_id):
				finished.emit()
		BattleSummary.RETURN:
			_restore(encounter_id, saved)
			return_requested.emit()


func _restore(encounter_id: String, saved: Dictionary) -> void:
	_is_fighting = false
	_story.restore(saved)
	GameEvents.publish(GameEvent.CHECKPOINT_RESTORED, {"encounter": encounter_id})


## Os inimigos de uma luta encerrada somem. Se ela recomeçar, voltam inteiros e nos seus lugares.
func _remove_group(encounter_id: String, choice: String) -> void:
	if choice == BattleSummary.CONTINUE:
		_groups[encounter_id].leave()
	else:
		_groups[encounter_id].queue_free()
	_groups.erase(encounter_id)


## Devolve o personagem à exploração, de pé, onde a luta o deixou.
func _release(character: PlayerCharacter) -> void:
	character.visual.get_up()
	character.visual.position = Vector2.ZERO
	character.visual.modulate = Color.WHITE
	character.modulate.a = 1.0
	character.show()
	character.is_in_battle = false


func _describe_reward(encounter_id: String, outcome: String) -> String:
	if outcome != Battle.VICTORY:
		return ""
	return QuestTexts.get_reward(_story.get_encounter_reward(encounter_id))


func _add_group(encounter_id: String) -> EncounterBodies:
	var group := EncounterBodies.new()
	group.name = "Encounter_%s" % encounter_id
	_groups[encounter_id] = group
	_parent.add_child(group)
	group.setup(_story.campaign.encounters[encounter_id], _story, _map, _party)
	for body in group.bodies:
		_map.light_up(body)
	return group


func _list_visible() -> Array[String]:
	var visible: Array[String] = []
	for encounter_id: String in _story.campaign.encounters:
		var encounter: Dictionary = _story.campaign.encounters[encounter_id]
		if (
			encounter.visible and encounter.map == _story.current_map
			and not _story.is_encounter(encounter_id, "over") and _story.is_met(encounter["if"])
		):
			visible.append(encounter_id)
	return visible
