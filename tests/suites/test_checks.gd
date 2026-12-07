extends TestSuite
## Testes de habilidade e de resistência, vantagens, testes em grupo e disputas.

var _dice := LoadedDice.new()
var _roller := DiceRoller.new(_dice)
var _count := 0


func test_difficulty_must_be_reached() -> void:
	var sheet := create_sheet_as("warrior", "human", {Attributes.STRENGTH: 15})
	var test := D20Test.for_ability(sheet, Attributes.STRENGTH)
	check(_roll(test, [12], 15).is_success, "igualar basta")
	check(not _roll(test, [11], 15).is_success, "um a menos, não")
	var names: Dictionary[int, String] = {
		1: "muito fácil", 5: "muito fácil", 9: "muito fácil", 10: "fácil", 12: "fácil", 15: "média",
		20: "difícil", 24: "difícil", 25: "muito difícil", 30: "quase impossível",
		35: "quase impossível",
	}
	for difficulty in names:
		var text := Checks.get_difficulty_name(difficulty)
		check(text == names[difficulty], "%d: %s" % [difficulty, text])


func test_negative_modifier_lowers_the_total() -> void:
	var sheet := create_sheet_as("mage", "elf")
	var result := _roll(D20Test.for_skill(sheet, Skills.ATHLETICS), [10], 10)
	check(result.total == 9 and not result.is_success, "10 - 1 não chega a 10")
	result = _roll(D20Test.for_skill(sheet, Skills.ATHLETICS), [1], 5)
	check(result.total == 0, "o total pode ficar abaixo do menor dado")


func test_natural_rolls_decide_nothing_in_checks_and_saves() -> void:
	var strong := create_sheet_as("warrior", "human", {Attributes.STRENGTH: 15})
	var weak := create_sheet_as("mage", "human")
	for is_save: bool in [false, true]:
		var name_of_kind := "resistência" if is_save else "habilidade"
		var lucky := _roll(_create(weak, Attributes.STRENGTH, is_save), [20], 25)
		check(
			lucky.natural == 20 and not lucky.is_success,
			"%s: 20 natural pode falhar" % name_of_kind
		)
		var unlucky := _roll(_create(strong, Attributes.STRENGTH, is_save), [1], 4)
		check(
			unlucky.natural == 1 and unlucky.is_success, "%s: 1 natural pode passar" % name_of_kind
		)


func test_advantage_and_disadvantage() -> void:
	var sheet := create_sheet_as("mage", "human")
	var test := D20Test.for_skill(sheet, Skills.ARCANA)
	test.add_advantage("Livros")
	test.add_advantage("Ajuda")
	var result := _roll(test, [7, 16], 15)
	check(result.dice == [7, 16] and result.natural == 16, "vantagem usa o maior de dois")
	check(result.is_success and result.advantages == ["Livros", "Ajuda"], "e guarda os motivos")

	test = D20Test.for_skill(sheet, Skills.ARCANA)
	test.add_disadvantage("Pressa")
	result = _roll(test, [16, 7], 15)
	check(result.dice == [16, 7] and result.natural == 7, "desvantagem usa o menor")

	test.add_advantage("Ajuda")
	result = _roll(test, [16], 15)
	check(result.dice == [16], "as duas se anulam: um só dado")
	test.add_advantage("Livros")
	test.add_advantage("Luz")
	check(test.get_stance() == D20Test.Stance.NORMAL, "três contra uma ainda se anulam")
	check(result.stance == D20Test.Stance.NORMAL, "o resultado registra")


func test_saving_throws_for_all_attributes() -> void:
	var sheet := create_sheet_as("cleric", "human", {Attributes.WISDOM: 15})
	var expected: Dictionary[String, int] = {
		Attributes.STRENGTH: -1, Attributes.DEXTERITY: -1, Attributes.CONSTITUTION: -1,
		Attributes.INTELLIGENCE: -1, Attributes.WISDOM: 3 + 2, Attributes.CHARISMA: -1 + 2,
	}
	for attribute in expected:
		var test := D20Test.for_save(sheet, attribute)
		check(test.get_total_modifier() == expected[attribute], "%s" % [test.get_modifiers()])
		check(test.title == "Resistência de %s" % Attributes.NAMES[attribute], test.title)


func test_races_resist_what_they_know() -> void:
	var expected: Dictionary[String, String] = {
		"human": "", "elf": "charm", "dwarf": "poison", "halfling": "fear"
	}
	for race_id in expected:
		for threat: String in ["", "charm", "poison", "fear"]:
			var sheet := create_sheet_as("mage", race_id)
			var test := D20Test.for_save(sheet, Attributes.WISDOM, threat)
			var has_advantage := test.get_stance() == D20Test.Stance.ADVANTAGE
			var is_expected := not threat.is_empty() and threat == expected[race_id]
			check(has_advantage == is_expected, "%s contra '%s'" % [race_id, threat])


