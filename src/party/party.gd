class_name Party
extends Node2D
## Grupo de personagens em jogo.
##
## Mantém todos próximos o bastante para caberem na câmera compartilhada.

const CHARACTER_SCENE := preload("res://src/characters/player_character.tscn")

## Maior distância, em cada eixo, entre os personagens mais afastados.
var max_spread := Vector2.INF

## Para o grupo inteiro, como durante uma conversa.
var is_frozen := false:
	set(value):
		is_frozen = value
		for character in _characters:
			character.is_frozen = value

var _characters: Array[PlayerCharacter] = []


## Cria um personagem por vaga.
func spawn(slots: Array[PlayerSlot]) -> void:
	for slot in slots:
		var character: PlayerCharacter = CHARACTER_SCENE.instantiate()
		character.slot = slot
		character.motion_limiter = limit_motion
		_characters.append(character)
		add_child(character)


## Leva cada personagem ao ponto do índice da sua vaga, em coordenadas globais.
func place(positions: Array[Vector2]) -> void:
	for character in _characters:
		character.global_position = positions[character.slot.index]
		character.reset_physics_interpolation()


func get_characters() -> Array[PlayerCharacter]:
	return _characters


## Menor retângulo, em coordenadas globais, que contém todos os personagens.
func get_area() -> Rect2:
	return _area_of(_characters)


## Reduz o deslocamento que afastaria `character` do grupo além de `max_spread`.
## Aproximar-se é sempre permitido, e os demais personagens nunca são movidos.
func limit_motion(character: PlayerCharacter, motion: Vector2) -> Vector2:
	var others := _characters.filter(
		func(other: PlayerCharacter) -> bool: return other != character
	)
	if others.is_empty():
		return motion

	var area := _area_of(others)
	var lowest := area.end - max_spread
	var highest := area.position + max_spread
	var origin := character.global_position
	return Vector2(
		_limit_axis(origin.x, motion.x, lowest.x, highest.x),
		_limit_axis(origin.y, motion.y, lowest.y, highest.y)
	)


## Limita um eixo sem inverter o movimento de quem já estiver fora do intervalo.
func _limit_axis(origin: float, motion: float, lowest: float, highest: float) -> float:
	if motion < 0.0:
		return clampf(lowest - origin, motion, 0.0)
	return clampf(highest - origin, 0.0, motion)


func _area_of(characters: Array[PlayerCharacter]) -> Rect2:
	var area := Rect2(characters[0].global_position, Vector2.ZERO)
	for character in characters:
		area = area.expand(character.global_position)
	return area
