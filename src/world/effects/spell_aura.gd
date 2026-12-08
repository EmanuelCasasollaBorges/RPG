class_name SpellAura
extends Node2D
## O que fica em volta de alguém enquanto uma magia dura. É discreto, para a vida e os ícones
## continuarem legíveis.

const _SHADER := preload("res://src/world/effects/spell_aura.gdshader")
const _RING_SIZE := Vector2(48.0, 24.0)
const _BUBBLE_SIZE := Vector2(50.0, 66.0)
const _FADE_DURATION := 0.4
const _CHAIN_COUNT := 9


## Cria uma das `SpellArt.AURAS`. `zoom` é o tamanho do corpo em casas.
static func create(kind: String, color: Color, zoom := 1.0) -> SpellAura:
	var aura := SpellAura.new()
	aura.scale = Vector2.ONE * zoom
	match kind:
		"bubble":
			aura.add_child(create_shape(color, true))
		"chains":
			aura.add_child(aura._create_chains(color))
		"blur":
			# O próprio corpo treme. O anel só diz de quem é.
			aura.add_child(create_shape(Color(color, 0.5), false))
		_:
			aura.add_child(create_shape(color, false))
	aura.modulate.a = 0.0
	aura.ready.connect(func() -> void:
		aura.create_tween().tween_property(aura, "modulate:a", 1.0, _FADE_DURATION)
	)
	return aura


## Some aos poucos.
func fade() -> void:
	var tween := create_tween()
	tween.tween_property(self, "modulate:a", 0.0, _FADE_DURATION)
	tween.tween_callback(queue_free)


## Anel no chão ou bolha em volta do corpo, com a origem nos pés.
static func create_shape(color: Color, is_bubble: bool) -> Node2D:
	var size := _BUBBLE_SIZE if is_bubble else _RING_SIZE
	var shape := Polygon2D.new()
	var center := Vector2(0.0, -size.y / 2.0 + 6.0) if is_bubble else Vector2.ZERO
	var half := size / 2.0
	shape.polygon = PackedVector2Array([
		center - half, center + Vector2(half.x, -half.y), center + half, center + Vector2(-half.x, half.y)
	])
	shape.texture = PlaceholderTexture2D.new()
	shape.uv = PackedVector2Array([Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN])
	shape.z_index = 1 if is_bubble else -1
	var material := ShaderMaterial.new()
	material.shader = _SHADER
	material.set_shader_parameter("tint", color)
	material.set_shader_parameter("is_bubble", is_bubble)
	material.set_shader_parameter("pixels", size)
	shape.material = material
	return shape


## Elos de luz que giram em volta de quem está preso.
func _create_chains(color: Color) -> Node2D:
	var chains := Node2D.new()
	chains.material = CanvasItemMaterial.new()
	chains.material.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	chains.z_index = 1
	chains.draw.connect(func() -> void:
		var time := Time.get_ticks_msec() / 1000.0
		for ring: Array in [[-14.0, 1.0], [-34.0, -1.0]]:
			for index in _CHAIN_COUNT:
				var angle: float = index * TAU / _CHAIN_COUNT + time * 1.1 * ring[1]
				var point := Vector2(cos(angle) * 19.0, sin(angle) * 6.0 + ring[0])
				var tone := color if sin(angle) > 0.0 else color.darkened(0.4)
				chains.draw_rect(Rect2(point - Vector2(3.0, 2.0), Vector2(6.0, 4.0)), tone, false, 2.0)
	)
	set_process(true)
	return chains


func _process(_delta: float) -> void:
	for child: Node2D in get_children():
		child.queue_redraw()
