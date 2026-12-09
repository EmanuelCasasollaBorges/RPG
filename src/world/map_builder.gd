class_name MapBuilder
## Monta um mapa a partir de um texto da campanha (`MapLayoutSchema`), com as mesmas camadas dos
## cenários do jogo: chão, colisões, objetos ordenados pela altura, sombras, luz, entradas e pontos.
##
## O resultado é um `GameMap` como os outros. A luta, a luz, os passos e a câmera não sabem de onde
## ele veio. A mesma grade gera sempre o mesmo mapa: o acaso das plantas e dos tons do chão vem da
## posição de cada casa e da semente do mapa.

const _VILLAGE_TILES := preload("res://src/world/tilesets/village_tileset.tres")
const _INTERIOR_TILES := preload("res://src/world/tilesets/interior_tileset.tres")
const _WATER_SHADER := preload("res://src/world/effects/water.gdshader")
const _CLOUDS_SHADER := preload("res://src/world/effects/clouds.gdshader")
const _MIST_SHADER := preload("res://src/world/effects/mist.gdshader")
const _SWAY := preload("res://src/world/effects/sway.tres")

# Fontes da folha de terreno de fora.
const _GROUND := 0
const _CLIFFS := 1
const _FOAM := 2
const _CLIFF_SHADOW := 3
const _BRIDGE := 4
const _COLLISION := 5
const _GRASS := Vector2i(0, 0)
const _SAND := Vector2i(5, 0)
## O meio da areia, tingido, faz o chão de pedra das cavernas.
const _CAVE_FLOOR := Vector2i(6, 1)
const _PATH_COLOR := Color(0.83, 0.72, 0.68)
const _CAVE_FLOOR_COLOR := Color(0.7, 0.62, 0.66)
const _RUBBLE_COLOR := Color(0.58, 0.52, 0.54)
const _CAVE_WALL_COLOR := Color(0.8, 0.74, 0.8)
const _DEAD_TREE_COLOR := Color(0.55, 0.47, 0.42)
const _TINTS: Dictionary[String, Color] = {
	"none": Color.WHITE,
	"autumn": Color(1.0, 0.86, 0.62),
	"moor": Color(0.74, 0.8, 0.7),
	"ash": Color(0.7, 0.66, 0.64),
	"dusk": Color(0.86, 0.8, 0.92),
	"crypt": Color(0.66, 0.68, 0.78),
	"frost": Color(0.86, 0.94, 1.0),
}

# Peças da folha de dentro de casa, de 32 pixels.
const _FLOOR_COLUMNS: Dictionary[String, int] = {"wood": 1, "stone": 3, "dirt": 4}
const _PLASTER_COLUMN := 5
const _STONE_WALL_COLUMN := 8
const _SOLID := Vector2i(5, 6)

const _PLANT_TEXTURES: Dictionary[String, String] = {
	"grass_small": "res://assets/world/grass_small.png",
	"grass_large": "res://assets/world/grass_large.png",
	"bush_small": "res://assets/world/bush_small.png",
	"bush": "res://assets/world/bush.png",
	"mushroom_small": "res://assets/world/mushroom_small.png",
	"mushroom": "res://assets/world/mushroom.png",
	"stone_small": "res://assets/world/stone_small.png",
	"pumpkin_small": "res://assets/world/pumpkin_small.png",
}
const _SWAYING: Array[String] = ["grass_small", "grass_large", "bush_small", "bush"]
## Objetos chatos, como tapetes, ou presos na parede, como tochas: ficam sempre embaixo de quem passa.
const _FLAT_PROPS: Array[String] = [
	"rug_blue", "rug_green", "rug_red", "doormat", "window", "painting", "wall_hammers", "wall_tools",
	"torch", "pans",
]
const _DEFAULT_PLANTS: Array[String] = [
	"grass_small", "grass_small", "grass_large", "bush_small", "mushroom_small", "stone_small"
]
## Objetos que uma letra da grade põe na casa.
const _TERRAIN_PROPS: Dictionary[String, String] = {
	"tree": "tree", "dead_tree": "tree", "stone": "stone", "rock": "", "fence": "fence_post",
	"mushrooms": "cave_mushrooms",
}

