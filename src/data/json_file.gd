class_name JsonFile
## Leitura segura de um arquivo JSON.

## Nenhum texto razoável chega perto disso. Evita travar o jogo com um arquivo enorme.
const _MAX_SIZE := 1024 * 1024
## Listas e objetos dentro de outros. Além disso, a conferência esgotaria a pilha.
const _MAX_DEPTH := 32


## Conteúdo do arquivo, ou `null` se não for possível lê-lo. O problema entra em `problems`, com o
## nome dado em `label`.
static func read(path: String, label: String, problems: Array[String]) -> Variant:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		problems.append("%s: não foi possível abrir o arquivo." % label)
		return null
	if file.get_length() > _MAX_SIZE:
		problems.append("%s: o arquivo é grande demais." % label)
		return null
	var json := JSON.new()
	if json.parse(file.get_as_text()) != OK:
		problems.append("%s: JSON inválido perto da linha %d." % [
			label, json.get_error_line() + 1
		])
		return null
	if json.data == null:
		problems.append("%s: o arquivo não tem conteúdo." % label)
		return null
	if _is_deeper_than(json.data, _MAX_DEPTH):
		problems.append("%s: há listas ou objetos demais, um dentro do outro." % label)
		return null
	return json.data


static func _is_deeper_than(value: Variant, depth: int) -> bool:
	if value is not Array and value is not Dictionary:
		return false
	var items: Array = value.values() if value is Dictionary else value
	return depth == 0 or items.any(_is_deeper_than.bind(depth - 1))
