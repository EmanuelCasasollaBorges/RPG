class_name CharacterStore
## Grava e lê fichas no computador, uma por arquivo.
##
## O nome do arquivo leva a versão do formato. Uma ficha antiga, ao ser gravada, ganha um arquivo
## novo ao lado do original, que nunca é alterado.

## Pasta das fichas. Os testes usam outra para não tocar nos personagens do jogador.
static var directory := "user://characters"

const _CONTINUATION := {
	"required": {"growth": SaveFormat._GROWTH, "magic": SaveFormat._MAGIC},
	"optional": {},
}


## Fichas salvas, em ordem alfabética. Se uma tiver arquivos de várias versões, vale o mais novo que
## puder ser lido. Arquivos inválidos são ignorados, mas mantidos.
static func load_all() -> Array[CharacterSheet]:
	var sheets: Array[CharacterSheet] = []
	if not DirAccess.dir_exists_absolute(directory):
		return sheets
	var newest: Dictionary[String, CharacterSheet] = {}
	var versions: Dictionary[String, int] = {}
	for file_name in DirAccess.get_files_at(directory):
		if file_name.get_extension() != "json":
			continue
		var data := _read_file(directory.path_join(file_name))
		var sheet := _read_sheet(data)
		if sheet == null:
			push_warning("Personagem ignorado, arquivo inválido: %s" % file_name)
		elif data.version > versions.get(sheet.id, 0):
			newest[sheet.id] = sheet
			versions[sheet.id] = int(data.version)
	sheets.assign(newest.values())
	sheets.sort_custom(
		func(a: CharacterSheet, b: CharacterSheet) -> bool:
			return a.character_name.naturalnocasecmp_to(b.character_name) < 0
	)
	return sheets


static func save(sheet: CharacterSheet) -> Error:
	var error := DirAccess.make_dir_recursive_absolute(directory)
	if error != OK:
		return error
	if sheet.id.is_empty():
		sheet.id = _create_id()

	var path := _get_path(sheet.id)
	error = _keep_damaged_file(path)
	if error != OK:
		return error
	# Grava à parte e só então troca, para uma queda no meio não danificar a ficha.
	var temporary_path := path + ".tmp"
	var file := FileAccess.open(temporary_path, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	var data := sheet.to_dict()
	if not sheet.continuation.is_empty():
		data.continuation = sheet.continuation
	file.store_string(JSON.stringify(data, "\t"))
	error = file.get_error()
	file.close()
	if error != OK:
		return error
	return DirAccess.rename_absolute(temporary_path, path)


static func _get_path(id: String) -> String:
	return directory.path_join("%s.v%d.json" % [id, CharacterSheet.FORMAT_VERSION])


## Um arquivo que não pôde ser lido muda de nome, em vez de ser substituído: alguém pode
## recuperá-lo.
static func _keep_damaged_file(path: String) -> Error:
	if not FileAccess.file_exists(path) or _read_sheet(_read_file(path)) != null:
		return OK
	var number := 1
	while FileAccess.file_exists("%s.damaged%d" % [path, number]):
		number += 1
	return DirAccess.rename_absolute(path, "%s.damaged%d" % [path, number])


static func _read_sheet(data: Dictionary) -> CharacterSheet:
	var sheet := CharacterSheet.from_dict(data)
	if sheet == null or not data.has("continuation"):
		return sheet
	var reader := SchemaReader.new()
	var profile: Variant = reader.read(data.continuation, _CONTINUATION, "continuation")
	if not reader.problems.is_empty():
		return null
	sheet.continuation = profile
	sheet.growth.load_dict(profile.growth)
	sheet.hit_points = sheet.get_max_hit_points()
	return sheet


## Conteúdo do arquivo, ou vazio se ele não for um objeto JSON.
static func _read_file(path: String) -> Dictionary:
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK or json.data is not Dictionary:
		return {}
	return json.data


static func _create_id() -> String:
	return "%d-%08x" % [int(Time.get_unix_time_from_system()), randi()]
