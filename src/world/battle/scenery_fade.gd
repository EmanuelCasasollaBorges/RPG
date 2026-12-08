class_name SceneryFade
extends Node
## Durante uma luta, deixa transparente o que está na frente de alguém, como a copa de uma árvore.

const _FADED := 0.35
const _SPEED := 5.0
## Objetos mais baixos do que isto não escondem ninguém.
const _MIN_HEIGHT := 48.0
## Parte da largura do desenho que tapa de verdade: as folhas não chegam aos cantos.
const _WIDTH := 0.7
## Altura do peito, a parte do corpo que precisa aparecer.
const _CHEST := Vector2(0, -16)

## Área que cada objeto alto tapa, em coordenadas globais.
var _areas: Dictionary[Node2D, Rect2] = {}


func _ready() -> void:
	set_process(false)


## Procura no mapa o que pode esconder alguém.
func open(map: GameMap) -> void:
	_areas.clear()
	set_process(false)
	for layer: String in ["Props", "Plants"]:
		# Uma caverna ou uma casa pode não ter plantas.
		if not map.has_node(layer):
			continue
		for item: Node2D in map.get_node(layer).get_children():
			var area := _get_area(item)
			if area.size.y >= _MIN_HEIGHT:
				_areas[item] = area


## Tudo volta ao normal, aos poucos.
func close() -> void:
	set_process(true)


## Mostra o que houver atrás dos objetos nestes pontos do chão.
func reveal(points: Array[Vector2], delta: float) -> void:
	for item in _areas:
		_fade(item, _FADED if _is_hiding(item, points) else 1.0, delta)


func _process(delta: float) -> void:
	var is_done := true
	# O mapa pode fechar antes do fim, e os objetos dele somem junto.
	for item: Variant in _areas:
		if is_instance_valid(item):
			_fade(item, 1.0, delta)
			is_done = is_done and is_equal_approx(item.modulate.a, 1.0)
	if is_done:
		_areas.clear()
		set_process(false)


func _fade(item: Node2D, alpha: float, delta: float) -> void:
	item.modulate.a = move_toward(item.modulate.a, alpha, delta * _SPEED)


func _is_hiding(item: Node2D, points: Array[Vector2]) -> bool:
	for point in points:
		if point.y < item.global_position.y and _areas[item].has_point(point + _CHEST):
			return true
	return false


func _get_area(item: Node2D) -> Rect2:
	var texture: Texture2D
	if item is AnimatedSprite2D:
		texture = item.sprite_frames.get_frame_texture(item.animation, 0)
	elif item is Sprite2D:
		texture = item.texture
	if texture == null:
		return Rect2()
	var size := texture.get_size()
	if item is Sprite2D:
		size /= Vector2(item.hframes, item.vframes)
	var start: Vector2 = item.offset - (size / 2.0 if item.centered else Vector2.ZERO)
	var area := Rect2(start, size).grow_side(SIDE_LEFT, size.x * (_WIDTH - 1.0) / 2.0)
	return item.global_transform * area.grow_side(SIDE_RIGHT, size.x * (_WIDTH - 1.0) / 2.0)
