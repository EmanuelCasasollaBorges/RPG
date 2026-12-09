class_name RegionCanvas
extends Control
## Desenho do mapa da região em pergaminho: geografia, estradas e lugares conhecidos, com névoa onde
## o grupo ainda não esteve. Não decide nada: quem o usa diz o que mostrar.
##
## Os pontos vêm em quadrinhos de `CampaignSchema.REGION_SIZE` e são esticados para o tamanho do nó.

signal place_clicked(place_id: String)

const _PAPER := Color(0.87, 0.79, 0.62)
const _PAPER_DARK := Color(0.72, 0.62, 0.45)
const _INK := Color(0.29, 0.2, 0.13)
const _FOG := Color(0.62, 0.54, 0.4)
const _FOREST := Color(0.42, 0.55, 0.3)
const _FOREST_DARK := Color(0.24, 0.36, 0.18)
const _WATER := Color(0.42, 0.6, 0.7)
const _WATER_DARK := Color(0.25, 0.42, 0.52)
const _MARSH := Color(0.55, 0.58, 0.38)
const _FIELDS := Color(0.86, 0.74, 0.42)
const _MOUNTAIN := Color(0.55, 0.5, 0.45)
const _ROAD := Color(0.48, 0.32, 0.18)
const _SELECTED := Color(0.95, 0.75, 0.2)
const _HERE := Color(0.75, 0.2, 0.18)
const _QUEST := Color(0.95, 0.8, 0.15)
## Até onde, em quadrinhos, cada lugar conhecido afasta a névoa.
const _REVEAL := 9.0
const _FOG_STEP := 2
const _PLACE_RADIUS := 2.2

## Lugares e estradas a desenhar, já filtrados: só o que o grupo conhece.
var places: Array[Dictionary] = []
var roads: Array[Dictionary] = []
var features: Array = []
var visited: Dictionary[String, bool] = {}
var marked: Dictionary[String, bool] = {}
var current := ""
var selected := ""

var _time := 0.0
## Névoa já calculada, um ponto por quadrinho. A tela a estica com suavidade.
var _fog: ImageTexture


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_STOP


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


## Refaz a névoa depois de mudar os lugares ou as estradas.
func refresh() -> void:
	var grid := CampaignSchema.REGION_SIZE
	var clear: Array[Vector2] = []
	for place in places:
		clear.append(Vector2(place.at[0], place.at[1]) + Vector2(0.5, 0.5))
	for road in roads:
		for point: Array in road.points:
			clear.append(Vector2(point[0], point[1]) + Vector2(0.5, 0.5))
	var image := Image.create_empty(grid.x, grid.y, false, Image.FORMAT_RGBA8)
	for y in grid.y:
		for x in grid.x:
			var center := Vector2(x, y) + Vector2(0.5, 0.5)
			var nearest := INF
			for point in clear:
				nearest = minf(nearest, center.distance_squared_to(point))
			var amount := clampf((sqrt(nearest) - _REVEAL) / 4.0, 0.0, 1.0)
			image.set_pixel(x, y, Color(_FOG, 0.93 * amount))
	_fog = ImageTexture.create_from_image(image)
	queue_redraw()


func get_place_position(place_id: String) -> Vector2:
	for place in places:
		if place.id == place_id:
			return _to_screen(place.at)
	return Vector2.ZERO


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var best := ""
		var nearest := _scale() * 4.0
		for place in places:
			var distance := _to_screen(place.at).distance_to(event.position)
			if distance < nearest:
				nearest = distance
				best = place.id
		if not best.is_empty():
			accept_event()
			place_clicked.emit(best)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), _PAPER)
	_draw_paper_grain()
	for feature: Dictionary in features:
		_draw_feature(feature)
	for road in roads:
		_draw_road(road)
	_draw_fog()
	for place in places:
		_draw_place(place)
	draw_rect(Rect2(Vector2.ZERO, size), _PAPER_DARK, false, 6.0)
	draw_rect(Rect2(Vector2(5, 5), size - Vector2(10, 10)), _INK, false, 1.5)
	_draw_compass(Vector2(size.x - 40.0, 44.0))


func _scale() -> float:
	return size.x / CampaignSchema.REGION_SIZE.x


func _to_screen(point: Array) -> Vector2:
	return (Vector2(point[0], point[1]) + Vector2(0.5, 0.5)) * _scale()


func _draw_paper_grain() -> void:
	var step := 9.0
	for y in range(0, int(size.y / step) + 1):
		for x in range(0, int(size.x / step) + 1):
			var noise := _hash(x, y)
			if noise % 7 == 0:
				var spot := Vector2(x, y) * step + Vector2(noise % 5, noise % 3)
				draw_circle(spot, 1.0 + noise % 2, Color(_PAPER_DARK, 0.25))


