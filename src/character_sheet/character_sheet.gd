class_name CharacterSheet
extends RefCounted
## Ficha de um personagem e as regras para preenchê-la.

const FORMAT_VERSION := 2
## Versões que ainda podem ser lidas. Uma ficha da versão 1 vem sem perícias, e o jogador as
## escolhe.
const READABLE_VERSIONS: Array[int] = [1, 2]
const MAX_NAME_LENGTH := 14

## Identificador único, definido ao salvar pela primeira vez.
var id := ""
var character_name := ""
var race := CharacterCatalog.RACES[0]:
	set(value):
		race = value
		_drop_unavailable_skills()
var character_class := CharacterCatalog.CLASSES[0]:
	set(value):
		character_class = value
		equipment = Equipment.create(value.starting_equipment)
		_drop_unavailable_skills()
var appearance := CharacterAppearance.new()
## O que usa e veste. Começa com o da classe, muda durante a partida e não vai para o arquivo.
var equipment := Equipment.create(CharacterCatalog.CLASSES[0].starting_equipment)
var level := 1
## Experiência total. Não muda o nível sozinha: quem sobe de nível é o `Hero`.
var experience := 0
## Escolhas permanentes de um herói que concluiu uma aventura.
var continuation: Dictionary = {}
## O que ganhou com os níveis. Também é da partida.
var growth := Growth.new()
## Pontos de vida atuais, de 0 ao máximo.
var hit_points: int:
	get:
		return maxi(get_max_hit_points() - _lost_hit_points, 0)
	set(value):
		_lost_hit_points = get_max_hit_points() - clampi(value, 0, get_max_hit_points())

## Valores iniciais, sem o bônus da raça.
var _base_attributes: Dictionary[String, int] = {}
## Perícias escolhidas entre as da classe.
var _skills: Array[String] = []
## Guardar o que falta mantém a ficha nova com a vida cheia enquanto classe e atributos mudam.
var _lost_hit_points := 0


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


## Valor final do atributo, com a raça, os níveis e os itens mágicos.
func get_attribute(attribute: String) -> int:
	return maxi(get_natural_attribute(attribute), equipment.get_attribute(attribute))


## O mesmo, sem os itens mágicos.
func get_natural_attribute(attribute: String) -> int:
	return (
		_base_attributes[attribute] + race.get_bonus(attribute) + growth.get_increase(attribute)
	)


func get_modifier(attribute: String) -> int:
	return Attributes.get_modifier(get_attribute(attribute))


func get_proficiency_bonus() -> int:
	return Progression.get_proficiency_bonus(level)


## Vida máxima: o dado de vida cheio no primeiro nível e o valor fixo da classe nos outros, sempre
## com a Constituição. Cada nível dá ao menos 1.
func get_max_hit_points() -> int:
	var constitution := get_modifier(Attributes.CONSTITUTION)
	var first := maxi(character_class.hit_die + constitution, 1)
	var others := maxi(character_class.get_hit_points_per_level() + constitution, 1)
	return first + others * (level - 1) + race.extra_hit_points * level


func get_armor_class() -> int:
	var is_defensive := growth.style == Growth.DEFENSE and not is_unarmored()
	return Armor.get_class_for(equipment, get_modifier(Attributes.DEXTERITY)) + int(is_defensive)


func is_unarmored() -> bool:
	return equipment.get_item(Equipment.ARMOR) == null


## Deslocamento por rodada, em pés.
func get_speed() -> int:
	var is_slowed := Armor.is_too_heavy(equipment, get_attribute(Attributes.STRENGTH))
	return race.speed - Armor.SLOWDOWN if is_slowed and not race.is_sturdy else race.speed


## Verdadeiro se soma a proficiência ao resistir com o atributo.
func has_saving_throw(attribute: String) -> bool:
	return attribute in character_class.saving_throws


func has_skill(skill: String) -> bool:
	return skill in _skills or skill in race.skill_proficiencies


func has_tool(tool: String) -> bool:
	return tool in character_class.tool_proficiencies


## `category` é uma das de `Armor`, ou `Armor.SHIELD`.
func has_armor(category: String) -> bool:
	return category in character_class.armor_proficiencies + growth.armor_proficiencies


## Verdadeiro se sabe usar a armadura e o escudo que está usando. Sem isso, tudo o que depende de
## Força ou de Destreza fica mais difícil (SRD, p. 62).
func is_trained_in_armor() -> bool:
	var armor := equipment.get_item(Equipment.ARMOR)
	if armor != null and not has_armor(armor.armor.category):
		return false
	return not equipment.has_shield() or has_armor(Armor.SHIELD)


## `category` é `simple` ou `martial`. Uma arma pode ser conhecida sem o resto da categoria.
func has_weapon(weapon: String, category: String) -> bool:
	var known := character_class.weapon_proficiencies + race.weapon_proficiencies
	return weapon in known or category in known


## Perícias em que é proficiente, por classe ou raça, na ordem de exibição.
func get_skills() -> Array[String]:
	return Skills.ALL.filter(has_skill)


## Perícias que a classe oferece, fora as que a raça já dá.
func get_skill_choices() -> Array[String]:
	return character_class.skill_choices.filter(
		func(skill: String) -> bool: return skill not in race.skill_proficiencies
	)


