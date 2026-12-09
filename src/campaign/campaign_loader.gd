class_name CampaignLoader
extends RefCounted
## Lê uma campanha de uma pasta qualquer, seja do jogo ou do computador do jogador.
##
## A pasta tem um `campaign.json` e uma subpasta por coleção do `CampaignSchema`. Cada
## arquivo dentro delas traz um elemento ou uma lista de elementos.

const _MAIN_FILE := "campaign.json"

## O que impediu a última leitura, pronto para mostrar a quem escreve a campanha.
var problems: Array[String] = []
## O que falta mas não impede de jogar: imagens e gravações.
var notices: Array[String] = []

var _directory: String
## Arquivo de onde veio cada elemento, por `coleção/identificador`.
var _sources: Dictionary[String, String] = {}


## Retorna a campanha, ou `null` se houver qualquer problema.
func load_from(directory: String) -> Campaign:
	_directory = directory
	_sources.clear()
	problems.clear()
	notices.clear()
	if not DirAccess.dir_exists_absolute(directory):
		problems.append("%s: a pasta não existe." % directory)
		return null

	var definition := _read_main_file()
	if not problems.is_empty():
		return null
	for collection in CampaignSchema.COLLECTIONS:
		definition[collection] = _read_collection(collection)
	definition.layouts = _read_layouts(definition.maps)
	# Com dados malformados, conferir as ligações só geraria problemas em cascata.
	if problems.is_empty():
		for narration_id: String in definition.narrations:
			_join_shots(definition.narrations[narration_id])
	if problems.is_empty():
		problems = CampaignValidator.new().find_problems(definition)
	if not problems.is_empty():
		return null
	_find_missing_files(definition, "")
	return Campaign.new(definition, directory)


## Mapas da pasta da campanha, pelo caminho. Cada um é lido uma vez, mesmo que vários mapas o usem.
func _read_layouts(maps: Dictionary) -> Dictionary:
	var layouts := {}
	for map_id: String in maps:
		var path: Variant = maps[map_id].get("layout")
		if path is String and not path.is_empty() and not layouts.has(path):
			var layout: Variant = MapLayouts.read(_directory, path, problems)
			if layout != null:
				layouts[path] = layout
	return layouts


## O texto de uma cena é o das tomadas. Para o resto do jogo, é uma narração como as outras.
func _join_shots(narration: Dictionary) -> void:
	if narration.shots.is_empty():
		return
	var path := "narrations > %s" % narration.id
	if not narration.text.is_empty():
		problems.append("%s: com 'shots', o texto fica em cada tomada." % path)
		return
	for shot: Dictionary in narration.shots:
		if not shot.text.is_empty() and not narration.text.is_empty():
			narration.text += " " if shot.continues else "\n\n"
		narration.text += shot.text
	narration.wait = true
	if narration.text.length() > CampaignSchema.MAX_NARRATION_LENGTH:
		problems.append("%s: as tomadas somam %d letras; o máximo é %d." % [
			path, narration.text.length(), CampaignSchema.MAX_NARRATION_LENGTH
		])


## Anota os arquivos citados que não estão na pasta, onde quer que sejam citados.
func _find_missing_files(value: Variant, path: String) -> void:
	if value is Array:
		for index: int in value.size():
			_find_missing_files(value[index], "%s[%d]" % [path, index])
	elif value is Dictionary:
		for field: String in value:
			var field_path := field if path.is_empty() else "%s > %s" % [path, field]
			if (field == "image" or field == "file") and value[field] is String:
				if not value[field].is_empty() and not ContentFiles.has_file(_directory, value[field]):
					notices.append("%s: falta o arquivo '%s'." % [field_path, value[field]])
			else:
				_find_missing_files(value[field], field_path)


func _read_main_file() -> Dictionary:
	var data: Variant = _parse_file(_MAIN_FILE)
	if not problems.is_empty():
		return {}
	# Conferido antes do resto, porque outro formato pode ter outros campos.
	var format: Variant = data.get("format") if data is Dictionary else null
	if format is float and format != CampaignSchema.FORMAT:
		problems.append("%s: o formato %s não é compatível; este jogo lê o formato %d." % [
			_MAIN_FILE, format, CampaignSchema.FORMAT
		])
		return {}
	var definition: Variant = _read(data, CampaignSchema.CAMPAIGN, _MAIN_FILE)
	return definition if definition is Dictionary else {}


## Elementos de uma subpasta, por identificador. A subpasta pode não existir.
func _read_collection(collection: String) -> Dictionary:
	var elements := {}
	var folder := _directory.path_join(collection)
	if not DirAccess.dir_exists_absolute(folder):
		return elements
	for file_name in DirAccess.get_files_at(folder):
		if file_name.get_extension().to_lower() != "json":
			continue
		var path := collection.path_join(file_name)
		var data: Variant = _parse_file(path)
		if data is Array:
			for index: int in data.size():
				_add_element(elements, collection, data[index], path, "%s[%d]" % [path, index])
		elif data != null:
			_add_element(elements, collection, data, path, path)
	return elements


func _add_element(
	elements: Dictionary, collection: String, data: Variant, file: String, path: String
) -> void:
	var element: Variant = _read(data, CampaignSchema.COLLECTIONS[collection], path)
	if element is not Dictionary or element.get("id") == null:
		return
	var key := "%s/%s" % [collection, element.id]
	if elements.has(element.id):
		problems.append("%s: identificador '%s' repetido; já foi usado em %s." % [
			path, element.id, _sources[key]
		])
		return
	_sources[key] = file
	elements[element.id] = element


func _read(data: Variant, spec: Dictionary, path: String) -> Variant:
	var reader := CampaignReader.new()
	var result: Variant = reader.read(data, spec, path)
	problems.append_array(reader.problems)
	return result


## Conteúdo de um arquivo da campanha, ou `null` se não for possível lê-lo.
func _parse_file(path: String) -> Variant:
	return JsonFile.read(_directory.path_join(path), path, problems)