var _layout: Dictionary
var _legend: Dictionary
var _size: Vector2i
var _tile: int
var _seed: int


## Mapa pronto do mapa da campanha, seja ele um cenário do jogo ou um texto da pasta dela.
static func create_map(campaign: Campaign, map_id: String) -> GameMap:
	var layout: Variant = campaign.get_layout(map_id)
	if layout == null:
		var path := Campaign.get_scene_path(campaign.maps[map_id].scene)
		return (load(path) as PackedScene).instantiate()
	var map := MapBuilder.new().build(layout)
	map.name = map_id.to_pascal_case()
	return map


func build(layout: Dictionary) -> GameMap:
	_layout = layout
	_legend = MapLayoutSchema.get_legend(layout)
	_size = MapLayoutSchema.get_size(layout)
	_tile = MapLayoutSchema.TILE_SIZES[layout.style]
	_seed = layout.scatter.seed if layout.scatter != null else 1

	var map := GameMap.new()
	map.y_sort_enabled = true
	var ground := _add_layer(map, "Ground", layout.style == "interior")
	ground.z_index = -2
	var obstacles := _add_layer(map, "Obstacles", layout.style == "interior")
	obstacles.visible = false
	var shadows := CastShadows.new()
	shadows.name = "CastShadows"
	shadows.z_index = -1
	var decor := Node2D.new()
	decor.name = "Decor"
	decor.z_index = -1
	var props := _add_node(map, "Props")
	props.y_sort_enabled = true

	match layout.style:
		"outdoor":
			_build_outdoor(map, ground, obstacles, props)
		"cave":
			_build_cave(map, ground, obstacles, props)
		"interior":
			_build_interior(ground, obstacles)
	map.add_child(decor)
	map.add_child(shadows)
	map.move_child(shadows, obstacles.get_index() + 1)
	map.move_child(decor, shadows.get_index())
	_close_borders(obstacles, layout.style == "interior")
	_add_props(props, decor)
	if layout.style == "outdoor":
		_scatter_plants(map)
	_add_markers(map)
	_add_sounds(map)
	_add_light(map, shadows)
	_tint(map)
	# O tamanho vem da grade, mesmo que a borda seja água ou nada.
	map.set_meta(&"bounds", Rect2(Vector2.ZERO, Vector2(_size * _tile)))
	return map


# --- Ao ar livre ---

