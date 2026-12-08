class_name CampSite
extends GameMap
## Cenário de um acampamento: o grupo reunido junto ao fogo, com uma barraca para cada um.
##
## Ocupa o lugar do mapa enquanto o grupo está acampado. Não tem colisões que importem: ninguém anda
## aqui. Os lugares e as barracas são numerados pelos jogadores.

const _CHARACTER_SCENE := preload("res://src/characters/character_visual.tscn")
## Poses de quem se senta, na ordem dos lugares.
const _POSES: Array[int] = [1, 0, 1, 0]
## Espaço acima de quem está na borda da área, e ao redor dela.
const _TENT_SIZE := Vector2(112.0, 124.0)
const _FRONT_ROOM := 24.0
## Quanto leva para a luz acompanhar uma hora de espera ou de descanso.
const _LIGHT_TIME := 1.6

var _players: Array[int] = []
var _shown_minute := -1
var _light_tween: Tween

@onready var _seats: Node2D = $Seats
@onready var _tents: Node2D = $Tents


## Arma as barracas de quem faz parte do grupo. Chame antes de colocar a cena na árvore.
func setup(players: Array[int]) -> void:
	_players = players
	for index in $Tents.get_child_count():
		if index not in players:
			$Tents.get_node("Tent%d" % (index + 1)).free()


## Senta um personagem no lugar do jogador, virado para o fogo.
func seat(player: int, sheet: CharacterSheet) -> void:
	var place: Marker2D = _seats.get_node("Seat%d" % (player + 1))
	if place.get_child_count() == 0:
		var visual: CharacterVisual = _CHARACTER_SCENE.instantiate()
		visual.casts_shadow = true
		place.add_child(visual)
	var character: CharacterVisual = place.get_child(0)
	character.display(sheet)
	character.sit(_POSES[player])
	character.face_toward(get_spot_position("fire") - place.global_position)


## O que a câmera precisa enquadrar: as barracas, o fogo e quem está sentado.
func get_area() -> Rect2:
	var area := Rect2(get_spot_position("fire"), Vector2.ZERO)
	for tent: Node2D in _tents.get_children():
		area = area.merge(Rect2(
			tent.global_position - Vector2(_TENT_SIZE.x / 2.0, _TENT_SIZE.y), _TENT_SIZE
		))
	for player in _players:
		var place: Marker2D = _seats.get_node("Seat%d" % (player + 1))
		area = area.expand(place.global_position + Vector2(0.0, _FRONT_ROOM))
	return area


## Aqui o tempo só passa aos saltos. A luz acompanha aos poucos.
func follow_time(minute: int) -> void:
	if _light_tween != null:
		_light_tween.kill()
	if _shown_minute < 0:
		_show_minute(minute)
		return
	var end := minute if minute >= _shown_minute else minute + Clock.DAY
	_light_tween = create_tween()
	_light_tween.tween_method(
		func(shown: int) -> void: _show_minute(shown % Clock.DAY), _shown_minute, end, _LIGHT_TIME
	)


func _show_minute(minute: int) -> void:
	_shown_minute = minute
	super.follow_time(minute)