func test_halfling_rerolls_one() -> void:
	var sheet := create_sheet_as("rogue", "halfling")
	var result := _roll(D20Test.for_skill(sheet, Skills.HISTORY), [1, 18], 15)
	check(result.natural == 18 and result.rerolled == 0, "o 1 é rolado de novo")
	result = _roll(D20Test.for_skill(sheet, Skills.HISTORY), [1, 1], 15)
	check(result.natural == 1, "e vale o segundo, mesmo que seja outro 1")
	var helped := D20Test.for_skill(sheet, Skills.HISTORY)
	helped.add_advantage("Ajuda")
	result = _roll(helped, [1, 1, 14], 15)
	check(result.dice == [14, 1] and result.natural == 14, "com vantagem, só um dos dados")
	var human := create_sheet_as("rogue", "human")
	check(_roll(D20Test.for_skill(human, Skills.HISTORY), [1], 15).natural == 1, "o humano, não")


func test_result_explains_itself_and_cannot_change() -> void:
	var sheet := create_sheet("Íris")
	var result := _roll(D20Test.for_skill(sheet, Skills.PERCEPTION), [13], 15, 2)
	var data := result.to_dict()
	var sum: int = result.natural
	for modifier: Dictionary in result.modifiers:
		sum += modifier.value
	check(sum == result.total, "as partes somam o total")
	check(data.character == "Íris" and data.player == 2, "de quem foi")
	check(data.title == "Sabedoria (Percepção)" and data.difficulty == 15, "o que foi")
	check(PlainData.is_plain(data), "pode ser gravado ou enviado")
	check(data.is_read_only() and data.modifiers.is_read_only(), "e não pode ser alterado")
	check(_roller.get_history().back().request == result.id, "está no histórico dos dados")


func test_same_request_never_rolls_again() -> void:
	var sheet := create_sheet_as("mage", "human")
	_dice.load_values([4, 19])
	var first := D20Test.for_skill(sheet, Skills.ARCANA).roll(_roller, "repetido", 0, 15)
	var second := D20Test.for_skill(sheet, Skills.ARCANA).roll(_roller, "repetido", 0, 15)
	check(first.to_dict() == second.to_dict(), "o mesmo pedido, o mesmo resultado")


func test_group_passes_with_half() -> void:
	var sheet := create_sheet_as("mage", "human", {Attributes.DEXTERITY: 9})
	# Valores do d20 de cada um, contra 10 e sem modificador, e se o grupo passa.
	var cases: Array[Array] = [
		[[10], true], [[9], false], [[10, 9], true], [[9, 9], false], [[10, 9, 9], false],
		[[10, 10, 9], true], [[10, 10, 9, 9], true], [[10, 9, 9, 9], false], [[20, 1, 1, 1], false],
	]
	for case in cases:
		var results: Array[D20Result] = []
		for value: int in case[0]:
			results.append(_roll(D20Test.for_ability(sheet, Attributes.DEXTERITY), [value], 10))
		check(Checks.is_group_success(results) == case[1], "%s" % [case])
	check(not Checks.is_group_success([] as Array[D20Result]), "sem ninguém, ninguém passa")


func test_contest_goes_to_the_highest_total() -> void:
	var strong := create_sheet_as("warrior", "human", {Attributes.STRENGTH: 15})
	var weak := create_sheet_as("mage", "human")
	var first := _roll(D20Test.for_skill(strong, Skills.ATHLETICS), [10])
	var second := _roll(D20Test.for_skill(weak, Skills.ATHLETICS), [12])
	check(Checks.get_contest_winner(first, second) == first, "13 contra 11")
	check(Checks.get_contest_winner(second, first) == first, "em qualquer ordem")
	second = _roll(D20Test.for_skill(weak, Skills.ATHLETICS), [14])
	check(Checks.get_contest_winner(first, second) == null, "no empate, nada muda")
	check(not first.is_success, "sem dificuldade, ninguém passa nem falha sozinho")


func _create(sheet: CharacterSheet, attribute: String, is_save: bool) -> D20Test:
	if is_save:
		return D20Test.for_save(sheet, attribute)
	return D20Test.for_ability(sheet, attribute)


func _roll(
	test: D20Test, values: Array[int], difficulty := D20Result.NO_DIFFICULTY, player := 0
) -> D20Result:
	_dice.load_values(values)
	_count += 1
	return test.roll(_roller, "teste %d" % _count, player, difficulty)
