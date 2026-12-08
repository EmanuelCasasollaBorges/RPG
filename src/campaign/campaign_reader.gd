class_name CampaignReader
extends RefCounted
## Confere dados vindos de JSON com o `CampaignSchema` e completa os valores padrão.
##
## Só olha a forma de cada elemento. As ligações entre eles são do `CampaignValidator`.

const _Type := CampaignSchema.Type
const _MAX_NUMBER := 1_000_000

## O que foi encontrado de errado, com o lugar de cada problema.
var problems: Array[String] = []

var _id_pattern := RegEx.create_from_string("^[a-z][a-z0-9_]*\\z")
var _version_pattern := RegEx.create_from_string("^\\d+\\.\\d+\\.\\d+\\z")


## Retorna o valor pronto para uso. Se houver algum problema, ele entra em `problems` e o
## resultado não deve ser usado.
func read(value: Variant, type: Variant, path: String) -> Variant:
	if type is Dictionary:
		if type.has("list_of"):
			return _read_list(value, type, path)
		return _read_object(value, type, path)
	match type:
		_Type.ID:
			return _read_id(value, path)
		_Type.NAME:
			return _read_line(value, CampaignSchema.MAX_NAME_LENGTH, path)
		_Type.TEXT:
			return _read_text(value, CampaignSchema.MAX_TEXT_LENGTH, path)
		_Type.OPTION_TEXT:
			return _read_line(value, CampaignSchema.MAX_OPTION_LENGTH, path)
		_Type.OBJECTIVE_TEXT:
			return _read_line(value, CampaignSchema.MAX_OBJECTIVE_LENGTH, path)
		_Type.NARRATION_TEXT:
			return _read_text(value, CampaignSchema.MAX_NARRATION_LENGTH, path)
		_Type.VERSION:
			if value is not String or _version_pattern.search(value) == null:
				return _report(path, "deve ser uma versão como \"1.0.0\"")
		_Type.COUNT:
			return _read_count(value, path)
		_Type.BOOL:
			if value is not bool:
				return _report(path, "deve ser true ou false")
		_Type.MOOD:
			return _read_choice(value, CampaignSchema.MOODS, path)
		_Type.QUEST_KIND:
			return _read_choice(value, CampaignSchema.QUEST_KINDS, path)
		_Type.QUEST_STATE:
			return _read_choice(value, CampaignSchema.QUEST_STATES, path)
		_Type.CHECK_TEXT:
			return _read_line(value, CampaignSchema.MAX_CHECK_LENGTH, path)
		_Type.REASON_TEXT:
			return _read_line(value, CampaignSchema.MAX_REASON_LENGTH, path)
		_Type.DIFFICULTY:
			return _read_count(value, path, CampaignSchema.MAX_DIFFICULTY)
		_Type.CHECK_KIND:
			return _read_choice(value, CampaignSchema.CHECK_KINDS, path)
		_Type.CHECK_WHO:
			return _read_choice(value, CampaignSchema.CHECK_WHO, path)
		_Type.CHECK_RETRY:
			return _read_choice(value, CampaignSchema.CHECK_RETRIES, path)
		_Type.CHECK_STATE:
			return _read_choice(value, CampaignSchema.CHECK_STATES, path)
		_Type.EVENT_PATTERN:
			return _read_event_pattern(value, path)
		_Type.APPEARANCE:
			return _read_appearance(value, path)
		_Type.CONDITION:
			return _read_variant(value, CampaignSchema.CONDITIONS, "uma condição", path)
		_Type.EFFECT:
			return _read_variant(value, CampaignSchema.EFFECTS, "um efeito", path)
		_Type.GOAL:
			return _read_variant(value, CampaignSchema.GOALS, "uma meta", path)
		_Type.ENTITY:
			return _read_entity(value, path)
	return value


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
	var result := []
	for index: int in value.size():
		result.append(read(value[index], type["list_of"], "%s[%d]" % [path, index]))
	return result


## Objeto cujo formato depende de qual campo identificador ele tem.
func _read_variant(value: Variant, specs: Dictionary, what: String, path: String) -> Variant:
	if value is not Dictionary:
		return _report(path, "deve ser %s, entre { }" % what)
	var kinds := specs.keys().filter(func(kind: String) -> bool: return value.has(kind))
	if kinds.size() != 1:
		return _report(path, "deve ter exatamente um destes campos: %s" % _list(specs.keys()))
	return _read_object(value, specs[kinds[0]], path)


func _read_entity(value: Variant, path: String) -> Variant:
	if value is not Dictionary:
		return _report(path, "deve ser um objeto { }")
	var kind: Variant = value.get("kind")
	if kind is not String or not CampaignSchema.ENTITIES.has(kind):
		return _report(path, "'kind' deve ser %s" % _list(CampaignSchema.ENTITIES.keys()))
	return _read_object(value, CampaignSchema.ENTITIES[kind], path)


func _read_event_pattern(value: Variant, path: String) -> Variant:
	if value is not Dictionary:
		return _report(path, "deve ser um objeto { }")
	var type: Variant = value.get("event")
	# Pedidos ainda não aconteceram e podem ser recusados; a campanha só reage a fatos.
	if type is not String or not GameEvent.SCHEMA.has(type) or type.ends_with("_requested"):
		return _report(path, "'event' deve ser um fato da central de eventos")
	var fields := GameEvent.SCHEMA[type]
	var result := {"event": type}
	for field: String in value:
		if field == "event":
			continue
		if not fields.has(field):
			_report(path, "o evento '%s' não tem o dado '%s'" % [type, field])
			continue
		result[field] = int(value[field]) if _is_integer(value[field]) else value[field]
		if typeof(result[field]) != fields[field]:
			_report(_join(path, field), "deveria ser %s" % type_string(fields[field]))
	return result


func _read_appearance(value: Variant, path: String) -> Variant:
	if value is not Dictionary:
		return _report(path, "deve ser um objeto { }")
	var appearance := CharacterAppearance.new()
	var result := {}
	for option: String in value:
		if option not in CharacterAppearance.ALL:
			_report(path, "'%s' não é %s" % [option, _list(CharacterAppearance.ALL)])
			continue
		var choice: Variant = value[option]
		if not _is_integer(choice) or not appearance.set_choice(option, int(choice)):
			_report(_join(path, option), "não é uma escolha existente")
			continue
		result[option] = int(choice)
	return result


func _read_choice(value: Variant, choices: Array[String], path: String) -> Variant:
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


func _read_count(value: Variant, path: String, limit := _MAX_NUMBER) -> Variant:
	if not _is_integer(value) or value < 1 or value > limit:
		return _report(path, "deve ser um número inteiro entre 1 e %d" % limit)
	return int(value)


## No JSON todo número é lido como decimal, então 3.0 também é inteiro.
func _is_integer(value: Variant) -> bool:
	if value is not float and value is not int:
		return false
	return value == floorf(value) and absf(value) <= _MAX_NUMBER


## Sempre retorna `null`, para encerrar a leitura do valor na mesma linha.
func _report(path: String, problem: String) -> Variant:
	problems.append("%s: %s." % [path, problem])
	return null


func _join(path: String, field: String) -> String:
	return "%s > %s" % [path, field]


func _list(options: Array) -> String:
	return ", ".join(PackedStringArray(options))
