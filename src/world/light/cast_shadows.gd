class_name CastShadows
extends CanvasGroup
## Sombras dos objetos de um mapa. Ficam em um só grupo para não escurecerem ao se cruzar.

## Grupo dos sprites que projetam sombra.
const _SOURCE_GROUP := &"casts_shadow"
const _SKEW := 0.95
const _SHADER := preload("res://src/characters/cast_shadow.gdshader")


## Projeta a sombra de cada objeto de `root`. O comprimento é relativo à altura do objeto.
func cast(root: Node, color: Color, length: float) -> void:
	self_modulate = color
	var shadow_material := ShaderMaterial.new()
	shadow_material.shader = _SHADER
	for source: Node2D in get_tree().get_nodes_in_group(_SOURCE_GROUP):
		if not root.is_ancestor_of(source):
			continue
		var shadow := Sprite2D.new()
		shadow.texture = _get_texture(source)
		shadow.centered = false
		shadow.offset = source.offset
		shadow.flip_h = source.flip_h
		shadow.material = shadow_material
		shadow.skew = _SKEW
		shadow.scale.y = length
		shadow.position = to_local(source.global_position)
		add_child(shadow)


## Muda a cor e o comprimento de todas, conforme a luz.
func adjust(color: Color, length: float) -> void:
	self_modulate = color
	for shadow: Sprite2D in get_children():
		shadow.scale.y = length


func _get_texture(source: Node2D) -> Texture2D:
	var animated := source as AnimatedSprite2D
	if animated != null:
		return animated.sprite_frames.get_frame_texture(animated.animation, 0)
	return (source as Sprite2D).texture