## Quantas perícias ainda faltam escolher.
func get_skills_left() -> int:
	return character_class.skill_count - _skills.size()


## Retorna `false` se a classe não a oferece, se já foi escolhida ou se não falta nenhuma.
func choose_skill(skill: String) -> bool:
	if has_skill(skill) or skill not in get_skill_choices() or get_skills_left() <= 0:
		return false
	_skills.append(skill)
	return true


## Retorna `false` se ela não estava entre as escolhidas.
func drop_skill(skill: String) -> bool:
	if skill not in _skills:
		return false
	_skills.erase(skill)
	return true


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


## Verdadeiro se os valores são os do conjunto padrão, em qualquer ordem.
func has_standard_set() -> bool:
	var values := _base_attributes.values()
	values.sort()
	values.reverse()
	return values == Attributes.STANDARD_SET


## Troca os valores pelos do conjunto padrão, mantendo a ordem de importância atual. Entre iguais,
## vêm antes os atributos da classe.
func apply_standard_set() -> void:
	var order := character_class.key_attributes + [Attributes.CONSTITUTION] + Attributes.ALL
	var ranking := Attributes.ALL.duplicate()
	ranking.sort_custom(func(a: String, b: String) -> bool:
		if _base_attributes[a] != _base_attributes[b]:
			return _base_attributes[a] > _base_attributes[b]
		return order.find(a) < order.find(b)
	)
	for index in ranking.size():
		_base_attributes[ranking[index]] = Attributes.STANDARD_SET[index]


## Troca o valor com o do atributo logo acima (1) ou logo abaixo (-1) dele. Retorna `false` se já
## for o maior ou o menor.
func swap_attribute(attribute: String, step: int) -> bool:
	var values := _base_attributes.values()
	values.sort()
	var index := values.find(_base_attributes[attribute]) + step
	if index < 0 or index >= values.size():
		return false
	var other: String = _base_attributes.find_key(values[index])
	_base_attributes[other] = _base_attributes[attribute]
	_base_attributes[attribute] = values[index]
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


## Explica o que falta nas perícias, ou retorna vazio se todas foram escolhidas.
func get_skills_problem() -> String:
	var left := get_skills_left()
	if left == 1:
		return "Falta escolher 1 perícia."
	if left > 1:
		return "Faltam escolher %d perícias." % left
	return ""


## Cópia independente: mudar uma não muda a outra.
func create_copy() -> CharacterSheet:
	var copy := CharacterSheet.new()
	copy.id = id
	copy.character_name = character_name
	copy.race = race
	copy.character_class = character_class
	copy.equipment = equipment.create_copy()
	for option in CharacterAppearance.ALL:
		copy.appearance.set_choice(option, appearance.get_choice(option))
	copy.level = level
	copy.experience = experience
	copy.continuation = continuation.duplicate(true)
	copy.growth = growth.create_copy()
	copy._base_attributes = _base_attributes.duplicate()
	copy._skills = _skills.duplicate()
	copy._lost_hit_points = _lost_hit_points
	return copy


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
		"skills": _skills.duplicate(),
		"level": level,
		"experience": experience,
		"hit_points": hit_points,
	}


## Recria uma ficha gravada, ou retorna `null` se os dados não formarem uma ficha válida.
static func from_dict(data: Dictionary) -> CharacterSheet:
	var version := _to_int(data.get("version"))
	if version not in READABLE_VERSIONS:
		return null

	var sheet := CharacterSheet.new()
	sheet.id = str(data.get("id", ""))
	sheet.character_name = clean_name(str(data.get("name", "")))
	sheet.trim_name()
	var saved_race := CharacterCatalog.find_race(str(data.get("race")))
	var saved_class := CharacterCatalog.find_class(str(data.get("class")))
	if sheet.id.is_empty() or saved_race == null or saved_class == null:
		return null
	sheet.race = saved_race
	sheet.character_class = saved_class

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
	if not sheet.get_name_problem().is_empty() or sheet.get_points_left() != 0:
		return null

	if version >= 2 and not sheet._read_rules(data):
		return null
	return sheet


## Lê o que entrou na versão 2. Retorna `false` se algo não for válido.
func _read_rules(data: Dictionary) -> bool:
	level = _to_int(data.get("level"))
	experience = _to_int(data.get("experience"))
	if not Progression.is_valid_level(level) or experience < Progression.get_experience_for(level):
		return false
	var skills: Variant = data.get("skills")
	if skills is not Array or not skills.all(func(skill: Variant) -> bool:
		return skill is String and choose_skill(skill)
	):
		return false
	var saved_hit_points := _to_int(data.get("hit_points"))
	hit_points = saved_hit_points
	return saved_hit_points >= 0


## Uma perícia escolhida deixa de valer se a raça passar a dá-la ou se a nova classe não a oferecer.
func _drop_unavailable_skills() -> void:
	_skills = _skills.filter(func(skill: String) -> bool: return skill in get_skill_choices())
	_skills.resize(mini(_skills.size(), character_class.skill_count))


## O JSON devolve todo número como `float`. Retorna -1 se não for um número.
static func _to_int(value: Variant) -> int:
	return int(value) if value is float or value is int else -1
