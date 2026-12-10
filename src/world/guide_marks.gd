class_name GuideMarks
extends Node2D
## Marcas da missão acompanhada no mapa: um sinal sobre quem o grupo procura, um brilho discreto no
## objeto do objetivo quando alguém chega perto e uma seta na saída que leva ao objetivo de outro
## mapa. Só marca o que a missão já diz; nada escondido aparece.

## Objetivos da missão acompanhada que ganham marcas.
const _MAX_OBJECTIVES := 2
## A que distância de um herói o objeto passa a brilhar, em pixels.
const _NEAR := 190.0
const _REFRESH_TIME := 0.5
const _GOLD := Color(1.0, 0.84, 0.3)
const _NPC_HEIGHT := 96.0
const _DOOR_HEIGHT := 44.0

var _story: Story
var _party: Party
## Retorna as entidades do mapa, pela posição na lista da campanha.
var _get_entities: Callable
## Entidades marcadas, cada uma com o tipo da marca.
var _marks: Array[Dictionary] = []
var _time := 0.0
var _wait := 0.0


func setup(story: Story, party: Party, get_entities: Callable) -> void:
	_story = story
	_party = party
	_get_entities = get_entities
	z_index = 100
	GameEvents.published.connect(func(_event: GameEvent) -> void: _wait = 0.0)


func _process(delta: float) -> void:
	if _story == null or _story.current_map.is_empty():
		return
	_time += delta
	_wait -= delta
	if _wait <= 0.0:
		_wait = _REFRESH_TIME
		_find_marks()
	queue_redraw()


func _find_marks() -> void:
	_marks.clear()
	var definitions: Array = _story.campaign.maps[_story.current_map].entities
	var entities: Dictionary = _get_entities.call()
	for objective in _story.guide.list_objectives().slice(0, _MAX_OBJECTIVES):
		var target := _story.guide.find_mark(objective)
		var kind := "npc" if target.get("kind", "") == "npc" else "object"
		if target.is_empty():
			var door := _story.guide.find_exit(_story.guide.find_map(objective))
			if door.is_empty():
				continue
			target = _find_definition(definitions, door)
			kind = "door"
		var index := definitions.find(target)
		if index >= 0 and entities.has(index) and is_instance_valid(entities[index]):
			_marks.append({"node": entities[index], "kind": kind})


func _find_definition(definitions: Array, entity_id: String) -> Dictionary:
	for definition: Dictionary in definitions:
		if definition.get("id", "") == entity_id:
			return definition
	return {}


func _draw() -> void:
	var bob := sin(_time * 3.0) * 4.0
	for mark in _marks:
		var node: Node2D = mark.node
		if not is_instance_valid(node) or node.is_leaving:
			continue
		var at := to_local(node.global_position)
		match mark.kind:
			"npc":
				_draw_sign(at + Vector2(0.0, -_NPC_HEIGHT + bob))
			"door":
				_draw_arrow(at + Vector2(0.0, -_DOOR_HEIGHT + bob))
			"object":
				if _is_near(node.global_position):
					var glow := 0.35 + 0.25 * sin(_time * 4.0)
					draw_arc(at, 26.0, 0.0, TAU, 32, Color(_GOLD, glow), 3.0, true)


func _is_near(point: Vector2) -> bool:
	for character in _party.get_characters():
		if character.global_position.distance_to(point) <= _NEAR:
			return true
	return false


## Um losango dourado com um ponto de exclamação.
func _draw_sign(at: Vector2) -> void:
	var points := PackedVector2Array([
		at + Vector2(0, -13), at + Vector2(11, 0), at + Vector2(0, 13), at + Vector2(-11, 0)
	])
	draw_colored_polygon(points, _GOLD)
	draw_polyline(points + PackedVector2Array([points[0]]), Color(0.3, 0.2, 0.05), 2.0, true)
	draw_rect(Rect2(at + Vector2(-1.5, -8), Vector2(3, 10)), Color(0.3, 0.2, 0.05))
	draw_rect(Rect2(at + Vector2(-1.5, 4), Vector2(3, 3)), Color(0.3, 0.2, 0.05))


## Uma seta para baixo, sobre a saída.
func _draw_arrow(at: Vector2) -> void:
	var points := PackedVector2Array([
		at + Vector2(-12, -10), at + Vector2(12, -10), at + Vector2(0, 8)
	])
	draw_colored_polygon(points, Color(_GOLD, 0.9))
	draw_polyline(points + PackedVector2Array([points[0]]), Color(0.3, 0.2, 0.05), 2.0, true)
