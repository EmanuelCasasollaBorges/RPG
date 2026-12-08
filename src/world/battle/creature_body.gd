class_name CreatureBody
extends Node2D
## Presença de uma criatura no mapa, antes e durante uma luta.

const _FADE_DURATION := 0.5
const _GLEAM_SCENE := preload("res://src/world/light/gleam.tscn")
const _RING := preload("res://assets/placeholder/player_ring.png")

var visual := CreatureVisual.new()

var _creature: Creature
var _ring := Sprite2D.new()


func _init(creature: Creature) -> void:
	_creature = creature
	_ring.texture = _RING
	_ring.position.y = 4.0
	_ring.modulate = BattleTexts.ENEMY_COLOR
	_ring.scale = Vector2.ONE * BodySize.get_cells(creature.size)
	_ring.hide()
	add_child(_ring)
	add_child(visual)


func _ready() -> void:
	visual.display(_creature)


func get_creature() -> Creature:
	return _creature


## Nos lugares escuros, uma luz fraca, para ninguém lutar contra o que não vê.
func add_gleam() -> void:
	add_child(_GLEAM_SCENE.instantiate())


## O anel só marca quem está lutando.
func show_ring(is_visible: bool) -> void:
	_ring.visible = is_visible


func appear() -> void:
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, _FADE_DURATION)


func leave() -> void:
	var tween := create_tween()
	tween.tween_property(self, "modulate:a", 0.0, _FADE_DURATION)
	tween.tween_callback(queue_free)
