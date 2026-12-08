class_name D20Test
extends RefCounted
## Um d20 à espera de ser rolado, com tudo o que entra na conta e o motivo de cada parte.
##
## Serve a testes de habilidade, com ou sem perícia, a testes de resistência e aos valores passivos.

enum Stance { NORMAL, ADVANTAGE, DISADVANTAGE }

const PASSIVE_BASE := 10
## Quanto a vantagem soma e a desvantagem tira de um valor passivo.
const PASSIVE_STANCE := 5

const PROFICIENCY := "Proficiência"

## Ameaças a que alguma raça resiste melhor.
const THREATS: Array[String] = ["poison", "charm", "fear"]
const TOOL_NAMES: Dictionary[String, String] = {"thieves_tools": "Ferramentas de ladrão"}

## Nome de quem rola.
var character := ""
## O que é rolado, como "Inteligência (Investigação)".
var title := ""
## Um 1 natural é rolado de novo, uma só vez.
var rerolls_one := false
## Um 1 natural falha e um 20 natural passa, não importa o total. Só vale para ataques.
var is_decided_by_naturals := false

var _modifiers: Array[Dictionary] = []
var _advantages: Array[String] = []
var _disadvantages: Array[String] = []


func _init(character_name: String, test_title: String) -> void:
	character = character_name
	title = test_title


## Teste de um atributo, com a perícia ou a ferramenta que se aplicar. A proficiência entra uma só
## vez, mesmo que o personagem conheça as duas.
static func for_ability(
	sheet: CharacterSheet, attribute: String, skill := "", tool := ""
) -> D20Test:
	var details := PackedStringArray()
	if not skill.is_empty():
		details.append(Skills.NAMES[skill])
	if not tool.is_empty():
		details.append(TOOL_NAMES[tool])
	var test := _from_sheet(sheet, Attributes.NAMES[attribute])
	if not details.is_empty():
		test.title += " (%s)" % ", ".join(details)
	test.add_modifier(Attributes.NAMES[attribute], sheet.get_modifier(attribute))
	if (
		(not skill.is_empty() and sheet.has_skill(skill))
		or (not tool.is_empty() and sheet.has_tool(tool))
	):
		test.add_modifier(PROFICIENCY, sheet.get_proficiency_bonus())
	test._add_items(sheet, "checks")
	test.add_armor_penalty(sheet, attribute)
	if skill == Skills.STEALTH and Armor.is_noisy(sheet.equipment):
		test.add_disadvantage("Armadura")
	var helpful_item := sheet.equipment.find_advantage(skill)
	if not helpful_item.is_empty():
		test.add_advantage(helpful_item)
	return test


## Teste de uma perícia com o atributo dela.
static func for_skill(sheet: CharacterSheet, skill: String) -> D20Test:
	return for_ability(sheet, Skills.get_attribute(skill), skill)


## Teste de resistência. `against` é a ameaça, se a raça puder resistir melhor a ela: `poison`,
## `charm` ou `fear`.
static func for_save(
	sheet: CharacterSheet, attribute: String, against := ""
) -> D20Test:
	var test := _from_sheet(sheet, "Resistência de %s" % Attributes.NAMES[attribute])
	test.add_modifier(Attributes.NAMES[attribute], sheet.get_modifier(attribute))
	if sheet.has_saving_throw(attribute):
		test.add_modifier(PROFICIENCY, sheet.get_proficiency_bonus())
	test._add_items(sheet, "saves")
	test.add_armor_penalty(sheet, attribute)
	if against in sheet.race.saving_throw_advantages:
		test.add_advantage(sheet.race.display_name)
	return test


## Quem veste o que não sabe usar tem desvantagem em tudo o que depende de Força ou de Destreza.
func add_armor_penalty(sheet: CharacterSheet, attribute: String) -> void:
	var is_physical := attribute in [Attributes.STRENGTH, Attributes.DEXTERITY]
	if is_physical and not sheet.is_trained_in_armor():
		add_disadvantage("Armadura sem treino")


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


## Chance de passar, de 0 a 1, sem contar o que pode ser rolado de novo.
func get_chance(difficulty: int) -> float:
	var winning := 0
	for natural in range(1, 21):
		winning += int(_is_success(natural, natural + get_total_modifier(), difficulty))
	var chance := winning / 20.0
	match get_stance():
		Stance.ADVANTAGE:
			return 1.0 - (1.0 - chance) ** 2
		Stance.DISADVANTAGE:
			return chance ** 2
	return chance


## Rola e fixa o resultado. Repetir o mesmo `id` devolve o que já saiu. Fora dos ataques, só o total
## importa: um 1 ou um 20 natural não decidem nada.
func roll(
	roller: DiceRoller, id: String, player := DiceRequest.NO_PLAYER,
	difficulty := D20Result.NO_DIFFICULTY
) -> D20Result:
	var stance := get_stance()
	var dice := DiceExpression.new(
		1 if stance == Stance.NORMAL else 2, 20, get_total_modifier()
	)
	var request := DiceRequest.new(id, dice, character, player)
	request.purpose = title
	request.rerolls_one = rerolls_one
	match stance:
		Stance.ADVANTAGE:
			request.keep = DiceRequest.Keep.HIGHEST
		Stance.DISADVANTAGE:
			request.keep = DiceRequest.Keep.LOWEST
	var rolled := roller.roll(request)
	return D20Result.new({
		"id": id,
		"character": character,
		"player": player,
		"title": title,
		"modifiers": _modifiers,
		"advantages": _advantages,
		"disadvantages": _disadvantages,
		"stance": stance,
		"dice": rolled.dice,
		"kept": rolled.kept[0],
		"rerolled": rolled.rerolled,
		"total": rolled.total,
		"difficulty": difficulty,
		"is_success": _is_success(rolled.dice[rolled.kept[0]], rolled.total, difficulty),
	})


func _is_success(natural: int, total: int, difficulty: int) -> bool:
	if difficulty == D20Result.NO_DIFFICULTY:
		return false
	if is_decided_by_naturals and natural in [1, 20]:
		return natural == 20
	return total >= difficulty


func _add_items(sheet: CharacterSheet, kind: String) -> void:
	var bonus := sheet.equipment.get_bonus(kind)
	if bonus != 0:
		add_modifier("Itens mágicos", bonus)


static func _from_sheet(sheet: CharacterSheet, test_title: String) -> D20Test:
	var test := D20Test.new(sheet.character_name, test_title)
	test.rerolls_one = sheet.race.is_lucky
	return test
