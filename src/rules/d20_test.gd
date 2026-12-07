class_name D20Test
extends RefCounted
## Um d20 à espera de ser rolado, com tudo o que entra na conta e o motivo de cada parte.
##
## Serve a testes de habilidade, com ou sem perícia, a testes de resistência e aos valores passivos.

enum Stance { NORMAL, ADVANTAGE, DISADVANTAGE }

const PASSIVE_BASE := 10
## Quanto a vantagem soma e a desvantagem tira de um valor passivo.
const PASSIVE_STANCE := 5

const TOOL_NAMES: Dictionary[String, String] = {"thieves_tools": "Ferramentas de ladrão"}

var sheet: CharacterSheet
## O que é rolado, como "Inteligência (Investigação)".
var title := ""

var _modifiers: Array[Dictionary] = []
var _advantages: Array[String] = []
var _disadvantages: Array[String] = []


func _init(character_sheet: CharacterSheet, test_title: String) -> void:
	sheet = character_sheet
	title = test_title


## Teste de um atributo, com a perícia ou a ferramenta que se aplicar. A proficiência entra uma só
## vez, mesmo que o personagem conheça as duas.
static func for_ability(
	character_sheet: CharacterSheet, attribute: String, skill := "", tool := ""
) -> D20Test:
	var details := PackedStringArray()
	if not skill.is_empty():
		details.append(Skills.NAMES[skill])
	if not tool.is_empty():
		details.append(TOOL_NAMES[tool])
	var test := D20Test.new(character_sheet, Attributes.NAMES[attribute])
	if not details.is_empty():
		test.title += " (%s)" % ", ".join(details)
	test._add_attribute(attribute)
	if (
		(not skill.is_empty() and character_sheet.has_skill(skill))
		or (not tool.is_empty() and character_sheet.has_tool(tool))
	):
		test._add_proficiency()
	if skill == Skills.STEALTH and Armor.is_noisy(character_sheet.character_class.armor):
		test.add_disadvantage("Armadura barulhenta")
	return test


## Teste de uma perícia com o atributo dela.
static func for_skill(character_sheet: CharacterSheet, skill: String) -> D20Test:
	return for_ability(character_sheet, Skills.get_attribute(skill), skill)


## Teste de resistência. `against` é a ameaça, se a raça puder resistir melhor a ela: `poison`,
## `charm` ou `fear`.
static func for_save(
	character_sheet: CharacterSheet, attribute: String, against := ""
) -> D20Test:
	var test := D20Test.new(
		character_sheet, "Resistência de %s" % Attributes.NAMES[attribute]
	)
	test._add_attribute(attribute)
	if character_sheet.has_saving_throw(attribute):
		test._add_proficiency()
	if against in character_sheet.race.saving_throw_advantages:
		test.add_advantage(character_sheet.race.display_name)
	return test


## Soma `value` ao dado. O motivo aparece na tela e no histórico.
func add_modifier(reason: String, value: int) -> void:
	_modifiers.append({"reason": reason, "value": value})


func add_advantage(reason: String) -> void:
	_advantages.append(reason)


func add_disadvantage(reason: String) -> void:
	_disadvantages.append(reason)


## Cada modificador, com `reason` e `value`.
func get_modifiers() -> Array[Dictionary]:
	return _modifiers.duplicate(true)


func get_advantages() -> Array[String]:
	return _advantages.duplicate()


func get_disadvantages() -> Array[String]:
	return _disadvantages.duplicate()


func get_total_modifier() -> int:
	var total := 0
	for modifier in _modifiers:
		total += modifier.value
	return total


## Vantagem e desvantagem se anulam, não importa quantas sejam de cada lado.
func get_stance() -> Stance:
	if _advantages.is_empty() == _disadvantages.is_empty():
		return Stance.NORMAL
	return Stance.ADVANTAGE if _disadvantages.is_empty() else Stance.DISADVANTAGE


## Quanto o personagem alcança sem rolar, quando ninguém pediu o teste, como ao passar por algo
## escondido.
func get_passive_score() -> int:
	var score := PASSIVE_BASE + get_total_modifier()
	match get_stance():
		Stance.ADVANTAGE:
			score += PASSIVE_STANCE
		Stance.DISADVANTAGE:
			score -= PASSIVE_STANCE
	return score


func _add_attribute(attribute: String) -> void:
	add_modifier(Attributes.NAMES[attribute], sheet.get_modifier(attribute))


func _add_proficiency() -> void:
	add_modifier("Proficiência", sheet.get_proficiency_bonus())
