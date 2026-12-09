class_name CreatureVisual
extends BodyVisual
## Desenho de uma criatura do catálogo, a partir dos quadros que ela descreve em `art`.

## Parte do ataque em que ele chega ao alvo.
const _HIT_POINT := 0.6
const _SHADOW_COLOR := Color(0.1, 0.12, 0.3, 0.38)

var _art: Dictionary = {}
var _frame_size := Vector2i.ONE
var _scale := 1.0
var _sprite := Sprite2D.new()
var _shadow := Sprite2D.new()


func _ready() -> void:
	_shadow.self_modulate = _SHADOW_COLOR
	_shadow.z_index = -1
	_shadow.scale = Vector2(1.0, 0.5)
	_shadow.skew = 0.95
	_shadow.material = ShaderMaterial.new()
	_shadow.material.shader = preload("res://src/characters/cast_shadow.gdshader")
	for sprite: Sprite2D in [_shadow, _sprite]:
		sprite.centered = false
		add_child(sprite)


## Nas janelas da interface, sem sombra.
func display(creature: Creature, casts_shadow := true) -> void:
	_art = creature.art
	_frame_size = Vector2i(_art.frame[0], _art.frame[1])
	_scale = creature.get_scale()
	_shadow.visible = casts_shadow
	_sprite.scale = Vector2.ONE * _scale
	_shadow.scale = Vector2(1.0, 0.5) * _scale
	var tint := creature.get_tint()
	_sprite.self_modulate = tint
	_shadow.self_modulate = Color(_SHADOW_COLOR, _SHADOW_COLOR.a * tint.a)
	for sprite: Sprite2D in [_shadow, _sprite]:
		sprite.texture = load(creature.get_sheet_path())
		@warning_ignore("integer_division")
		sprite.hframes = sprite.texture.get_width() / _frame_size.x
		sprite.vframes = Facing.size()
		sprite.offset = Vector2(-_frame_size.x / 2.0, -_art.feet)
	# Criaturas iguais não respiram no mesmo compasso.
	_time = randf() * 2.0
	_show_frame()


func get_height() -> float:
	return _art.height * _scale


func strike(_weapon: String, is_ranged := false) -> float:
	var action := "shoot" if is_ranged and not _art.shoot.is_empty() else "attack"
	var count: int = _art[action][1]
	return _start_action(action, count, int(count * _HIT_POINT))


func _get_stride() -> int:
	return maxi(roundi(_art.walk[1] / 2.0), 1)


func _show_frame() -> void:
	if _art.is_empty():
		return
	var frames: Array = _art.rest
	var index := int(_time)
	var action := "fall" if _is_down else _action
	if not action.is_empty():
		frames = _art[action]
		index = _get_action_frame(frames[1])
	elif pace > 0.0:
		frames = _art.walk
	for sprite: Sprite2D in [_sprite, _shadow]:
		sprite.frame_coords = Vector2i(frames[0] + index % frames[1], _facing)
