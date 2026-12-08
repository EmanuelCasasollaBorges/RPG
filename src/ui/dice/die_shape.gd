class_name DieShape
extends RefCounted
## Forma de um dado: as faces, o número de cada uma e as arestas.

## Uma face. `corners` está em ordem, e `up` aponta para o alto do número.
class Face:
	var number: int
	var corners: PackedVector3Array
	var center: Vector3
	var normal: Vector3
	var up: Vector3


## Quanto dois valores podem diferir e ainda contar como iguais.
const _TOLERANCE := 0.001

static var _shapes: Dictionary[int, DieShape] = {}

var faces: Array[Face] = []
## Pontas de cada aresta, duas a duas.
var edges := PackedVector3Array()


## Forma do dado com esse número de faces. O de 100 usa a do d10: só muda o número escrito.
static func get_for(sides: int) -> DieShape:
	if not _shapes.has(sides):
		_shapes[sides] = DieShape.new(_get_corners(sides))
	return _shapes[sides]


## Monta o sólido convexo que tem os pontos como vértices, todos a até 1 do centro.
func _init(corners: PackedVector3Array) -> void:
	for a in corners.size():
		for b in range(a + 1, corners.size()):
			for c in range(b + 1, corners.size()):
				_add_face(corners, a, b, c)
	_number_faces()
	for face in faces:
		for index in face.corners.size():
			edges.append(face.corners[index])
			edges.append(face.corners[(index + 1) % face.corners.size()])


func find_face(number: int) -> Face:
	for face in faces:
		if face.number == number:
			return face
	return faces[0]


## Três pontos formam uma face se todos os outros ficarem do mesmo lado do plano deles.
func _add_face(corners: PackedVector3Array, a: int, b: int, c: int) -> void:
	var normal := (corners[b] - corners[a]).cross(corners[c] - corners[a])
	if normal.length() < _TOLERANCE:
		return
	normal = normal.normalized()
	if normal.dot(corners[a]) < 0.0:
		normal = -normal
	var distance := normal.dot(corners[a])
	var own := PackedVector3Array()
	for corner in corners:
		var side := normal.dot(corner) - distance
		if side > _TOLERANCE:
			return
		if side > -_TOLERANCE:
			own.append(corner)
	if faces.any(func(face: Face) -> bool: return face.normal.is_equal_approx(normal)):
		return

	var face := Face.new()
	face.normal = normal
	for corner in own:
		face.center += corner / own.size()
	var first := (own[0] - face.center).normalized()
	var sorted := Array(own)
	sorted.sort_custom(func(one: Vector3, other: Vector3) -> bool:
		return _get_angle(first, one - face.center, normal) < _get_angle(
			first, other - face.center, normal
		)
	)
	face.corners = PackedVector3Array(sorted)
	face.up = first
	if own.size() == 4:
		# Nas faces de quatro pontas, o número fica reto com a ponta mais longa ou com um lado.
		face.up = _get_square_up(face)
	faces.append(face)


func _get_square_up(face: Face) -> Vector3:
	var lengths := Array(face.corners).map(
		func(corner: Vector3) -> float: return (corner - face.center).length()
	)
	if lengths.max() - lengths.min() < _TOLERANCE:
		return ((face.corners[0] + face.corners[1]) / 2.0 - face.center).normalized()
	return (face.corners[lengths.find(lengths.max())] - face.center).normalized()


## Como nos dados de verdade, faces opostas somam sempre o mesmo.
func _number_faces() -> void:
	var next := 1
	for face in faces:
		if face.number != 0:
			continue
		face.number = next
		for other in faces:
			if other.number == 0 and other.normal.is_equal_approx(-face.normal):
				other.number = faces.size() + 1 - next
		next += 1


static func _get_angle(from: Vector3, to: Vector3, axis: Vector3) -> float:
	return fposmod(from.signed_angle_to(to, axis), TAU - _TOLERANCE)


static func _get_corners(sides: int) -> PackedVector3Array:
	var corners := PackedVector3Array()
	var signs: Array[float] = [-1.0, 1.0]
	var golden := (1.0 + sqrt(5.0)) / 2.0
	match sides:
		4:
			corners = [
				Vector3(1, 1, 1), Vector3(1, -1, -1), Vector3(-1, 1, -1), Vector3(-1, -1, 1)
			]
		6:
			corners = _get_cube()
		8:
			for value in signs:
				corners.append_array([
					Vector3(value, 0, 0), Vector3(0, value, 0), Vector3(0, 0, value)
				])
		12:
			corners = _get_cube()
			for a in signs:
				for b in signs:
					for shift in 3:
						corners.append(_shift(Vector3(0, a / golden, b * golden), shift))
		20:
			for a in signs:
				for b in signs:
					for shift in 3:
						corners.append(_shift(Vector3(0, a, b * golden), shift))
		_:
			# Dez pipas: um anel em zigue-zague e duas pontas, na altura que deixa as faces planas.
			var height := 0.105
			for index in 10:
				var angle := index * TAU / 10.0
				corners.append(Vector3(cos(angle), height if index % 2 else -height, sin(angle)))
			var slope := (1.0 + cos(PI / 5.0)) / (1.0 - cos(PI / 5.0))
			for value in signs:
				corners.append(Vector3(0, value * height * slope, 0))
	var radius := 0.0
	for corner in corners:
		radius = maxf(radius, corner.length())
	for index in corners.size():
		corners[index] /= radius
	return corners


static func _get_cube() -> PackedVector3Array:
	var corners := PackedVector3Array()
	for index in 8:
		corners.append(Vector3(
			1.0 if index & 1 else -1.0, 1.0 if index & 2 else -1.0, 1.0 if index & 4 else -1.0
		))
	return corners


static func _shift(point: Vector3, count: int) -> Vector3:
	return [point, Vector3(point.z, point.x, point.y), Vector3(point.y, point.z, point.x)][count]
