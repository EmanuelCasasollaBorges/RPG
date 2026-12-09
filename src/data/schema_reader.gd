class_name SchemaReader
extends RefCounted
## Confere dados vindos de JSON com uma descrição de campos e completa os valores padrão.
##
## Um objeto tem campos `required`, com seu tipo, e `optional`, com `[tipo, padrão]`. Os outros
## tipos são as constantes abaixo ou um destes dicionários:
##
## - `{"list_of": tipo}`, que pode ter `min` e `max` itens;
## - `{"map_of": tipo}`, que pode ter em `keys` as chaves aceitas;
## - `{"maybe": tipo}`, que também aceita `{}`;
## - `{"int": [menor, maior]}`, `{"choice": [valores]}`;
## - `{"line": letras}`, sem quebra de linha, e `{"text": letras}`;
## - `{"file": extensões}`, o caminho de um arquivo da mesma pasta, como em `ContentFiles`;
## - `{"variant": formatos, "what": nome}`, em que um campo identifica o formato.

const ID := "id"
const BOOL := "bool"
## Uma expressão de dados, como `2d6+2`.
const DICE := "dice"
## Qualquer texto, inclusive vazio.
const STRING := "string"
## Um objeto com qualquer conteúdo, que outro módulo confere.
const RECORD := "record"
## Um idioma, como `pt_BR`.
const LANGUAGE := "language"

const _MAX_NUMBER := 1_000_000
const _MAX_INTEGER := 9_007_199_254_740_992.0

## O que foi encontrado de errado, com o lugar de cada problema.
var problems: Array[String] = []

var _id_pattern := RegEx.create_from_string("^[a-z][a-z0-9_]*\\z")
var _language_pattern := RegEx.create_from_string("^[a-z]{2}(_[A-Z]{2})?\\z")


## Retorna o valor pronto para uso. Se houver algum problema, ele entra em `problems` e o
## resultado não deve ser usado.
func read(value: Variant, type: Variant, path: String) -> Variant:
	if type is Dictionary:
		return _read_composite(value, type, path)
	match type:
		ID:
			return _read_id(value, path)
		BOOL:
			if value is not bool:
				return _report(path, "deve ser true ou false")
		DICE:
			if value is not String or DiceExpression.parse(value) == null:
				return _report(path, "deve ser uma expressão de dados, como \"2d6+2\"")
		STRING:
			if value is not String:
				return _report(path, "deve ser um texto")
		RECORD:
			if value is not Dictionary:
				return _report(path, "deve ser um objeto { }")
			return PlainData.restore_integers(value)
		LANGUAGE:
			if value is not String or _language_pattern.search(value) == null:
				return _report(path, "deve ser um idioma, como \"pt_BR\"")
	return value


func _read_composite(value: Variant, type: Dictionary, path: String) -> Variant:
	if type.has("list_of"):
		return _read_list(value, type, path)
	if type.has("map_of"):
		return _read_map(value, type, path)
	if type.has("maybe"):
		return value if value is Dictionary and value.is_empty() else read(value, type.maybe, path)
	if type.has("int"):
		return _read_count(value, path, type.int[1], type.int[0])
	if type.has("choice"):
		return _read_choice(value, type.choice, path)
	if type.has("line"):
		return _read_line(value, type.line, path)
	if type.has("text"):
		return _read_text(value, type.text, path)
	if type.has("file"):
		return _read_file_path(value, type.file, path)
	if type.has("variant"):
		return _read_variant(value, type.variant, type.what, path)
	return _read_object(value, type, path)


func _read_object(value: Variant, spec: Dictionary, path: String) -> Variant:
	if value is not Dictionary:
		return _report(path, "deve ser um objeto { }")
	var result := {}
	for field: String in spec.required:
		if not value.has(field):
			_report(path, "falta o campo '%s'" % field)
		else:
			var field_type: Variant = spec.required[field]
			result[field] = read(value[field], field_type, _join(path, field))
			if result[field] is Array and result[field].is_empty():
				_report(_join(path, field), "precisa de ao menos um item")
	for field: String in spec.optional:
		if value.has(field):
			result[field] = read(value[field], spec.optional[field][0], _join(path, field))
		else:
			result[field] = spec.optional[field][1]
	for field: String in value:
		if not spec.required.has(field) and not spec.optional.has(field):
			_report(path, "campo desconhecido '%s'" % field)
	return result


