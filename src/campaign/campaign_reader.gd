class_name CampaignReader
extends SchemaReader
## Confere dados vindos de JSON com o `CampaignSchema` e completa os valores padrão.
##
## Só olha a forma de cada elemento. As ligações entre eles são do `CampaignValidator`.

const _Type := CampaignSchema.Type

var _version_pattern := RegEx.create_from_string("^\\d+\\.\\d+\\.\\d+\\z")


func read(value: Variant, type: Variant, path: String) -> Variant:
	# Os tipos que não são só de campanhas, como números com limites, são os de todo leitor.
	if type is not int:
		return super(value, type, path)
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