func _build_outdoor(map: GameMap, ground: TileMapLayer, obstacles: TileMapLayer, props: Node2D) -> void:
	ground.set_meta(&"surface", "grass")
	var water := _add_water(map)
	var foam := _add_foam(water)
	var paths := _add_layer(ground, "Paths")
	paths.modulate = _PATH_COLOR
	paths.set_meta(&"surface", "earth")
	var sand := _add_layer(ground, "Sand")
	sand.set_meta(&"surface", "earth")
	var cliff_shadows := _add_layer(ground, "CliffShadows")
	var cliffs := _add_layer(ground, "Cliffs")
	var high_ground := _add_layer(ground, "HighGround")
	high_ground.set_meta(&"surface", "grass")
	var rocks := _add_layer(ground, "Rocks")
	var bridge_shadow := _add_layer(ground, "BridgeShadow")
	bridge_shadow.position = Vector2(0, 10)
	var bridge := _add_layer(ground, "Bridge")
	bridge.set_meta(&"surface", "wood")

	var is_land := func(cell: Vector2i) -> bool:
		return _terrain(cell) not in ["water", "void", "bridge"] or _outside(cell)
	var is_cliff := func(cell: Vector2i) -> bool: return _terrain(cell) == "cliff"
	var is_top := func(cell: Vector2i) -> bool:
		return is_cliff.call(cell) and is_cliff.call(cell + Vector2i.DOWN)
	var is_rock := func(cell: Vector2i) -> bool: return _terrain(cell) == "rock"
	var has_water := false
	for cell in _cells():
		var terrain := _terrain(cell)
		if terrain == "water":
			has_water = true
		if is_land.call(cell):
			ground.set_cell(cell, _GROUND, _GRASS + _blob(cell, is_land))
		match terrain:
			"path":
				paths.set_cell(cell, _GROUND, _SAND + _blob(cell, _is_terrain.bind("path")))
			"sand":
				sand.set_cell(cell, _GROUND, _SAND + _blob(cell, _is_terrain.bind("sand")))
			"cliff":
				cliffs.set_cell(cell, _CLIFFS, _cliff_tile(cell, is_cliff, true))
				if is_top.call(cell):
					high_ground.set_cell(cell, _GROUND, _GRASS + _blob(cell, is_top))
				else:
					cliff_shadows.set_cell(cell, _CLIFF_SHADOW, Vector2i.ZERO)
			"rock":
				rocks.set_cell(cell, _CLIFFS, _cliff_tile(cell, is_rock, false))
			"bridge":
				var left := _terrain(cell + Vector2i.LEFT) == "bridge"
				var right := _terrain(cell + Vector2i.RIGHT) == "bridge"
				bridge.set_cell(cell, _BRIDGE, Vector2i(1 if left and right else (2 if left else 0), 0))
				bridge_shadow.set_cell(cell, _BRIDGE, Vector2i(2, 3))
		# Árvores e pedras têm o próprio corpo; o resto que bloqueia ganha uma casa de colisão.
		if MapLayoutSchema.is_blocking(terrain) and terrain not in ["tree", "dead_tree", "stone"]:
			obstacles.set_cell(cell, _COLLISION, Vector2i.ZERO)
		if is_land.call(cell) and _touches(cell, func(other: Vector2i) -> bool:
				return _terrain(other) == "water" and not _outside(other)):
			foam.set_cell(cell, _FOAM, Vector2i.ZERO)
		_add_terrain_prop(props, cell, terrain)
	if not has_water:
		water.queue_free()
	_add_sky(map)


func _add_water(parent: Node) -> ColorRect:
	var water := ColorRect.new()
	water.name = "Water"
	water.z_index = -3
	water.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var material := ShaderMaterial.new()
	material.shader = _WATER_SHADER
	water.material = material
	water.position = Vector2(-_tile, -_tile)
	water.size = Vector2(_size + Vector2i(2, 2)) * _tile
	parent.add_child(water)
	return water


## A espuma fica embaixo do chão, na beira da água. A água começa uma casa antes do mapa, e a espuma
## volta essa casa para ficar alinhada com o chão.
func _add_foam(water: ColorRect) -> TileMapLayer:
	var foam := _add_layer(water, "Foam")
	foam.position = -water.position
	return foam


func _add_sky(map: GameMap) -> void:
	var noise := FastNoiseLite.new()
	noise.seed = _seed
	noise.frequency = 0.012
	var texture := NoiseTexture2D.new()
	texture.width = 256
	texture.height = 256
	texture.seamless = true
	texture.noise = noise
	var clouds := _cover(map, "Clouds", 10)
	var clouds_material := ShaderMaterial.new()
	clouds_material.shader = _CLOUDS_SHADER
	clouds_material.set_shader_parameter(&"cloud_noise", texture)
	clouds.material = clouds_material
	if _layout.mist:
		var mist := _cover(map, "Mist", 9)
		var mist_material := ShaderMaterial.new()
		mist_material.shader = _MIST_SHADER
		mist_material.set_shader_parameter(&"mist_noise", texture)
		mist.material = mist_material


func _cover(map: GameMap, node_name: String, z: int) -> ColorRect:
	var cover := ColorRect.new()
	cover.name = node_name
	cover.z_index = z
	cover.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cover.position = Vector2(-_tile, -_tile)
	cover.size = Vector2(_size + Vector2i(2, 2)) * _tile
	map.add_child(cover)
	return cover