func _read_list(value: Variant, type: Dictionary, path: String) -> Variant:
	if value is not Array:
		return _report(path, "deve ser uma lista [ ]")
	if type.has("max") and value.size() > type.max:
		return _report(path, "tem %d itens; o máximo é %d" % [value.size(), type.max])
	if type.has("min") and value.size() < type.min:
		return _report(path, "tem %d itens; o mínimo é %d" % [value.size(), type.min])
	var result := []
	for index: int in value.size():
		result.append(read(value[index], type["list_of"], "%s[%d]" % [path, index]))
	return result


func _read_map(value: Variant, type: Dictionary, path: String) -> Variant:
	if value is not Dictionary:
		return _report(path, "deve ser um objeto { }")
	var result := {}
	for key: String in value:
		if type.has("keys") and key not in type.keys:
			_report(path, "'%s' não é %s" % [key, _list(type.keys)])
			continue
		result[key] = read(value[key], type["map_of"], _join(path, key))
	return result


## Objeto cujo formato depende de qual campo identificador ele tem.
func _read_variant(value: Variant, specs: Dictionary, what: String, path: String) -> Variant:
	if value is not Dictionary:
		return _report(path, "deve ser %s, entre { }" % what)
	var kinds := specs.keys().filter(func(kind: String) -> bool: return value.has(kind))
	if kinds.size() != 1:
		return _report(path, "deve ter exatamente um destes campos: %s" % _list(specs.keys()))
	return _read_object(value, specs[kinds[0]], path)


func _read_choice(value: Variant, choices: Array, path: String) -> Variant:
	if value is not String or value not in choices:
		return _report(path, "deve ser %s" % _list(choices))
	return value


func _read_id(value: Variant, path: String) -> Variant:
	if value is not String or _id_pattern.search(value) == null:
		return _report(path, "deve ter só letras minúsculas sem acento, números e _")
	return value


## Texto que ocupa um espaço limitado da tela, como um nome.
func _read_line(value: Variant, max_length: int, path: String) -> Variant:
	if value is String and value.contains("\n"):
		return _report(path, "não pode ter quebra de linha")
	return _read_text(value, max_length, path)


func _read_text(value: Variant, max_length: int, path: String) -> Variant:
	if value is not String or value.strip_edges().is_empty():
		return _report(path, "deve ser um texto não vazio")
	if value.length() > max_length:
		return _report(path, "tem %d letras; o máximo é %d" % [value.length(), max_length])
	return value


func _read_file_path(value: Variant, extensions: Array[String], path: String) -> Variant:
	if value is not String:
		return _report(path, "deve ser um texto")
	var problem := ContentFiles.find_path_problem(value, extensions)
	return value if problem.is_empty() else _report(path, problem)


func _read_count(value: Variant, path: String, limit := _MAX_NUMBER, minimum := 1) -> Variant:
	if not _is_integer(value) or value < minimum or value > limit:
		return _report(path, "deve ser um número inteiro entre %d e %d" % [minimum, limit])
	return int(value)


## No JSON todo número é lido como decimal, então 3.0 também é inteiro.
func _is_integer(value: Variant) -> bool:
	if value is not float and value is not int:
		return false
	return value == floorf(value) and absf(value) <= _MAX_INTEGER


## Sempre retorna `null`, para encerrar a leitura do valor na mesma linha.
func _report(path: String, problem: String) -> Variant:
	problems.append("%s: %s." % [path, problem])
	return null


func _join(path: String, field: String) -> String:
	return "%s > %s" % [path, field]


func _list(options: Array) -> String:
	return ", ".join(PackedStringArray(options))
