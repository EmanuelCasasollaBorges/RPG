class_name SpellArt
## O que se vê de cada magia: o gesto, o que voa, o que atinge e o que cobre uma área.
##
## Cada magia escolhe, em `look`, um nome de cada tipo e a cor. Os nomes estão aqui; uma magia nova com
## nomes conhecidos não precisa de código. O que fica em volta de alguém é de `SpellAura`, e o que fica
## no chão, de `SpellZone`.

const PROJECTILES: Array[String] = ["acid", "fire", "ice", "light", "arcane"]
const IMPACTS: Array[String] = [
	"splash", "flame", "blessing", "arcane", "cloud", "frost", "holy", "spark", "healing", "curse",
	"ward", "mist",
]
const AREAS: Array[String] = [
	"flames", "grease", "mist", "shockwave", "explosion", "lightning", "spirits"
]
const AURAS: Array[String] = ["glow", "shadow", "bubble", "blur", "chains"]

## Altura do peito, onde as magias acertam.
const CHEST := Vector2(0.0, -24.0)

## Acima de todos os corpos.
const _HEIGHT := 3
const _TINT_SHADER := preload("res://src/world/effects/spell_tint.gdshader")
const _GLOW := preload("res://src/world/light/glow.tres")

const _BOLT_SPEED := 460.0
## Distância entre os pontos de uma área.
const _SPACING := 32.0
const _FOLDER := "res://assets/effects"
## Cada folha: quantidade de quadros, quadros por segundo e altura do centro acima da base.
const _SHEETS: Dictionary[String, Array] = {
	"charge": [7, 16.0, 24.0],
	"fire_burst": [7, 15.0, 26.0],
	"spark": [7, 16.0, 24.0],
	"dark_burst": [7, 14.0, 40.0],
	"lightning": [10, 17.0, 60.0],
	"puff": [6, 11.0, 18.0],
}
## O que cada acerto mostra. `sparks` é a quantidade de faíscas, e `rise`, para onde elas vão: positivo
## sobe, negativo cai.
const _IMPACTS: Dictionary[String, Dictionary] = {
	"flame": {"sheet": "fire_burst", "is_painted": true, "sparks": 12, "rise": 1.0},
	"frost": {"sheet": "dark_burst", "sparks": 14, "rise": -1.0},
	"spark": {"sheet": "spark", "scale": 2.0, "sparks": 12, "rise": 0.0},
	"arcane": {"sheet": "spark", "scale": 1.5, "sparks": 10, "rise": 0.0},
	"curse": {"sheet": "dark_burst", "sparks": 8, "rise": 1.0},
	"holy": {"beam": true, "sheet": "lightning", "sparks": 16, "rise": 1.0},
	"healing": {"ring": true, "sparks": 22, "rise": 1.0},
	"blessing": {"ring": true, "beam": true, "sparks": 16, "rise": -1.0},
	"ward": {"bubble": true, "sparks": 8, "rise": 0.0},
	"splash": {"sparks": 24, "rise": -2.0},
	"cloud": {"sheet": "puff", "scale": 1.3, "alpha": 0.7, "sparks": 10, "rise": 0.5},
	"mist": {"sheet": "puff", "scale": 1.2, "alpha": 0.75, "sparks": 8, "rise": 0.5},
}


static func get_color(spell: Spell) -> Color:
	return Color(spell.look.color)


## Toca o som da magia em um momento: `cast`, `fly`, `impact` ou `area`.
static func sound(spell: Spell, moment: String, point: Vector2) -> void:
	AudioManager.play_from("spell_%s" % spell.look.sound, moment, point)


## Luz que se junta nas mãos de quem conjura. `point` é a posição dos pés.
static func charge(parent: Node, color: Color, point: Vector2) -> void:
	var root := _create_root(parent, point, 0.7)
	_add_sheet(root, "charge", color)
	_add_light(root, color, 0.5, 0.45)


