class_name SoundSource
extends Node2D
## Marca de onde vem um som do mapa, como uma fogueira ou uma margem. Quem toca é o `AmbiencePlayer`.
##
## Só é ouvida enquanto estiver visível: dentro da luz de uma fogueira, cala-se com ela.

const GROUP := "sound_sources"

## Identificador em `data/audio/sounds`.
@export var sound := ""
## Distância em que deixa de ser ouvida.
@export var reach := 420.0
## Intervalo em segundos entre um som e outro, do menor ao maior. Com zero, o som é contínuo.
@export var every := Vector2i.ZERO


func _ready() -> void:
	add_to_group(GROUP)


func is_continuous() -> bool:
	return every.y <= 0


## Força com que é ouvida de um ponto, de 0 a 1.
func get_level(listening_point: Vector2) -> float:
	if not is_visible_in_tree():
		return 0.0
	return get_level_at(global_position.distance_to(listening_point), reach)


## Cheia de perto, some aos poucos até `limit`.
static func get_level_at(distance: float, limit: float) -> float:
	var nearness := clampf(1.0 - distance / limit, 0.0, 1.0)
	return nearness * nearness * (3.0 - 2.0 * nearness)
