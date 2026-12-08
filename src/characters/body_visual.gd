class_name BodyVisual
extends Node2D
## Desenho animado de alguém: anda, respira, ataca, cai e se levanta.
##
## A origem fica entre os pés. Cada tipo de corpo diz em que quadros ficam os seus movimentos.

## Um pé tocou o chão.
signal stepped

## Linhas das folhas, na ordem em que aparecem nelas.
enum Facing { UP, LEFT, DOWN, RIGHT }

const _STEPS_PER_SECOND := 14.0
const _BREATHS_PER_SECOND := 1.6
const _ACTION_FRAMES_PER_SECOND := 13.0
const _FALL_FRAMES_PER_SECOND := 9.0

## Ritmo da caminhada, de 0, parado, a 1, na velocidade máxima.
var pace := 0.0:
	set(value):
		if (pace == 0.0) != (value == 0.0):
			_time = 0.0
		pace = value

var _facing := Facing.DOWN
var _time := 0.0
## Movimento em curso: nome e quantidade de quadros. Vazio, se não houver.
var _action := ""
var _action_count := 0
var _action_time := 0.0
var _is_down := false


func _process(delta: float) -> void:
	if _is_down:
		_action_time += delta * _FALL_FRAMES_PER_SECOND
	elif not _action.is_empty():
		_action_time += delta * _ACTION_FRAMES_PER_SECOND
		if _action_time >= _action_count:
			_action = ""
			_time = 0.0
	elif pace > 0.0:
		var steps := floorf(_time / _get_stride())
		_time += delta * _STEPS_PER_SECOND * pace
		if floorf(_time / _get_stride()) != steps:
			stepped.emit()
	else:
		_time += delta * _BREATHS_PER_SECOND
	_show_frame()


## Vira para a direção mais próxima. Sem direção, mantém a atual.
func face_toward(direction: Vector2) -> void:
	if direction == Vector2.ZERO:
		return
	if absf(direction.x) > absf(direction.y):
		_facing = Facing.RIGHT if direction.x > 0.0 else Facing.LEFT
	else:
		_facing = Facing.DOWN if direction.y > 0.0 else Facing.UP
	_show_frame()


## Prepara o que só é usado em uma luta.
func prepare_for_battle() -> void:
	pass


## Altura do desenho acima da origem, em pixels do mapa.
func get_height() -> float:
	return 52.0


## Golpeia ou atira. `weapon` só importa a quem segura uma. Retorna os segundos até o golpe.
func strike(_weapon: String, _is_ranged := false) -> float:
	return 0.0


## Conjura uma magia. Retorna os segundos até ela sair.
func cast() -> float:
	return strike("")


func is_down() -> bool:
	return _is_down


## Cai e fica no chão. Com `is_instant`, já aparece caído.
func fall(is_instant := false) -> void:
	if not _is_down:
		_is_down = true
		_action = ""
		_action_time = 100.0 if is_instant else 0.0
		_show_frame()


func get_up() -> void:
	_is_down = false
	_action = ""
	_show_frame()


## Quadros da caminhada entre um pé tocar o chão e o outro.
func _get_stride() -> int:
	return 4


## Começa um movimento. Retorna em quantos segundos ele chega ao quadro `hit`, o do golpe.
func _start_action(action: String, count: int, hit: int) -> float:
	_is_down = false
	_action = action
	_action_count = count
	_action_time = 0.0
	_show_frame()
	return hit / _ACTION_FRAMES_PER_SECOND


## Quadro atual do movimento, a partir de 0, sem passar do último dos `count`.
func _get_action_frame(count: int) -> int:
	return mini(int(_action_time), count - 1)


func _show_frame() -> void:
	pass
