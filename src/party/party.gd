class_name Party
extends Node2D
## Grupo de personagens em jogo.
##
## Mantém todos próximos o bastante para caberem na câmera compartilhada. Quem não tem jogador segue os
## outros e não prende ninguém.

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
var _followers: Dictionary[PlayerCharacter, Follower] = {}


func _ready() -> void:
	PlayerRoster.slots_changed.connect(_update_followers)


## Cria um personagem por vaga.
func spawn(slots: Array[PlayerSlot]) -> void:
	for slot in slots:
		var character: PlayerCharacter = CHARACTER_SCENE.instantiate()
		character.slot = slot
		character.motion_limiter = limit_motion
		character.guide = _guide
		_characters.append(character)
		add_child(character)
	_update_followers()


## Leva cada personagem ao ponto do índice da sua vaga, em coordenadas globais.
func place(positions: Array[Vector2]) -> void:
	for character in _characters:
		character.global_position = positions[character.slot.index]
		character.reset_physics_interpolation()


func get_characters() -> Array[PlayerCharacter]:
	return _characters


## Personagens de quem veio jogar.
func get_led_characters() -> Array[PlayerCharacter]:
	return _characters.filter(
		func(character: PlayerCharacter) -> bool: return not character.slot.is_absent
	)


## Menor retângulo, em coordenadas globais, que contém todos os personagens com jogador.
func get_area() -> Rect2:
	return _area_of(get_led_characters())


## Reduz o deslocamento que afastaria `character` do grupo além de `max_spread`.
## Aproximar-se é sempre permitido, e os demais personagens nunca são movidos.
func limit_motion(character: PlayerCharacter, motion: Vector2) -> Vector2:
	var others := get_led_characters().filter(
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


func _guide(character: PlayerCharacter, delta: float) -> Vector2:
	return _followers[character].guide(get_led_characters(), delta)


func _update_followers() -> void:
	_followers.clear()
	for character in _characters:
		if character.slot.is_absent:
			_followers[character] = Follower.new(character, _followers.size())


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