# --- Cavernas ---

func _build_cave(map: GameMap, ground: TileMapLayer, obstacles: TileMapLayer, props: Node2D) -> void:
	ground.modulate = _CAVE_FLOOR_COLOR
	ground.set_meta(&"surface", "stone")
	var rubble := _add_layer(ground, "Rubble")
	rubble.modulate = _RUBBLE_COLOR
	rubble.set_meta(&"surface", "earth")
	var wall_shadows := _add_layer(ground, "WallShadows")
	var walls := _add_layer(map, "Walls")
	walls.z_index = -2
	walls.modulate = _CAVE_WALL_COLOR
	map.move_child(walls, ground.get_index() + 1)
	var bridge := _add_layer(ground, "Bridge")
	bridge.set_meta(&"surface", "wood")
	var water: ColorRect = null
	var foam: TileMapLayer = null

	var is_wall := func(cell: Vector2i) -> bool: return _terrain(cell) in ["wall", "void"]
	for cell in _cells():
		var terrain := _terrain(cell)
		if terrain == "water":
			if water == null:
				water = _add_water(map)
				water.modulate = Color(0.55, 0.6, 0.7)
				foam = _add_foam(water)
		elif terrain != "void" and terrain != "bridge":
			ground.set_cell(cell, _GROUND, _CAVE_FLOOR)
		match terrain:
			"rubble":
				rubble.set_cell(cell, _GROUND, _SAND + _blob(cell, _is_terrain.bind("rubble")))
			"wall", "void":
				# O vazio de uma caverna é rocha maciça, como o meio de uma parede.
				var tile := _cliff_tile(cell, is_wall, false)
				walls.set_cell(cell, _CLIFFS, tile)
				if tile.y == 3:
					wall_shadows.set_cell(cell, _CLIFF_SHADOW, Vector2i.ZERO)
			"bridge":
				var left := _terrain(cell + Vector2i.LEFT) == "bridge"
				var right := _terrain(cell + Vector2i.RIGHT) == "bridge"
				bridge.set_cell(cell, _BRIDGE, Vector2i(1 if left and right else (2 if left else 0), 0))
		if terrain in ["wall", "void", "water"]:
			obstacles.set_cell(cell, _COLLISION, Vector2i.ZERO)
		_add_terrain_prop(props, cell, terrain)
	if foam != null:
		for cell in _cells():
			if _terrain(cell) not in ["water", "void", "wall", "bridge"] and _touches(cell, _is_terrain.bind("water")):
				foam.set_cell(cell, _FOAM, Vector2i.ZERO)


# --- Interiores ---

func _build_interior(ground: TileMapLayer, obstacles: TileMapLayer) -> void:
	var walls := _add_layer(ground, "Walls", true)
	var borders := _add_layer(ground, "Borders", true)
	var stone := _add_layer(ground, "StoneFloor", true)
	stone.set_meta(&"surface", "stone")
	var dirt := _add_layer(ground, "DirtFloor", true)
	dirt.set_meta(&"surface", "earth")
	ground.set_meta(&"surface", "wood")
	var is_floor := func(cell: Vector2i) -> bool: return _terrain(cell) in _FLOOR_COLUMNS
	var is_stone_walls: bool = _layout.walls == "stone"
	for cell in _cells():
		var terrain := _terrain(cell)
		if is_floor.call(cell):
			ground.set_cell(cell, 0, Vector2i(_FLOOR_COLUMNS.wood, _hash(cell) % 3))
			if terrain != "wood":
				var layer: TileMapLayer = stone if terrain == "stone" else dirt
				layer.set_cell(cell, 0, Vector2i(_FLOOR_COLUMNS[terrain], _hash(cell) % 3))
			_add_border(borders, cell, is_floor)
			continue
		obstacles.set_cell(cell, 0, _SOLID)
		var height := _height_above_floor(cell)
		if terrain != "wall" or height < 0:
			continue
		var is_face := func(other: Vector2i) -> bool:
			return _terrain(other) == "wall" and _height_above_floor(other) == height
		var left: bool = is_face.call(cell + Vector2i.LEFT)
		var right: bool = is_face.call(cell + Vector2i.RIGHT)
		var column := 1 if left and right else (2 if left else (0 if right else 1))
		if is_stone_walls:
			walls.set_cell(cell, 0, Vector2i(_STONE_WALL_COLUMN + column, [2, 1, 0][height]))
		else:
			walls.set_cell(cell, 0, Vector2i(_PLASTER_COLUMN + column, [3, 1, 0][height]))