## Voa do peito de um ao peito de outro. Espere, para o acerto vir na hora.
static func fly(parent: Node, kind: String, color: Color, from: Vector2, to: Vector2) -> void:
	var bolt := Node2D.new()
	bolt.z_index = _HEIGHT
	parent.add_child(bolt)
	bolt.global_position = from + CHEST
	bolt.rotation = (to - from).angle()
	var trail := _create_sparks(color, 26, 0.0)
	trail.one_shot = false
	trail.explosiveness = 0.0
	trail.lifetime = 0.35
	trail.local_coords = false
	trail.position = Vector2(-8.0, 0.0)
	bolt.add_child(trail)
	bolt.add_child(_create_core(kind, color))
	_add_light(bolt, color, 0.55, 5.0)
	var tween := bolt.create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	tween.tween_property(
		bolt, "global_position", to + CHEST, maxf(from.distance_to(to) / _BOLT_SPEED, 0.08)
	)
	await tween.finished
	bolt.queue_free()


## Mostra um dos `IMPACTS` e some sozinho. `point` é a posição dos pés de quem foi atingido.
static func burst(parent: Node, kind: String, color: Color, point: Vector2, zoom := 1.0) -> void:
	var look: Dictionary = _IMPACTS[kind]
	var root := _create_root(parent, point, 1.6)
	root.scale = Vector2.ONE * zoom
	if look.has("ring"):
		_add_ring(root, color)
	if look.has("beam"):
		_add_beam(root, color)
	if look.has("bubble"):
		_add_bubble(root, color)
	if look.has("sheet"):
		var sprite := _add_sheet(root, look.sheet, color, look.get("is_painted", false))
		sprite.scale = Vector2.ONE * look.get("scale", 1.0)
		sprite.modulate.a = look.get("alpha", 1.0)
	var sparks := _create_sparks(color, look.sparks, look.rise)
	sparks.position = CHEST
	root.add_child(sparks)
	_add_light(root, color, 0.8, 0.5)


## Cobre as casas com uma das `AREAS`, a partir de `origin`, e espera o momento do dano.
static func cover(
	parent: Node, kind: String, color: Color, points: Array[Vector2], origin: Vector2
) -> void:
	if kind == "lightning":
		await _strike_line(parent, color, points, origin)
		return
	var farthest := 0.0
	for point in points:
		farthest = maxf(farthest, origin.distance_to(point))
	if kind in ["explosion", "shockwave"]:
		_add_wave(parent, color, origin, farthest)
	for point in points:
		# Metade das casas, como em um tabuleiro, basta para cobrir todas, e o mapa continua à vista.
		var square := Vector2i((point / _SPACING).floor())
		if kind in ["explosion", "mist", "shockwave"] and (square.x + square.y) % 2 != 0:
			continue
		var timer := parent.get_tree().create_timer(
			origin.distance_to(point) / 420.0 + randf() * 0.06, false
		)
		timer.timeout.connect(_burst_in_area.bind(parent, kind, color, point))
	await parent.get_tree().create_timer(farthest / 420.0 + 0.25, false).timeout


static func _burst_in_area(parent: Node, kind: String, color: Color, point: Vector2) -> void:
	if not is_instance_valid(parent):
		return
	var root := _create_root(parent, point, 1.0)
	match kind:
		"flames", "explosion":
			var fire := _add_sheet(root, "fire_burst", color, true)
			fire.scale = Vector2.ONE * (1.25 if kind == "explosion" else 0.8)
		"shockwave":
			var dust := _add_sheet(root, "puff", color)
			dust.modulate.a = 0.55
		"mist":
			var mist := _add_sheet(root, "puff", color)
			mist.modulate.a = 0.5
			mist.speed_scale = 0.6


## Raio em linha reta, que treme antes de sumir.
static func _strike_line(
	parent: Node, color: Color, points: Array[Vector2], origin: Vector2
) -> void:
	var end := origin
	for point in points:
		if origin.distance_to(point) > origin.distance_to(end):
			end = point
	var root := _create_root(parent, Vector2.ZERO, 0.75)
	var lines: Array[Line2D] = []
	for width: float in [9.0, 4.0, 1.5]:
		var line := Line2D.new()
		line.width = width
		line.default_color = Color.WHITE if width < 2.0 else Color(color, 0.45 if width > 5.0 else 0.95)
		line.material = _create_glow_material()
		root.add_child(line)
		lines.append(line)
	var tween := root.create_tween()
	for _time in 7:
		tween.tween_callback(_shake_line.bind(lines, origin + CHEST, end + CHEST))
		tween.tween_interval(0.06)
	tween.tween_property(root, "modulate:a", 0.0, 0.2)
	for point in points:
		_add_light(root, color, 0.35, 0.5).global_position = point
	await parent.get_tree().create_timer(0.35, false).timeout


