class_name Follower
extends RefCounted
## Conduz o personagem de quem não veio jogar: segue o companheiro mais próximo pelo mesmo caminho que
## ele fez, então contorna o que ele contornou.

## Distância do companheiro, pelo caminho. Cada seguidor a mais fica esse tanto mais atrás.
const _GAP := 46.0
## Distância entre os pontos guardados do caminho e a que conta como chegar a um deles.
const _STEP := 12.0
const _ARRIVAL := 5.0
## Perto do lugar certo, anda mais devagar, para não ir e parar.
const _BRAKING := 50.0
const _MIN_PACE := 0.35
## Quem ficou para trás corre um pouco mais do que os outros.
const _MAX_PACE := 1.25
## Longe assim, ou parado por esse tempo sem conseguir andar, reaparece junto do companheiro.
const _LOST := 460.0
const _STUCK_TIME := 1.2
const _STUCK_SPEED := 12.0

var _character: PlayerCharacter
var _gap: float
var _leader: PlayerCharacter
var _trail: Array[Vector2] = []
var _stuck := 0.0


## `order` é a posição na fila de quem segue, a partir de 0.
func _init(character: PlayerCharacter, order: int) -> void:
	_character = character
	_gap = _GAP * (order + 1)


## Direção para andar agora, com comprimento de 0 a `_MAX_PACE`. `companions` são os que têm jogador.
func guide(companions: Array[PlayerCharacter], delta: float) -> Vector2:
	if _leader == null or _leader not in companions:
		_choose_leader(companions)
	if _trail.is_empty() or _trail[-1].distance_to(_leader.global_position) >= _STEP:
		_trail.append(_leader.global_position)
	var position := _character.global_position
	if position.distance_to(_trail[0]) > _GAP * 2.0:
		# Uma luta ou uma viagem tirou um dos dois do caminho.
		_trail = [_leader.global_position]
	while _trail.size() > 1 and position.distance_to(_trail[0]) <= _ARRIVAL:
		_trail.pop_front()
	var excess := _measure(position) - _gap
	if excess <= 0.0:
		_stuck = 0.0
		_choose_leader(companions)
		return Vector2.ZERO
	_stuck = _stuck + delta if _character.velocity.length() < _STUCK_SPEED else 0.0
	if _stuck > _STUCK_TIME or position.distance_to(_leader.global_position) > _LOST:
		_rejoin()
		return Vector2.ZERO
	var pace := clampf(excess / _BRAKING, _MIN_PACE, _MAX_PACE)
	return position.direction_to(_trail[0]) * pace


## Só troca de companheiro quem já chegou: no meio do caminho, iria e voltaria.
func _choose_leader(companions: Array[PlayerCharacter]) -> void:
	var position := _character.global_position
	var nearest := companions[0]
	for companion in companions:
		if (
			position.distance_squared_to(companion.global_position)
			< position.distance_squared_to(nearest.global_position)
		):
			nearest = companion
	if nearest != _leader:
		_leader = nearest
		_trail = [_leader.global_position]


func _measure(from: Vector2) -> float:
	var length := 0.0
	for point in _trail:
		length += from.distance_to(point)
		from = point
	return length + from.distance_to(_leader.global_position)


func _rejoin() -> void:
	_stuck = 0.0
	_trail = [_leader.global_position]
	_character.global_position = _leader.global_position
	_character.velocity = Vector2.ZERO
	_character.reset_physics_interpolation()
	_character.modulate.a = 0.0
	_character.create_tween().tween_property(_character, "modulate:a", 1.0, 0.4)
