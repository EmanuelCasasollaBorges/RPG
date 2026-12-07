class_name CharacterSheet
extends RefCounted
## Ficha de um personagem e as regras para preenchê-la.

const FORMAT_VERSION := 1
const MAX_NAME_LENGTH := 14

## Identificador único, definido ao salvar pela primeira vez.
var id := ""
var character_name := ""
var race := CharacterCatalog.RACES[0]
var character_class := CharacterCatalog.CLASSES[0]
var appearance := CharacterAppearance.new()

## Valores comprados com pontos, sem o bônus da raça.
var _base_attributes: Dictionary[String, int] = {}


func _init() -> void:
	for attribute in Attributes.ALL:
		_base_attributes[attribute] = Attributes.MIN_VALUE


## Remove o que não pode fazer parte de um nome: símbolos, números e espaços sobrando.
static func clean_name(text: String) -> String:
	var cleaned := ""
	for character in text:
		var is_letter := character.to_upper() != character.to_lower()
		var is_separator := character in [" ", "-", "'"]
		var follows_letter := not cleaned.is_empty() and cleaned[-1] not in [" ", "-", "'"]
		if is_letter or (is_separator and follows_letter):
			cleaned += character
	return cleaned.left(MAX_NAME_LENGTH)


## Retira espaços e hífens que sobraram no fim da digitação.
func trim_name() -> void:
	character_name = character_name.rstrip(" -'")


## Raça e classe em texto, como "Anão Guerreiro".
func get_summary() -> String:
	return "%s %s" % [race.display_name, character_class.display_name]


func get_base_attribute(attribute: String) -> int:
	return _base_attributes[attribute]


## Valor final do atributo, com o bônus da raça.
func get_attribute(attribute: String) -> int:
	return _base_attributes[attribute] + race.get_bonus(attribute)


func get_points_left() -> int:
	var spent := 0
	for attribute in Attributes.ALL:
		spent += Attributes.get_cost(_base_attributes[attribute])
	return Attributes.TOTAL_POINTS - spent


## Sobe o atributo em 1. Retorna `false` se estiver no máximo ou faltarem pontos.
func raise_attribute(attribute: String) -> bool:
	var value := _base_attributes[attribute]
	if value >= Attributes.MAX_VALUE or Attributes.get_raise_cost(value) > get_points_left():
		return false
	_base_attributes[attribute] = value + 1
	return true


## Desce o atributo em 1 e devolve os pontos. Retorna `false` se estiver no mínimo.
func lower_attribute(attribute: String) -> bool:
	if _base_attributes[attribute] <= Attributes.MIN_VALUE:
		return false
	_base_attributes[attribute] -= 1
	return true


## Explica o que falta no nome, ou retorna vazio se ele for válido.
func get_name_problem() -> String:
	if character_name.is_empty():
		return "Escolha um nome."
	return ""


## Explica o que falta nos atributos, ou retorna vazio se estiverem completos.
func get_attributes_problem() -> String:
	var points_left := get_points_left()
	if points_left == 1:
		return "Falta distribuir 1 ponto."
	if points_left > 1:
		return "Faltam distribuir %d pontos." % points_left
	return ""


func to_dict() -> Dictionary:
	var choices := {}
	for option in CharacterAppearance.ALL:
		choices[option] = appearance.get_choice(option)
	return {
		"version": FORMAT_VERSION,
		"id": id,
		"name": character_name,
		"race": race.id,
		"class": character_class.id,
		"appearance": choices,
		"attributes": _base_attributes.duplicate(),
	}


## Recria uma ficha gravada, ou retorna `null` se os dados não formarem uma ficha válida.
static func from_dict(data: Dictionary) -> CharacterSheet:
	if _to_int(data.get("version")) != FORMAT_VERSION:
		return null

	var sheet := CharacterSheet.new()
	sheet.id = str(data.get("id", ""))
	sheet.character_name = clean_name(str(data.get("name", "")))
	sheet.trim_name()
	sheet.race = CharacterCatalog.find_race(str(data.get("race")))
	sheet.character_class = CharacterCatalog.find_class(str(data.get("class")))
	if sheet.id.is_empty() or sheet.race == null or sheet.character_class == null:
		return null

	var choices: Variant = data.get("appearance")
	var attributes: Variant = data.get("attributes")
	if choices is not Dictionary or attributes is not Dictionary:
		return null
	for option in CharacterAppearance.ALL:
		if not sheet.appearance.set_choice(option, _to_int(choices.get(option))):
			return null
	for attribute in Attributes.ALL:
		var value := _to_int(attributes.get(attribute))
		if not Attributes.is_valid_value(value):
			return null
		sheet._base_attributes[attribute] = value

	var is_complete := sheet.get_name_problem().is_empty() and sheet.get_points_left() == 0
	return sheet if is_complete else null


## O JSON devolve todo número como `float`. Retorna -1 se não for um número.
static func _to_int(value: Variant) -> int:
	return int(value) if value is float or value is int else -1
