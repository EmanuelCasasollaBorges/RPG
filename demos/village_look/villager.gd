extends Sprite2D
## Figurante da demonstração: anda entre os pontos de `route` e descansa em cada um.
## A folha tem uma linha por direção e 11 colunas: parado, 8 de passos e 2 de repouso.

enum Facing { UP, LEFT, DOWN, RIGHT }

const _SPEED := 64.0
const _STEPS_PER_SECOND := 10.0
const _BREATHS_PER_SECOND := 1.6
const _FIRST_STEP := 1
const _STEP_COUNT := 8
const _FIRST_BREATH := 9
const _BREATH_COUNT := 2

## Pontos do percurso na cena. Sem eles, o figurante fica no lugar.
@export var route: PackedVector2Array
@export var facing := Facing.DOWN
@export var rest_seconds := 1.5
## Sombra projetada, que fica em outra camada e acompanha o figurante.
@export var cast_shadow: Sprite2D

var _place := Vector2.ZERO
var _next_point := 0
var _rest_left := 0.0
var _time := 0.0


func _ready() -> void:
	_place = position


func _process(delta: float) -> void:
	_time += delta
	_rest_left -= delta
	if route.is_empty() or _rest_left > 0.0:
		_show_column(_FIRST_BREATH + int(_time * _BREATHS_PER_SECOND) % _BREATH_COUNT)
	else:
		_walk(delta)
	cast_shadow.position = position
	cast_shadow.frame = frame


func _walk(delta: float) -> void:
	var target := route[_next_point]
	var way := target - _place
	if absf(way.x) > absf(way.y):
		facing = Facing.RIGHT if way.x > 0.0 else Facing.LEFT
	elif not way.is_zero_approx():
		facing = Facing.DOWN if way.y > 0.0 else Facing.UP
	_place = _place.move_toward(target, _SPEED * delta)
	position = _place.round()
	if _place == target:
		_next_point = (_next_point + 1) % route.size()
		_rest_left = rest_seconds
	_show_column(_FIRST_STEP + int(_time * _STEPS_PER_SECOND) % _STEP_COUNT)


func _show_column(column: int) -> void:
	frame_coords = Vector2i(column, facing)