static func _shake_line(lines: Array[Line2D], from: Vector2, to: Vector2) -> void:
	var path := PackedVector2Array([from])
	var count := maxi(roundi(from.distance_to(to) / 22.0), 2)
	var side := (to - from).normalized().orthogonal()
	for index in range(1, count):
		path.append(from.lerp(to, index / float(count)) + side * randf_range(-9.0, 9.0))
	path.append(to)
	for line in lines:
		line.points = path


static func _create_root(parent: Node, point: Vector2, duration: float) -> Node2D:
	var root := Node2D.new()
	root.z_index = _HEIGHT
	parent.add_child(root)
	root.global_position = point
	var tween := root.create_tween()
	tween.tween_interval(duration)
	tween.tween_callback(root.queue_free)
	return root


static func _add_sheet(
	root: Node2D, sheet: String, color: Color, is_painted := false
) -> AnimatedSprite2D:
	var sprite := AnimatedSprite2D.new()
	sprite.sprite_frames = _get_frames(sheet)
	sprite.position.y = -_SHEETS[sheet][2]
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.material = _create_glow_material() if is_painted else create_tint(color)
	if sheet == "puff":
		# A fumaça é toda branca: basta a cor.
		sprite.material = _create_glow_material()
		sprite.modulate = color
	sprite.animation_finished.connect(sprite.hide)
	root.add_child(sprite)
	sprite.play()
	return sprite


## Os quadros de cada folha são montados uma só vez.
static var _frames: Dictionary[String, SpriteFrames] = {}


static func _get_frames(sheet: String) -> SpriteFrames:
	if not _frames.has(sheet):
		var texture: Texture2D = load(_FOLDER.path_join(sheet + ".png"))
		var frames := SpriteFrames.new()
		frames.set_animation_loop(&"default", false)
		frames.set_animation_speed(&"default", _SHEETS[sheet][1])
		var width: float = texture.get_width() / float(_SHEETS[sheet][0])
		for index: int in _SHEETS[sheet][0]:
			var frame := AtlasTexture.new()
			frame.atlas = texture
			frame.region = Rect2(index * width, 0.0, width, texture.get_height())
			frames.add_frame(&"default", frame)
		_frames[sheet] = frames
	return _frames[sheet]


static func create_tint(color: Color) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = _TINT_SHADER
	material.set_shader_parameter("tint", color)
	return material


## Sem sombra, para brilhar no escuro.
static func _create_glow_material() -> CanvasItemMaterial:
	var material := CanvasItemMaterial.new()
	material.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	return material


## Meio de um projétil: uma ponta clara dentro de uma gota da cor da magia.
static func _create_core(kind: String, color: Color) -> Node2D:
	var core := Node2D.new()
	core.material = _create_glow_material()
	var length := 20.0 if kind in ["ice", "light"] else 13.0
	var width := 5.0 if kind in ["ice", "light"] else 7.0
	core.draw.connect(func() -> void:
		for layer: Array in [[1.0, color.darkened(0.25)], [0.75, color], [0.4, Color.WHITE]]:
			var part: float = layer[0]
			core.draw_colored_polygon(PackedVector2Array([
				Vector2(width, 0.0) * part, Vector2(0.0, width) * part, Vector2(-length, 0.0) * part,
				Vector2(0.0, -width) * part,
			]), layer[1])
	)
	return core


