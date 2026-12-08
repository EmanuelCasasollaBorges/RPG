extends TestSuite
## Um teste em andamento: quem assume, quem ajuda e quem rola.

var _dice := LoadedDice.new()


func test_first_volunteer_leads() -> void:
	var session := _create(3)
	check(session.leader == CheckSession.NOBODY, "ninguém assumiu ainda")
	check(session.roll(0) == null, "sem assumir, ninguém rola")
	check(session.lead(1), "J2 assume")
	check(not session.lead(0) and not session.lead(1), "e mais ninguém")
	check(session.roll(0) == null, "só J2 rola")
	check(session.roll(1) != null and session.is_resolved(), "J2 rola, e acabou")
	check(session.roll(1) == null and session.get_results().size() == 1, "uma vez só")


func test_help_gives_advantage_once() -> void:
	_dice.load_values([3, 15])
	var session := _create(4)
	check(not session.help(0), "não há a quem ajudar")
	session.lead(0)
	check(not session.help(0), "ninguém ajuda a si mesmo")
	check(session.help(2), "J3 ajuda")
	check(not session.help(1) and session.helper == 2, "um só ajudante")
	var result := session.roll(0)
	check(result.dice == [3, 15] and result.natural == 15, "com vantagem")
	check(result.advantages == ["Ajuda de C"], "e o nome de quem ajudou: %s" % [result.advantages])
	check(session.is_success(), "passou")


func test_help_depends_on_the_check_and_on_the_moment() -> void:
	var session := _create(2)
	session.allows_help = false
	session.lead(0)
	check(not session.help(1), "nem todo teste aceita ajuda")

	session = _create(2)
	session.lead(0)
	session.roll(0)
	check(not session.help(1), "depois de rolar, é tarde")


func test_who_cannot_try_cannot_help() -> void:
	var tests := _create_tests(3)
	tests.erase(2)
	# J2 já gastou a chance dele, mas saberia tentar.
	var session := CheckSession.new("a", DiceRoller.new(_dice), tests, [0] as Array[int], 10)
	session.allows_help = true
	check(not session.lead(1) and not session.lead(2), "nenhum dos dois assume")
	session.lead(0)
	check(not session.help(2), "quem não saberia tentar não ajuda")
	check(session.help(1), "quem já tentou pode ajudar")


func test_group_waits_for_everyone() -> void:
	_dice.load_values([18, 2, 15, 1])
	var session := _create(4)
	session.is_group = true
	check(not session.lead(0), "em grupo, ninguém assume")
	for player: int in [2, 0, 3]:
		check(session.roll(player) != null, "cada um rola o seu")
		check(not session.is_resolved() and not session.is_success(), "ainda falta gente")
	check(session.roll(2) == null, "ninguém rola duas vezes")
	session.roll(1)
	check(session.is_resolved() and session.is_success(), "metade basta")
	check(session.get_results()[0].player == 2, "na ordem em que saíram")


func test_solo_group_check_is_a_plain_check() -> void:
	for value: int in [9, 12]:
		_dice.load_values([value])
		var session := _create(1)
		session.is_group = true
		session.roll(0)
		check(session.is_success() == (value == 12), "sozinho, vale o próprio dado: %d" % value)


func _create(count: int) -> CheckSession:
	var tests := _create_tests(count)
	var session := CheckSession.new("a", DiceRoller.new(_dice), tests, tests.keys(), 10)
	session.allows_help = true
	return session


## Um mago humano por jogador, de nome A a D, sem modificador na Destreza.
func _create_tests(count: int) -> Dictionary[int, D20Test]:
	var tests: Dictionary[int, D20Test] = {}
	for player in count:
		var sheet := create_sheet_as("mage", "human", {Attributes.DEXTERITY: 9})
		sheet.character_name = "ABCD"[player]
		tests[player] = D20Test.for_ability(sheet, Attributes.DEXTERITY)
	return tests
