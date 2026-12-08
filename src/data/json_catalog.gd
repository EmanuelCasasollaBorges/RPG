class_name JsonCatalog
extends RefCounted
## Elementos de um catálogo do jogo, lidos de uma pasta de arquivos JSON.
##
## Cada arquivo tem um elemento ou uma lista deles. Todos têm um `id`, que não se repete.

## O que foi encontrado de errado, com o lugar de cada problema.
var problems: Array[String] = []

var _sources: Dictionary[String, String] = {}


## Elementos por identificador, completos e somente leitura. Com qualquer problema, retorna vazio.
func load_from(directory: String, spec: Dictionary) -> Dictionary:
	problems.clear()
	_sources.clear()
	var elements := {}
	for file_name in DirAccess.get_files_at(directory):
		if file_name.get_extension() != "json":
			continue
		var data: Variant = JsonFile.read(directory.path_join(file_name), file_name, problems)
		if data is Array:
			for index: int in data.size():
				_add(elements, data[index], spec, file_name, "%s[%d]" % [file_name, index])
		elif data != null:
			_add(elements, data, spec, file_name, file_name)
	if elements.is_empty() and problems.is_empty():
		problems.append("%s: não há nada no catálogo." % directory)
	return PlainData.copy_read_only(elements) if problems.is_empty() else {}


func _add(
	elements: Dictionary, data: Variant, spec: Dictionary, file: String, path: String
) -> void:
	var reader := SchemaReader.new()
	var element: Variant = reader.read(data, spec, path)
	problems.append_array(reader.problems)
	if element is not Dictionary or element.get("id") == null:
		return
	if elements.has(element.id):
		problems.append("%s: identificador '%s' repetido; já foi usado em %s." % [
			path, element.id, _sources[element.id]
		])
		return
	_sources[element.id] = file
	elements[element.id] = element
