class_name CampaignLoader
extends RefCounted
## Lê uma campanha de uma pasta qualquer, seja do jogo ou do computador do jogador.
##
## A pasta tem um `campaign.json` e uma subpasta por coleção do `CampaignSchema`. Cada
## arquivo dentro delas traz um elemento ou uma lista de elementos.

const _MAIN_FILE := "campaign.json"
## Nenhum texto razoável chega perto disso. Evita travar o jogo com um arquivo enorme.
const _MAX_FILE_SIZE := 1024 * 1024
## Listas e objetos dentro de outros. Além disso, a conferência esgotaria a pilha.
const _MAX_DEPTH := 32

## O que impediu a última leitura, pronto para mostrar a quem escreve a campanha.
var problems: Array[String] = []

var _directory: String
## Arquivo de onde veio cada elemento, por `coleção/identificador`.
var _sources: Dictionary[String, String] = {}


## Retorna a campanha, ou `null` se houver qualquer problema.
func load_from(directory: String) -> Campaign:
	_directory = directory
	_sources.clear()
	problems.clear()
	if not DirAccess.dir_exists_absolute(directory):
		problems.append("%s: a pasta não existe." % directory)
		return null

	var definition := _read_main_file()
	if not problems.is_empty():
		return null
	for collection in CampaignSchema.COLLECTIONS:
		definition[collection] = _read_collection(collection)
	# Com dados malformados, conferir as ligações só geraria problemas em cascata.
	if problems.is_empty():
		problems = CampaignValidator.new().find_problems(definition)
	return Campaign.new(definition) if problems.is_empty() else null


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
	var file := FileAccess.open(_directory.path_join(path), FileAccess.READ)
	if file == null:
		problems.append("%s: não foi possível abrir o arquivo." % path)
		return null
	if file.get_length() > _MAX_FILE_SIZE:
		problems.append("%s: o arquivo é grande demais." % path)
		return null
	var json := JSON.new()
	if json.parse(file.get_as_text()) != OK:
		problems.append("%s: JSON inválido perto da linha %d." % [path, json.get_error_line() + 1])
		return null
	if json.data == null:
		problems.append("%s: o arquivo não tem conteúdo." % path)
		return null
	if _is_deeper_than(json.data, _MAX_DEPTH):
		problems.append("%s: há listas ou objetos demais, um dentro do outro." % path)
		return null
	return json.data


func _is_deeper_than(value: Variant, depth: int) -> bool:
	if value is not Array and value is not Dictionary:
		return false
	var items: Array = value.values() if value is Dictionary else value
	return depth == 0 or items.any(_is_deeper_than.bind(depth - 1))