static func _create_sparks(color: Color, amount: int, rise: float) -> CPUParticles2D:
	var sparks := CPUParticles2D.new()
	sparks.amount = amount
	sparks.one_shot = true
	sparks.explosiveness = 0.85
	sparks.lifetime = 0.9
	sparks.lifetime_randomness = 0.5
	sparks.direction = Vector2.UP
	sparks.spread = 180.0
	sparks.initial_velocity_min = 18.0
	sparks.initial_velocity_max = 62.0
	sparks.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	sparks.emission_sphere_radius = 10.0
	sparks.gravity = Vector2(0.0, -70.0 * rise)
	sparks.scale_amount_min = 1.5
	sparks.scale_amount_max = 3.5
	var fade := Gradient.new()
	fade.set_color(0, color.lightened(0.6))
	fade.set_color(1, Color(color, 0.0))
	fade.add_point(0.5, color)
	sparks.color_ramp = fade
	sparks.material = _create_glow_material()
	sparks.emitting = true
	return sparks


static func _add_light(root: Node2D, color: Color, energy: float, duration: float) -> PointLight2D:
	var light := PointLight2D.new()
	light.texture = _GLOW
	light.color = color
	light.energy = energy
	light.position = CHEST if root.rotation == 0.0 else Vector2.ZERO
	light.texture_scale = 0.9
	root.add_child(light)
	light.create_tween().tween_property(light, "energy", 0.0, duration).set_ease(Tween.EASE_IN)
	return light


## Anel que se abre no chão.
static func _add_ring(root: Node2D, color: Color) -> void:
	var ring := SpellAura.create_shape(color, false)
	root.add_child(ring)
	ring.scale = Vector2.ONE * 0.4
	var tween := ring.create_tween()
	tween.tween_property(ring, "scale", Vector2.ONE * 1.15, 0.45).set_ease(Tween.EASE_OUT)
	tween.tween_property(ring, "modulate:a", 0.0, 0.5)


static func _add_bubble(root: Node2D, color: Color) -> void:
	var bubble := SpellAura.create_shape(color, true)
	root.add_child(bubble)
	bubble.scale = Vector2.ONE * 1.5
	var tween := bubble.create_tween()
	tween.tween_property(bubble, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK)
	tween.tween_interval(0.35)
	tween.tween_property(bubble, "modulate:a", 0.0, 0.4)


## Coluna de luz que desce do céu.
static func _add_beam(root: Node2D, color: Color) -> void:
	var beam := Node2D.new()
	beam.material = CanvasItemMaterial.new()
	beam.material.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	beam.material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	beam.draw.connect(func() -> void:
		for half: float in [15.0, 9.0, 4.0]:
			var bottom := Color(color, 0.32)
			var top := Color(color, 0.0)
			beam.draw_polygon(
				PackedVector2Array([
					Vector2(-half, 0.0), Vector2(half, 0.0), Vector2(half * 0.8, -150.0),
					Vector2(-half * 0.8, -150.0),
				]),
				PackedColorArray([bottom, bottom, top, top])
			)
	)
	root.add_child(beam)
	beam.scale.x = 0.1
	var tween := beam.create_tween()
	tween.tween_property(beam, "scale:x", 1.0, 0.12)
	tween.tween_interval(0.3)
	tween.tween_property(beam, "scale:x", 0.0, 0.35)


## Onda que corre do centro até a beirada da área.
static func _add_wave(parent: Node, color: Color, origin: Vector2, radius: float) -> void:
	var root := _create_root(parent, origin, 0.9)
	var wave := Node2D.new()
	wave.material = _create_glow_material()
	wave.draw.connect(func() -> void:
		wave.draw_arc(Vector2.ZERO, maxf(radius, 24.0), 0.0, TAU, 40, Color(color, 0.8), 5.0)
		wave.draw_arc(Vector2.ZERO, maxf(radius, 24.0) - 6.0, 0.0, TAU, 40, Color(1, 1, 1, 0.55), 2.0)
	)
	root.add_child(wave)
	wave.scale = Vector2.ONE * 0.1
	var tween := wave.create_tween()
	tween.tween_property(wave, "scale", Vector2.ONE, 0.3).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(wave, "modulate:a", 0.0, 0.25).set_delay(0.18)
	var light := _add_light(root, color, 1.4, 0.7)
	light.texture_scale = clampf(radius / 60.0, 1.0, 3.0)