## Quantas casas de parede há entre esta e o chão logo abaixo, de 0 a 2, ou -1 se ela não faz parte
## da face de uma parede.
func _height_above_floor(cell: Vector2i) -> int:
	for height in 3:
		var below := cell + Vector2i(0, height + 1)
		if _terrain(below) in _FLOOR_COLUMNS:
			return height
		if _terrain(below) != "wall":
			return -1
	return -1


func _add_border(borders: TileMapLayer, cell: Vector2i, is_floor: Callable) -> void:
	var left: bool = not is_floor.call(cell + Vector2i.LEFT)
	var right: bool = not is_floor.call(cell + Vector2i.RIGHT)
	var bottom: bool = not is_floor.call(cell + Vector2i.DOWN)
	var top: bool = not is_floor.call(cell + Vector2i.UP) and _height_above_floor(cell + Vector2i.UP) != 0
	var column := 0 if left else (2 if right else 1)
	if bottom:
		borders.set_cell(cell, 0, Vector2i(column, 6))
	elif top:
		borders.set_cell(cell, 0, Vector2i(column, 4))
	elif left or right:
		borders.set_cell(cell, 0, Vector2i(column, 5))


# --- Peças comuns ---

## Uma peça da folha de 4 por 4 da grama ou da areia, pelos vizinhos do mesmo terreno: as bordas
## aparecem onde ele acaba.
func _blob(cell: Vector2i, is_same: Callable) -> Vector2i:
	var up: bool = is_same.call(cell + Vector2i.UP)
	var down: bool = is_same.call(cell + Vector2i.DOWN)
	var left: bool = is_same.call(cell + Vector2i.LEFT)
	var right: bool = is_same.call(cell + Vector2i.RIGHT)
	var column := 1 if left and right else (0 if right else (2 if left else 3))
	var row := 1 if up and down else (0 if down else (2 if up else 3))
	return Vector2i(column, row)


## Peça dos penhascos e das paredes de pedra. A face fica na última casa de baixo do bloco, e a
## borda de cima aparece onde o bloco acaba. Os penhascos têm grama em cima, desenhada à parte.
func _cliff_tile(cell: Vector2i, is_same: Callable, has_top: bool) -> Vector2i:
	var up: bool = is_same.call(cell + Vector2i.UP) or _outside(cell + Vector2i.UP)
	var down: bool = is_same.call(cell + Vector2i.DOWN) or _outside(cell + Vector2i.DOWN)
	var two_down: bool = is_same.call(cell + Vector2i(0, 2)) or _outside(cell + Vector2i(0, 2))
	var left: bool = is_same.call(cell + Vector2i.LEFT) or _outside(cell + Vector2i.LEFT)
	var right: bool = is_same.call(cell + Vector2i.RIGHT) or _outside(cell + Vector2i.RIGHT)
	var column := 1 if left and right else (0 if right else (2 if left else 3))
	var row := 1
	if not down:
		row = 3
	elif not two_down:
		row = 2
	elif not up and not has_top:
		row = 0
	return Vector2i(column, row)


