class_name EncounterBodies
extends Node2D
## Inimigos de um encontro no mapa, já nas casas em que a luta começa.

## Como os que partem do mesmo ponto se espalham, em casas.
const _FORMATION: Array[Vector2i] = [
	Vector2i.ZERO, Vector2i(2, 0), Vector2i(-2, 0), Vector2i(0, -2), Vector2i(0, 2), Vector2i(2, -2),
	Vector2i(-2, -2), Vector2i(2, 2),
]
const _WATCH_DISTANCE := 360.0
const _WATCH_INTERVAL := 0.4

## Descrição de cada um, como em `EncounterPlan.list_enemies`, e o corpo na mesma posição.
var enemies: Array[Dictionary] = []
var bodies: Array[CreatureBody] = []

var _party: Party
var _watch_time := 0.0


func setup(encounter: Dictionary, story: Story, map: GameMap, party: Party) -> void:
	_party = party
	for enemy in EncounterPlan.list_enemies(encounter, story.heroes.size(), story.difficulty):
		if enemy.round == 1:
			enemies.append(enemy)
	var points: Array[Vector2] = []
	for enemy in enemies:
		points.append(map.get_spot_position(enemy.spot))
	var grid := BattleGround.create(map, points)
	var counts: Dictionary[String, int] = {}
	for enemy in enemies:
		var number: int = counts.get(enemy.spot, 0)
		counts[enemy.spot] = number + 1
		var creature := CreatureCatalog.find(enemy.creature)
		var size := BodySize.get_cells(creature.size)
		var spot := BattleGround.to_cell(map.get_spot_position(enemy.spot))
		var cell := BattleGround.find_place(grid, spot + _FORMATION[number], size)
		var body := CreatureBody.new(creature)
		body.position = BattleGround.to_position(cell, size)
		bodies.append(body)
		add_child(body)
	y_sort_enabled = true


## Antes da luta, acompanham com os olhos quem se aproxima.
func _process(delta: float) -> void:
	_watch_time -= delta
	if _watch_time > 0.0:
		return
	_watch_time = _WATCH_INTERVAL
	for body in bodies:
		var nearest := Vector2.INF
		for character in _party.get_characters():
			var offset := character.global_position - body.global_position
			if offset.length() < nearest.length():
				nearest = offset
		if nearest.length() < _WATCH_DISTANCE:
			body.visual.face_toward(nearest)


func appear() -> void:
	for body in bodies:
		body.appear()


## Alguém que chegou no meio da luta.
func add_late(creature: Creature, point: Vector2) -> CreatureBody:
	var body := CreatureBody.new(creature)
	bodies.append(body)
	add_child(body)
	body.global_position = point
	body.appear()
	return body


func leave() -> void:
	set_process(false)
	for body in bodies:
		if is_instance_valid(body):
			body.leave()
	get_tree().create_timer(1.0).timeout.connect(queue_free)