func _draw_feature(feature: Dictionary) -> void:
	var points := PackedVector2Array()
	for point: Array in feature.points:
		points.append(_to_screen(point))
	var unit := _scale()
	match feature.kind:
		"forest":
			_fill(points, Color(_FOREST, 0.35))
			for spot in _list_inside(feature.points, 3):
				_draw_tree(spot, unit * 1.3)
		"lake":
			_fill(points, _WATER)
			if points.size() > 2:
				var closed := points.duplicate()
				closed.append(points[0])
				draw_polyline(closed, _WATER_DARK, 2.0, true)
		"marsh":
			_fill(points, Color(_MARSH, 0.45))
			for spot in _list_inside(feature.points, 3):
				for blade in 3:
					var base := spot + Vector2((blade - 1) * unit * 0.4, 0)
					draw_line(base, base + Vector2((blade - 1) * 2.0, -unit * 0.9), _FOREST_DARK, 1.5)
		"fields":
			_fill(points, Color(_FIELDS, 0.55))
			for spot in _list_inside(feature.points, 2):
				draw_line(spot - Vector2(unit * 0.8, 0), spot + Vector2(unit * 0.8, 0), Color(_ROAD, 0.4), 1.0)
		"river":
			if points.size() > 1:
				draw_polyline(points, _WATER_DARK, unit * 0.9, true)
				draw_polyline(points, _WATER, unit * 0.55, true)
		"mountains":
			for point in points:
				_draw_mountain(point, unit * 2.2)
		"hills":
			for point in points:
				draw_arc(point, unit * 1.4, PI * 1.1, PI * 1.9, 10, Color(_FOREST_DARK, 0.8), 2.0, true)
	if not feature.name.is_empty() and not points.is_empty():
		var center := Vector2.ZERO
		for point in points:
			center += point
		center /= points.size()
		_draw_text(feature.name, center + Vector2(0, unit * 2.6), 14, Color(_INK, 0.7), true)


func _fill(points: PackedVector2Array, color: Color) -> void:
	if points.size() >= 3 and not Geometry2D.triangulate_polygon(points).is_empty():
		draw_colored_polygon(points, color)


## Pontos, de `step` em `step` quadrinhos, dentro de uma área.
func _list_inside(area: Array, step: int) -> Array[Vector2]:
	var polygon := PackedVector2Array()
	for point: Array in area:
		polygon.append(Vector2(point[0], point[1]))
	var spots: Array[Vector2] = []
	if polygon.size() < 3:
		return spots
	var bounds := Rect2(polygon[0], Vector2.ZERO)
	for point in polygon:
		bounds = bounds.expand(point)
	for y in range(int(bounds.position.y), int(bounds.end.y) + 1, step):
		for x in range(int(bounds.position.x), int(bounds.end.x) + 1, step):
			var jitter := Vector2(_hash(x, y) % 3 - 1, _hash(y, x) % 3 - 1) * 0.5
			var spot := Vector2(x, y) + Vector2(0.5, 0.5) + jitter + Vector2((y / step % 2) * step * 0.5, 0)
			if Geometry2D.is_point_in_polygon(spot, polygon):
				spots.append(spot * _scale())
	return spots


func _draw_tree(base: Vector2, height: float) -> void:
	var crown := PackedVector2Array([
		base + Vector2(0, -height), base + Vector2(height * 0.45, -height * 0.15),
		base + Vector2(-height * 0.45, -height * 0.15),
	])
	draw_line(base, base + Vector2(0, -height * 0.2), _INK, 1.5)
	draw_colored_polygon(crown, _FOREST)
	crown.append(crown[0])
	draw_polyline(crown, _FOREST_DARK, 1.2, true)


func _draw_mountain(base: Vector2, width: float) -> void:
	var peak := base + Vector2(0, -width * 0.8)
	var shape := PackedVector2Array([
		base + Vector2(-width * 0.6, 0), peak, base + Vector2(width * 0.6, 0)
	])
	draw_colored_polygon(shape, _MOUNTAIN)
	draw_colored_polygon(PackedVector2Array([
		peak, peak + Vector2(width * 0.18, width * 0.24), peak + Vector2(-width * 0.18, width * 0.24)
	]), Color(0.95, 0.94, 0.9))
	shape.append(shape[0])
	draw_polyline(shape, _INK, 1.5, true)
	draw_line(peak, base + Vector2(width * 0.15, 0), Color(_INK, 0.4), 1.0)