func _add_terrain_prop(props: Node2D, cell: Vector2i, terrain: String) -> void:
	var prop: String = _TERRAIN_PROPS.get(terrain, "")
	if prop.is_empty():
		return
	var node := _instance_prop(prop)
	var jitter := Vector2(_hash(cell) % 17 - 8, _hash(cell + Vector2i(7, 3)) % 11 - 5)
	if terrain in ["tree", "dead_tree"]:
		node.position = _cell_center(cell) + Vector2(0, _tile * 0.3) + jitter
	else:
		node.position = _cell_center(cell) + Vector2(0, _tile * 0.25) + jitter * 0.5
	node.set_meta(&"terrain", terrain)
	if terrain == "dead_tree":
		node.modulate = _DEAD_TREE_COLOR
		if node is AnimatedSprite2D:
			(node as AnimatedSprite2D).speed_scale = 0.0
	props.add_child(node)


func _add_props(props: Node2D, decor: Node2D) -> void:
	for prop: Dictionary in _layout.props:
		var node := _instance_prop(prop.prop)
		node.position = _cell_center(Vector2i(prop.at[0], prop.at[1])) + Vector2(prop.offset[0], prop.offset[1])
		if prop.flip and node is Sprite2D:
			(node as Sprite2D).flip_h = true
		elif prop.flip and node is AnimatedSprite2D:
			(node as AnimatedSprite2D).flip_h = true
		(decor if prop.prop in _FLAT_PROPS else props).add_child(node)


func _instance_prop(prop: String) -> Node2D:
	return (load(Campaign.get_prop_path(prop)) as PackedScene).instantiate()


func _scatter_plants(map: GameMap) -> void:
	var plants := _add_node(map, "Plants")
	plants.y_sort_enabled = true
	if _layout.scatter == null:
		return
	var kinds: Array = _layout.scatter.plants if not _layout.scatter.plants.is_empty() else _DEFAULT_PLANTS
	var busy := _busy_cells()
	for cell in _cells():
		if _terrain(cell) != "grass" or busy.has(cell):
			continue
		if _hash(cell) % 100 >= _layout.scatter.density:
			continue
		var kind: String = kinds[_hash(cell + Vector2i(13, 29)) % kinds.size()]
		var sprite := Sprite2D.new()
		sprite.texture = load(_PLANT_TEXTURES[kind])
		sprite.centered = false
		var size := sprite.texture.get_size()
		sprite.offset = Vector2(-size.x / 2.0, -size.y * 0.75)
		if kind in _SWAYING:
			sprite.material = _SWAY
		var jitter := Vector2(_hash(cell + Vector2i(5, 1)) % 41 - 20, _hash(cell + Vector2i(2, 9)) % 31 - 15)
		sprite.position = _cell_center(cell) + jitter
		sprite.flip_h = _hash(cell + Vector2i(1, 1)) % 2 == 0
		plants.add_child(sprite)


## Casas onde nada nasce sozinho: perto de entradas, pontos e objetos, para não esconder o que importa.
func _busy_cells() -> Dictionary[Vector2i, bool]:
	var busy: Dictionary[Vector2i, bool] = {}
	var points: Array[Vector2i] = []
	for entry: String in _layout.entries:
		points.append(Vector2i(_layout.entries[entry].at[0], _layout.entries[entry].at[1]))
	for spot: String in _layout.spots:
		points.append(Vector2i(_layout.spots[spot][0], _layout.spots[spot][1]))
	for prop: Dictionary in _layout.props:
		points.append(Vector2i(prop.at[0], prop.at[1]))
	for point in points:
		for y in range(-1, 2):
			for x in range(-1, 2):
				busy[point + Vector2i(x, y)] = true
	return busy


func _add_markers(map: GameMap) -> void:
	var entries := _add_node(map, "Entries")
	for entry: String in _layout.entries:
		var group := _add_node(entries, entry)
		var definition: Dictionary = _layout.entries[entry]
		var center := _cell_center(Vector2i(definition.at[0], definition.at[1]))
		var offsets := MapLayoutSchema.get_entry_offsets(_layout.style, definition.spread)
		for index in 4:
			var marker := Marker2D.new()
			marker.name = "Player%d" % (index + 1)
			marker.position = center + offsets[index]
			group.add_child(marker)
	var spots := _add_node(map, "Spots")
	for spot: String in _layout.spots:
		var marker := Marker2D.new()
		marker.name = spot
		marker.position = _cell_center(Vector2i(_layout.spots[spot][0], _layout.spots[spot][1]))
		spots.add_child(marker)


