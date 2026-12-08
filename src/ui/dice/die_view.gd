class_name DieView
extends TextureRect
## Um dado na tela. Só representa: recebe o número que já saiu, rola e para nele.
##
## É um sólido de verdade, desenhado em baixa resolução para combinar com os personagens.

## O dado parou.
signal landed

const ROLL_TIME := 1.3

## Segundos até parar. Em uma luta, com muitas rolagens, é mais rápido.
var roll_time := ROLL_TIME

## Lado da imagem, antes de ser ampliada.
const _RESOLUTION := 120
const _CAMERA_SIZE := 2.7
const _SHADER := preload("res://src/ui/dice/die.gdshader")
const _INK := Color("1b1823")
const _NUMBER_COLOR := Color("fff6e0")
## Tamanho do número em cada dado, para caber na face.
const _NUMBER_SIZES: Dictionary[int, float] = {
	4: 0.7, 6: 0.95, 8: 0.72, 10: 0.58, 12: 0.62, 20: 0.52, 100: 0.46
}
## O número de uma face vista muito de lado vira um borrão.
const _MIN_FACING := 0.6
## Um d4 ou um d6 visto bem de frente pareceria chapado.
const _TILT := Vector3(0.32, -0.36, 0.0)
const _SPINS := 2.5
## A partir deste tempo, o som é o de dados que rolam pela mesa, e não o de um toque só.
const _LONG_ROLL_TIME := 1.0
const _HOP := 0.34
const _SLIDE := 0.3

var _sides := 20
var _value := 20
var _is_rolling := false
var _time := 0.0
var _axis := Vector3.RIGHT

var _viewport := SubViewport.new()
var _body := Node3D.new()
var _solid := MeshInstance3D.new()
var _outline := MeshInstance3D.new()
var _material := ShaderMaterial.new()
## Número escrito em cada face, na ordem delas.
var _numbers: Array[Label3D] = []


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_viewport.size = Vector2i.ONE * _RESOLUTION
	_viewport.own_world_3d = true
	_viewport.transparent_bg = true
	add_child(_viewport)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = _CAMERA_SIZE
	camera.position.z = 3.0
	_viewport.add_child(camera)
	_viewport.add_child(_body)
	_material.shader = _SHADER
	_solid.material_override = _material
	var ink := StandardMaterial3D.new()
	ink.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ink.albedo_color = _INK
	_outline.material_override = ink
	_body.add_child(_solid)
	_body.add_child(_outline)
	texture = _viewport.get_texture()
	_build()
	_update_rendering()


func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED and is_node_ready():
		_update_rendering()


func _process(delta: float) -> void:
	if not _is_rolling:
		return
	_time = minf(_time + delta, roll_time)
	_pose()
	if _time >= roll_time:
		_is_rolling = false
		landed.emit()


## Mostra um dado parado, com a maior face para a frente. Só depois de estar na tela.
func show_die(sides: int, color: Color) -> void:
	var is_new_shape := sides != _sides
	_sides = sides
	_material.set_shader_parameter("dark", color.darkened(0.55))
	_material.set_shader_parameter("base", color.darkened(0.12))
	_material.set_shader_parameter("light", color.lightened(0.3))
	if is_new_shape:
		_build()
	show_value(sides)


## Mostra o dado já parado no número.
func show_value(value: int) -> void:
	_value = value
	_is_rolling = false
	_time = roll_time
	_pose()


## Rola até parar no número, que já foi sorteado.
func roll_to(value: int) -> void:
	_value = value
	_time = 0.0
	# O giro é só enfeite: não usa, nem altera, o acaso das regras.
	_axis = Vector3(randf_range(0.6, 1.0), randf_range(-0.8, 0.8), randf_range(-0.3, 0.3))
	_axis = _axis.normalized()
	_is_rolling = true
	AudioManager.play("dice" if roll_time >= _LONG_ROLL_TIME else "die_quick")
	_pose()


## Som de um 20 ou de um 1 que valeu em um d20.
static func play_fate(natural: int) -> void:
	if natural == 20:
		AudioManager.play("die_critical")
	elif natural == 1:
		AudioManager.play("die_fumble")


## Termina a animação agora.
func skip() -> void:
	if _is_rolling:
		_time = roll_time


func _build() -> void:
	var shape := DieShape.get_for(_sides)
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	for number in _numbers:
		number.queue_free()
	_numbers.clear()
	for face in shape.faces:
		for index in range(1, face.corners.size() - 1):
			# Em ordem horária, vista de fora, como o Godot espera.
			vertices.append_array([
				face.corners[0], face.corners[index + 1], face.corners[index]
			])
			normals.append_array([face.normal, face.normal, face.normal])
		_numbers.append(_create_number(face))
	_solid.mesh = _create_mesh(Mesh.PRIMITIVE_TRIANGLES, vertices, normals)
	var lines := PackedVector3Array()
	for point in shape.edges:
		lines.append(point * 1.005)
	_outline.mesh = _create_mesh(Mesh.PRIMITIVE_LINES, lines)


func _create_mesh(
	primitive: Mesh.PrimitiveType, vertices: PackedVector3Array, normals := PackedVector3Array()
) -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	if not normals.is_empty():
		arrays[Mesh.ARRAY_NORMAL] = normals
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(primitive, arrays)
	return mesh


func _create_number(face: DieShape.Face) -> Label3D:
	var number := Label3D.new()
	number.text = str(face.number)
	number.font = _get_number_font()
	number.font_size = 64
	number.outline_size = 0
	number.pixel_size = _NUMBER_SIZES[_sides] / 64.0
	number.modulate = _NUMBER_COLOR
	number.double_sided = false
	number.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	number.alpha_cut = Label3D.ALPHA_CUT_DISCARD
	number.basis = _get_face_basis(face)
	number.position = face.center * 1.01
	_body.add_child(number)
	return number


## A fonte dos textos, em negrito e com algarismos da mesma altura.
func _get_number_font() -> Font:
	return get_theme_font("font", &"InkStrongLabel")


## Posição no instante atual: gira cada vez menos, em pulos cada vez menores.
func _pose() -> void:
	var progress := _time / roll_time
	var left := pow(1.0 - progress, 2.2)
	var shape := DieShape.get_for(_sides)
	var face := shape.find_face(_value)
	if _sides == 100:
		_numbers[shape.faces.find(face)].text = str(_value)
	_body.basis = Basis(_axis, left * _SPINS * TAU) * _get_face_basis(face).transposed()
	if _sides <= 6:
		_body.basis = Basis.from_euler(_TILT) * _body.basis
	_body.position = Vector3(-left * _SLIDE, absf(sin(progress * PI * 3.0)) * left * _HOP, 0.0)
	for index in _numbers.size():
		var facing := (_body.basis * shape.faces[index].normal).z
		_numbers[index].visible = facing > _MIN_FACING


## Eixos da face: direita, alto do número e para fora.
func _get_face_basis(face: DieShape.Face) -> Basis:
	return Basis(face.up.cross(face.normal), face.up, face.normal)


## Escondido, não gasta nada.
func _update_rendering() -> void:
	_viewport.render_target_update_mode = (
		SubViewport.UPDATE_ALWAYS if is_visible_in_tree() else SubViewport.UPDATE_DISABLED
	)
