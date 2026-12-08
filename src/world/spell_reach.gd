class_name SpellReach
## Objetos do mapa que uma magia alcança: perto o bastante e sem uma parede ou uma porta no caminho.
##
## Móveis, árvores e pessoas não atrapalham. Sem esta regra, uma magia de longe agiria em uma sala
## que o grupo ainda não abriu.

const _PIXELS_PER_FOOT := 32.0 / 5.0
## Até para tocar, quem conjura está a esta distância, como quem usa o objeto.
const _MIN_REACH := 72.0
## Uma alavanca na parede ou uma porta ficam dentro do que bloquearia a vista.
const _CLOSE_ENOUGH := 40.0
const _WALL_LAYER := 1
const _MAX_PROPS := 12


## Os mais próximos primeiro, com `id` e `name`.
static func list_objects(
	caster: Node2D, objects: Array[MapObject], feet: int
) -> Array[Dictionary]:
	var reach := maxf(feet * _PIXELS_PER_FOOT, _MIN_REACH)
	var found: Array[Dictionary] = []
	for object in objects:
		var target := object.get_reach_point()
		var distance := caster.global_position.distance_to(target)
		if distance <= reach and not object.is_leaving and _is_clear(caster, object, target):
			found.append({
				"id": object.get_id(), "name": object.get_title(), "distance": distance
			})
	found.sort_custom(
		func(a: Dictionary, b: Dictionary) -> bool: return a.distance < b.distance
	)
	return found


static func _is_clear(caster: Node2D, object: MapObject, target: Vector2) -> bool:
	var space := caster.get_world_2d().direct_space_state
	var query := PhysicsRayQueryParameters2D.create(caster.global_position, target, _WALL_LAYER)
	var ignored: Array[RID] = []
	for _try in _MAX_PROPS:
		query.exclude = ignored
		var hit := space.intersect_ray(query)
		if hit.is_empty() or target.distance_to(hit.position) <= _CLOSE_ENOUGH:
			return true
		if _blocks(hit.collider, object):
			return false
		ignored.append(hit.rid)
	return false


## Só as paredes do mapa e os objetos da campanha, como uma grade fechada.
static func _blocks(collider: Node, object: MapObject) -> bool:
	if collider is TileMapLayer:
		return true
	var node := collider
	while node != null and node is not MapObject:
		node = node.get_parent()
	return node != null and node != object