func _add_sounds(map: GameMap) -> void:
	if _layout.sounds.is_empty():
		return
	var sounds := _add_node(map, "Sounds")
	for definition: Dictionary in _layout.sounds:
		var source := SoundSource.new()
		source.sound = definition.sound
		source.reach = definition.reach
		source.position = _cell_center(Vector2i(definition.at[0], definition.at[1]))
		sounds.add_child(source)


func _add_light(map: GameMap, shadows: CastShadows) -> void:
	var light := MapLight.new()
	light.name = "Light"
	light.cast_shadows = shadows
	match _layout.style:
		"outdoor":
			light.ambience = MapLight.Ambience.DAY
			light.clouds = map.get_node_or_null("Clouds")
		"cave":
			light.ambience = MapLight.Ambience.CAVE
		"interior":
			light.ambience = MapLight.Ambience.CAVE if _layout.dark else MapLight.Ambience.INDOORS
	map.add_child(light)


func _tint(map: GameMap) -> void:
	var color: Color = _TINTS[_layout.tint]
	if color == Color.WHITE:
		return
	for node_name: String in ["Ground", "Walls", "Plants"]:
		var node := map.get_node_or_null(node_name) as CanvasItem
		if node != null:
			node.modulate *= color
	for node: Node in map.get_node("Props").get_children():
		if node.has_meta(&"terrain"):
			(node as CanvasItem).modulate *= color


## Uma volta de colisão em torno da grade, para ninguém sair do mapa andando.
func _close_borders(obstacles: TileMapLayer, is_interior: bool) -> void:
	var source := 0 if is_interior else _COLLISION
	var tile := _SOLID if is_interior else Vector2i.ZERO
	for x in range(-1, _size.x + 1):
		obstacles.set_cell(Vector2i(x, -1), source, tile)
		obstacles.set_cell(Vector2i(x, _size.y), source, tile)
	for y in range(0, _size.y):
		obstacles.set_cell(Vector2i(-1, y), source, tile)
		obstacles.set_cell(Vector2i(_size.x, y), source, tile)


func _add_layer(parent: Node, layer_name: String, is_interior := false) -> TileMapLayer:
	var layer := TileMapLayer.new()
	layer.name = layer_name
	layer.tile_set = _INTERIOR_TILES if is_interior else _VILLAGE_TILES
	parent.add_child(layer)
	return layer


func _add_node(parent: Node, node_name: String) -> Node2D:
	var node := Node2D.new()
	node.name = node_name
	parent.add_child(node)
	return node


func _cells() -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for y in _size.y:
		for x in _size.x:
			cells.append(Vector2i(x, y))
	return cells


func _terrain(cell: Vector2i) -> String:
	return MapLayoutSchema.get_terrain(_layout, _legend, cell)


func _is_terrain(cell: Vector2i, terrain: String) -> bool:
	return _terrain(cell) == terrain


func _outside(cell: Vector2i) -> bool:
	return cell.x < 0 or cell.y < 0 or cell.x >= _size.x or cell.y >= _size.y


## Verdadeiro se alguma das oito casas em volta cumpre a condição.
func _touches(cell: Vector2i, is_wanted: Callable) -> bool:
	for y in range(-1, 2):
		for x in range(-1, 2):
			if (x != 0 or y != 0) and is_wanted.call(cell + Vector2i(x, y)):
				return true
	return false


func _cell_center(cell: Vector2i) -> Vector2:
	return (Vector2(cell) + Vector2(0.5, 0.5)) * _tile


## Número fixo para cada casa e semente, de 0 a 9999.
func _hash(cell: Vector2i) -> int:
	return absi(hash(Vector3i(cell.x, cell.y, _seed))) % 10000
