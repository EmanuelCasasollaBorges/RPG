class_name MapLayouts
## Lê e confere os mapas que vêm na pasta da campanha, descritos em `MapLayoutSchema`.
##
## Tudo é conferido antes de a aventura começar: a grade, as letras, os objetos do cenário e se cada
## entrada e cada ponto ficam em casas onde se anda.


## O mapa pronto, ou `null` com os problemas em `problems`.
static func read(directory: String, path: String, problems: Array[String]) -> Variant:
	var extensions: Array[String] = ["json"]
	var path_problem := ContentFiles.find_path_problem(path, extensions)
	if not path_problem.is_empty():
		problems.append("%s: %s." % [path, path_problem])
		return null
	var data: Variant = JsonFile.read(directory.path_join(path), path, problems)
	if data == null:
		return null
	var reader := SchemaReader.new()
	var layout: Variant = reader.read(data, MapLayoutSchema.LAYOUT, path)
	if not reader.problems.is_empty():
		problems.append_array(reader.problems)
		return null
	var found := find_problems(layout, path)
	if not found.is_empty():
		problems.append_array(found)
		return null
	return layout


## O que impede o mapa de ser montado.
static func find_problems(layout: Dictionary, path: String) -> Array[String]:
	var problems: Array[String] = []
	var size := MapLayoutSchema.get_size(layout)
	if size.x < MapLayoutSchema.MIN_SIZE:
		problems.append("%s > rows: cada linha precisa de ao menos %d casas." % [path, MapLayoutSchema.MIN_SIZE])
	var style_terrains: Array = MapLayoutSchema.TERRAINS[layout.style]
	for letter: String in layout.legend:
		if letter.length() != 1:
			problems.append("%s > legend: '%s' deve ser uma letra só." % [path, letter])
		if layout.legend[letter] not in style_terrains:
			problems.append("%s > legend > %s: '%s' não existe no estilo '%s'." % [
				path, letter, layout.legend[letter], layout.style
			])
	var legend := MapLayoutSchema.get_legend(layout)
	for y: int in layout.rows.size():
		var row: String = layout.rows[y]
		if row.length() != size.x:
			problems.append("%s > rows[%d]: tem %d casas; a primeira linha tem %d." % [
				path, y, row.length(), size.x
			])
			continue
		for x: int in row.length():
			if not legend.has(row[x]):
				problems.append("%s > rows[%d]: a letra '%s' não está na legenda." % [path, y, row[x]])
				break
	if not problems.is_empty():
		return problems

	if layout.entries.size() > MapLayoutSchema.MAX_ENTRIES:
		problems.append("%s > entries: no máximo %d." % [path, MapLayoutSchema.MAX_ENTRIES])
	if layout.spots.size() > MapLayoutSchema.MAX_SPOTS:
		problems.append("%s > spots: no máximo %d." % [path, MapLayoutSchema.MAX_SPOTS])
	var tile := MapLayoutSchema.TILE_SIZES[layout.style]
	for entry: String in layout.entries:
		var entry_path := "%s > entries > %s" % [path, entry]
		var definition: Dictionary = layout.entries[entry]
		_check_name(entry, "%s > entries" % path, problems)
		_check_walkable(layout, legend, definition.at, entry_path, problems)
		var center := (Vector2(definition.at[0], definition.at[1]) + Vector2(0.5, 0.5)) * tile
		for offset in MapLayoutSchema.get_entry_offsets(layout.style, definition.spread):
			var cell := Vector2i(((center + offset) / tile).floor())
			if MapLayoutSchema.is_blocking(MapLayoutSchema.get_terrain(layout, legend, cell), layout.style):
				problems.append("%s: algum jogador surgiria na casa [%d, %d], onde não se anda; mude 'spread' ou a casa." % [
					entry_path, cell.x, cell.y
				])
				break
	for spot: String in layout.spots:
		_check_name(spot, "%s > spots" % path, problems)
		_check_inside(layout, layout.spots[spot], "%s > spots > %s" % [path, spot], problems)
	for index: int in layout.props.size():
		var prop: Dictionary = layout.props[index]
		var prop_path := "%s > props[%d]" % [path, index]
		_check_inside(layout, prop.at, prop_path, problems)
		if Campaign.get_prop_path(prop.prop).is_empty():
			problems.append("%s: não existe o objeto de cenário '%s'." % [prop_path, prop.prop])
	for index: int in layout.sounds.size():
		_check_inside(layout, layout.sounds[index].at, "%s > sounds[%d]" % [path, index], problems)
	if layout.mist and layout.style != "outdoor":
		problems.append("%s > mist: só vale ao ar livre." % path)
	if layout.dark and layout.style != "interior":
		problems.append("%s > dark: só vale em interiores; cavernas já são escuras." % path)
	return problems


## Nomes das entradas e dos pontos, como `./Entries/start`, igual aos nós de um cenário do jogo.
static func list_nodes(layout: Dictionary) -> Dictionary[String, bool]:
	var nodes: Dictionary[String, bool] = {}
	for entry: String in layout.entries:
		nodes["./Entries/%s" % entry] = true
	for spot: String in layout.spots:
		nodes["./Spots/%s" % spot] = true
	return nodes


static func _check_name(name: String, path: String, problems: Array[String]) -> void:
	if RegEx.create_from_string("^[a-z][a-z0-9_]*\\z").search(name) == null:
		problems.append("%s: '%s' deve ter só letras minúsculas sem acento, números e _." % [path, name])


static func _check_inside(layout: Dictionary, cell: Array, path: String, problems: Array[String]) -> bool:
	var size := MapLayoutSchema.get_size(layout)
	if cell[0] >= size.x or cell[1] >= size.y:
		problems.append("%s: a casa [%d, %d] fica fora do mapa, que tem %d por %d." % [
			path, cell[0], cell[1], size.x, size.y
		])
		return false
	return true


static func _check_walkable(
	layout: Dictionary, legend: Dictionary, cell: Array, path: String, problems: Array[String]
) -> void:
	if not _check_inside(layout, cell, path, problems):
		return
	var terrain := MapLayoutSchema.get_terrain(layout, legend, Vector2i(cell[0], cell[1]))
	if MapLayoutSchema.is_blocking(terrain, layout.style):
		problems.append("%s: a casa [%d, %d] é '%s', onde não se anda." % [path, cell[0], cell[1], terrain])
