class_name Projectile
extends Sprite2D
## O que voa de quem atira até o alvo.

const _FOLDER := "res://assets/battle/projectiles"
const _SPEED := 620.0
## Altura do peito, de onde sai e aonde chega.
const _CHEST := Vector2(0.0, -22.0)
## As armas de arremesso estão desenhadas com a ponta para cima, à esquerda.
const _WEAPON_ANGLE := PI * 0.75
const _SPINNING: Array[String] = ["handaxe", "dagger", "light_hammer", "flask"]
const _POINTED: Array[String] = ["arrow", "bolt"]


## Voa de um ponto a outro do mapa e some. Um nome sem desenho vira flecha.
static func fly(parent: Node, kind: String, from: Vector2, to: Vector2) -> void:
	var sprite := Projectile.new()
	var path := _FOLDER.path_join(kind + ".png")
	sprite.texture = load(path if ResourceLoader.exists(path) else _FOLDER.path_join("arrow.png"))
	sprite.z_index = 2
	parent.add_child(sprite)
	sprite.global_position = from + _CHEST
	sprite.rotation = (to - from).angle()
	if kind not in _POINTED:
		sprite.rotation += _WEAPON_ANGLE
	var duration := from.distance_to(to) / _SPEED
	var tween := sprite.create_tween()
	tween.tween_property(sprite, "global_position", to + _CHEST, duration)
	if kind in _SPINNING:
		tween.parallel().tween_property(sprite, "rotation", sprite.rotation + TAU * 1.5, duration)
	await tween.finished
	sprite.queue_free()