func _draw_road(road: Dictionary) -> void:
	var points: PackedVector2Array = road.line
	for index in points.size() - 1:
		var from := points[index]
		var to := points[index + 1]
		var length := from.distance_to(to)
		var dash := 8.0
		var count := int(length / dash)
		for step in range(0, count, 2):
			var start := from.lerp(to, step / float(maxi(count, 1)))
			var finish := from.lerp(to, minf((step + 1) / float(maxi(count, 1)), 1.0))
			draw_line(start, finish, _ROAD, 3.0, true)


func _draw_fog() -> void:
	if _fog == null:
		return
	draw_texture_rect(_fog, Rect2(Vector2.ZERO, size), false)
	var unit := _scale()
	var grid := CampaignSchema.REGION_SIZE
	var image := _fog.get_image()
	for y in range(1, grid.y, 3):
		for x in range(1, grid.x, 3):
			if image.get_pixel(x, y).a > 0.9 and _hash(x, y) % 4 == 0:
				var swirl := (Vector2(x, y) + Vector2(0.5, 0.5)) * unit
				draw_arc(swirl, unit * 0.9, 0.0, PI * 1.3, 8, Color(_PAPER_DARK, 0.55), 1.0)


func _draw_place(place: Dictionary) -> void:
	var center := _to_screen(place.at)
	var unit := _scale()
	var is_visited := visited.has(place.id)
	var alpha := 1.0 if is_visited else 0.6
	if place.id == selected:
		var pulse := 1.0 + sin(_time * 4.0) * 0.12
		draw_circle(center, unit * _PLACE_RADIUS * 1.5 * pulse, Color(_SELECTED, 0.35))
		draw_arc(center, unit * _PLACE_RADIUS * 1.5 * pulse, 0, TAU, 32, _SELECTED, 2.5, true)
	_draw_icon(place.kind, center, unit * _PLACE_RADIUS, alpha)
	if place.id == current:
		var flag := center + Vector2(unit * 1.6, -unit * 2.4)
		draw_line(flag, flag + Vector2(0, unit * 2.4), _INK, 2.0)
		draw_colored_polygon(PackedVector2Array([
			flag, flag + Vector2(unit * 1.6, unit * 0.45), flag + Vector2(0, unit * 0.9)
		]), _HERE)
	if marked.has(place.id):
		var mark := center + Vector2(-unit * 1.8, -unit * 2.6) + Vector2(0, sin(_time * 3.0) * 2.0)
		draw_colored_polygon(PackedVector2Array([
			mark + Vector2(0, -unit * 0.9), mark + Vector2(unit * 0.7, 0),
			mark + Vector2(0, unit * 0.9), mark + Vector2(-unit * 0.7, 0),
		]), _QUEST)
		_draw_text("!", mark + Vector2(0, unit * 0.45), 14, _INK, false)
	_draw_text(place.name, center + Vector2(0, unit * 3.6), 15, Color(_INK, maxf(alpha, 0.8)), true)


