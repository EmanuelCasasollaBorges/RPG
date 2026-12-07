extends TestSuite
## As 18 perícias, a proficiência em cada uma e os valores passivos.

const ATTRIBUTES: Dictionary[String, String] = {
	"Atletismo": "Força",
	"Acrobacia": "Destreza", "Furtividade": "Destreza", "Prestidigitação": "Destreza",
	"Arcanismo": "Inteligência", "História": "Inteligência", "Investigação": "Inteligência",
	"Natureza": "Inteligência", "Religião": "Inteligência",
	"Intuição": "Sabedoria", "Lidar com Animais": "Sabedoria", "Medicina": "Sabedoria",
	"Percepção": "Sabedoria", "Sobrevivência": "Sabedoria",
	"Atuação": "Carisma", "Enganação": "Carisma", "Intimidação": "Carisma", "Persuasão": "Carisma",
}


func test_each_skill_uses_its_attribute() -> void:
	check(Skills.ALL.size() == 18 and ATTRIBUTES.size() == 18, "são 18")
	var previous := ""
	for skill in Skills.ALL:
		var skill_name := Skills.NAMES[skill]
		var attribute := Attributes.NAMES[Skills.get_attribute(skill)]
		check(ATTRIBUTES.get(skill_name) == attribute, "%s: %s" % [skill_name, attribute])
		check(not Skills.DESCRIPTIONS[skill].is_empty(), "%s tem descrição" % skill_name)
		var plain := skill_name.to_lower().replace("ç", "c").replace("ú", "u")
		check(previous < plain, "%s está em ordem" % skill_name)
		previous = plain


func test_skill_adds_attribute_and_proficiency() -> void:
	# Destreza 15 + 2 do elfo, e 8 em Sabedoria.
	var sheet := create_sheet_as("rogue", "elf", {Attributes.DEXTERITY: 15})
	for skill: String in [Skills.ACROBATICS, Skills.DECEPTION]:
		sheet.choose_skill(skill)
	var cases: Dictionary[String, int] = {
		Skills.ACROBATICS: 3 + 2, Skills.STEALTH: 3, Skills.DECEPTION: -1 + 2,
		Skills.PERCEPTION: -1 + 2, Skills.SURVIVAL: -1, Skills.ATHLETICS: -1,
	}
	for skill in cases:
		var total := D20Test.for_skill(sheet, skill).get_total_modifier()
		check(total == cases[skill], "%s: %+d" % [skill, total])
	var modifiers := D20Test.for_skill(sheet, Skills.ACROBATICS).get_modifiers()
	var expected: Array[Dictionary] = [
		{"reason": "Destreza", "value": 3}, {"reason": "Proficiência", "value": 2}
	]
	check(modifiers == expected, "com o motivo de cada parte")
	sheet.level = 9
	check(
		D20Test.for_skill(sheet, Skills.ACROBATICS).get_total_modifier() == 7, "cresce com o nível"
	)


func test_skill_can_use_another_attribute() -> void:
	var sheet := create_sheet_as("warrior", "human", {Attributes.STRENGTH: 15})
	sheet.choose_skill(Skills.INTIMIDATION)
	var test := D20Test.for_ability(sheet, Attributes.STRENGTH, Skills.INTIMIDATION)
	check(test.get_total_modifier() == 3 + 2, "Força com Intimidação")
	check(test.title == "Força (Intimidação)", "título: %s" % test.title)


func test_proficiency_is_added_only_once() -> void:
	var sheet := create_sheet_as("rogue", "human", {Attributes.DEXTERITY: 15})
	sheet.choose_skill(Skills.SLEIGHT_OF_HAND)
	var test := D20Test.for_ability(
		sheet, Attributes.DEXTERITY, Skills.SLEIGHT_OF_HAND, "thieves_tools"
	)
	check(test.get_total_modifier() == 3 + 2, "perícia e ferramenta não dobram o bônus")
	test = D20Test.for_ability(sheet, Attributes.DEXTERITY, "", "thieves_tools")
	check(test.get_total_modifier() == 3 + 2, "só a ferramenta já o dá")
	check(test.title == "Destreza (Ferramentas de ladrão)", "título: %s" % test.title)


func test_noisy_armor_hinders_only_stealth() -> void:
	var expected: Dictionary[String, D20Test.Stance] = {
		"warrior": D20Test.Stance.DISADVANTAGE, "cleric": D20Test.Stance.DISADVANTAGE,
		"rogue": D20Test.Stance.NORMAL, "mage": D20Test.Stance.NORMAL,
	}
	for class_id in expected:
		var sheet := create_sheet_as(class_id, "human")
		for skill in Skills.ALL:
			var stance := D20Test.for_skill(sheet, skill).get_stance()
			var right := expected[class_id] if skill == Skills.STEALTH else D20Test.Stance.NORMAL
			check(stance == right, "%s, %s" % [class_id, skill])


func test_passive_scores() -> void:
	var sheet := create_sheet_as("cleric", "elf", {Attributes.WISDOM: 15})
	var perception := D20Test.for_skill(sheet, Skills.PERCEPTION)
	check(perception.get_passive_score() == 10 + 2 + 2, "Percepção passiva do elfo")
	check(D20Test.for_skill(sheet, Skills.INSIGHT).get_passive_score() == 12, "vale para as outras")
	check(D20Test.for_skill(sheet, Skills.STEALTH).get_passive_score() == 10 - 5 + 0, "desvantagem")
	perception.add_advantage("Vigia")
	check(perception.get_passive_score() == 19, "vantagem soma 5")
	perception.add_disadvantage("Neblina")
	check(perception.get_passive_score() == 14, "as duas se anulam")
	var clumsy := create_sheet_as("mage", "human")
	check(
		D20Test.for_skill(clumsy, Skills.PERCEPTION).get_passive_score() == 9,
		"modificador negativo"
	)