## Um desenho pequeno de cada tipo de lugar, em tinta, dentro de um círculo de raio `radius`.
func _draw_icon(kind: String, center: Vector2, radius: float, alpha: float) -> void:
	var ink := Color(_INK, alpha)
	var roof := Color(0.7, 0.3, 0.22, alpha)
	var wall := Color(0.93, 0.88, 0.76, alpha)
	var unit := radius / 2.2
	draw_circle(center, radius, Color(_PAPER, 0.75 * alpha))
	match kind:
		"village", "town", "farm":
			var count := 3 if kind == "town" else (1 if kind == "farm" else 2)
			for index in count:
				var base := center + Vector2((index - (count - 1) / 2.0) * unit * 1.5, unit * 0.9)
				_draw_house(base, unit, wall, roof, ink)
			if kind == "farm":
				for row in 3:
					var y := center.y + unit * (0.2 + row * 0.35)
					draw_line(Vector2(center.x + unit * 0.9, y), Vector2(center.x + unit * 2.0, y), ink, 1.0)
		"forest":
			for index in 3:
				_draw_tree(center + Vector2((index - 1) * unit * 0.9, unit * (1.0 - absf(index - 1) * 0.3)), unit * 2.0)
		"cave", "mine":
			draw_colored_polygon(PackedVector2Array([
				center + Vector2(-unit * 1.8, unit), center + Vector2(-unit * 0.6, -unit * 1.4),
				center + Vector2(unit * 0.8, -unit * 1.2), center + Vector2(unit * 1.8, unit),
			]), Color(_MOUNTAIN, alpha))
			draw_circle(center + Vector2(0, unit * 0.6), unit * 0.75, Color(0.1, 0.08, 0.07, alpha))
			if kind == "mine":
				draw_line(center + Vector2(-unit, -unit * 0.2), center + Vector2(unit, -unit * 0.2), Color(0.55, 0.36, 0.2, alpha), 2.5)
		"ruin":
			for index in 3:
				var height := unit * (1.6 - index * 0.45)
				var x := center.x + (index - 1) * unit * 0.9
				draw_rect(Rect2(x - unit * 0.25, center.y + unit - height, unit * 0.5, height), Color(_MOUNTAIN, alpha))
			draw_line(center + Vector2(-unit * 1.4, unit), center + Vector2(unit * 1.4, unit), ink, 1.5)
		"tower":
			draw_rect(Rect2(center + Vector2(-unit * 0.5, -unit * 0.9), Vector2(unit, unit * 2.0)), wall)
			draw_colored_polygon(PackedVector2Array([
				center + Vector2(-unit * 0.8, -unit * 0.9), center + Vector2(0, -unit * 2.0),
				center + Vector2(unit * 0.8, -unit * 0.9),
			]), roof)
			draw_rect(Rect2(center + Vector2(-unit * 0.5, -unit * 0.9), Vector2(unit, unit * 2.0)), ink, false, 1.2)
		"camp":
			draw_colored_polygon(PackedVector2Array([
				center + Vector2(-unit * 1.3, unit), center + Vector2(0, -unit * 1.2),
				center + Vector2(unit * 1.3, unit),
			]), Color(0.86, 0.8, 0.62, alpha))
			draw_line(center + Vector2(0, -unit * 1.2), center + Vector2(0, unit), ink, 1.2)
			draw_circle(center + Vector2(unit * 1.6, unit * 0.8), unit * 0.35, Color(0.95, 0.5, 0.15, alpha))
		"castle":
			var body := Rect2(center + Vector2(-unit * 1.5, -unit * 0.4), Vector2(unit * 3.0, unit * 1.5))
			draw_rect(body, wall)
			for index in 4:
				draw_rect(Rect2(body.position + Vector2(index * unit * 0.8, -unit * 0.4), Vector2(unit * 0.5, unit * 0.4)), wall)
			draw_rect(Rect2(center + Vector2(-unit * 0.3, unit * 0.4), Vector2(unit * 0.6, unit * 0.7)), ink)
			draw_rect(body, ink, false, 1.2)
		"shrine":
			draw_colored_polygon(PackedVector2Array([
				center + Vector2(-unit * 1.4, -unit * 0.4), center + Vector2(0, -unit * 1.4),
				center + Vector2(unit * 1.4, -unit * 0.4),
			]), wall)
			for index in 3:
				var x := center.x + (index - 1) * unit
				draw_line(Vector2(x, center.y - unit * 0.4), Vector2(x, center.y + unit), ink, 2.0)
			draw_line(center + Vector2(-unit * 1.4, unit), center + Vector2(unit * 1.4, unit), ink, 2.0)
		_:
			draw_colored_polygon(PackedVector2Array([
				center + Vector2(-unit * 0.6, unit), center + Vector2(-unit * 0.4, -unit * 1.3),
				center + Vector2(unit * 0.5, -unit * 1.1), center + Vector2(unit * 0.6, unit),
			]), Color(_MOUNTAIN, alpha))
	draw_arc(center, radius, 0, TAU, 28, ink, 1.5, true)


func _draw_house(base: Vector2, unit: float, wall: Color, roof: Color, ink: Color) -> void:
	var body := Rect2(base + Vector2(-unit * 0.55, -unit * 0.9), Vector2(unit * 1.1, unit * 0.9))
	draw_rect(body, wall)
	draw_colored_polygon(PackedVector2Array([
		body.position + Vector2(-unit * 0.15, 0), body.position + Vector2(unit * 0.55, -unit * 0.75),
		body.position + Vector2(unit * 1.25, 0),
	]), roof)
	draw_rect(body, ink, false, 1.0)


func _draw_compass(center: Vector2) -> void:
	draw_circle(center, 22.0, Color(_PAPER, 0.8))
	draw_arc(center, 22.0, 0, TAU, 24, _INK, 1.5, true)
	draw_colored_polygon(PackedVector2Array([
		center + Vector2(0, -20), center + Vector2(5, 0), center + Vector2(-5, 0)
	]), _HERE)
	draw_colored_polygon(PackedVector2Array([
		center + Vector2(0, 20), center + Vector2(5, 0), center + Vector2(-5, 0)
	]), _INK)
	_draw_text("N", center + Vector2(0, -26), 13, _INK, false)


func _draw_text(text: String, at: Vector2, font_size: int, color: Color, has_outline: bool) -> void:
	var font := get_theme_default_font()
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, -1, font_size).x
	var origin := at - Vector2(width / 2.0, 0)
	if has_outline:
		draw_string_outline(font, origin, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 4, Color(_PAPER, 0.85))
	draw_string(font, origin, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)


static func _hash(x: int, y: int) -> int:
	return absi((x * 73856093) ^ (y * 19349663)) % 1009
