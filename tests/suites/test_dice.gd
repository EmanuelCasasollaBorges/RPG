extends TestSuite
## Motor de dados: expressões, sorteio, histórico e pedidos repetidos.

var _events: Array[GameEvent] = []


func _ready() -> void:
	GameEvents.published.connect(func(event: GameEvent) -> void: _events.append(event))


func test_expressions_are_read() -> void:
	var cases: Dictionary[String, Array] = {
		"1d20+3": [1, 20, 3],
		"2d6+2": [2, 6, 2],
		"3d8": [3, 8, 0],
		"1d20-1": [1, 20, -1],
		"d4": [1, 4, 0],
		"1D100": [1, 100, 0],
		" 2 d 10 + 5 ": [2, 10, 5],
		"100d12-1000": [100, 12, -1000],
	}
	for text in cases:
		var expression := DiceExpression.parse(text)
		check(expression != null, "'%s' é válida" % text)
		if expression != null:
			var parts := [expression.count, expression.sides, expression.modifier]
			check(parts == cases[text], "'%s' foi lida como %s" % [text, parts])
	check(str(DiceExpression.parse("2d6+2")) == "2d6+2", "volta a ser texto")
	check(str(DiceExpression.parse("d20")) == "1d20", "com a quantidade")
	check(str(DiceExpression.parse("1d8-2")) == "1d8-2", "com ajuste negativo")


func test_invalid_expressions_are_refused() -> void:
	for text: String in [
		"", "d", "20", "1d", "1d20+", "1d20++3", "1d20+3+2", "1d20*2", "-1d20", "1.5d6", "umd6",
		"1d20\n", "1d20+1d4", "1d3", "1d7", "1d0", "1d1000", "0d6", "101d6", "9999d6", "1d6+1001",
		"1d6-1001", "99999999999999999999d6",
	]:
		check(DiceExpression.parse(text) == null, "'%s' é recusada" % text)
		check(not DiceExpression.find_problem(text).is_empty(), "'%s' explica o motivo" % text)


func test_every_die_covers_its_faces_evenly() -> void:
	var roller := DiceRoller.new(DiceSource.from_seed(7))
	for sides in DiceExpression.SIDES:
		var counts: Dictionary[int, int] = {}
		for index in 20:
			for value: int in _roll(roller, "100d%d" % sides, "d%d/%d" % [sides, index]).dice:
				counts[value] = counts.get(value, 0) + 1
		check(counts.size() == sides, "d%d: %d valores diferentes" % [sides, counts.size()])
		check(
			counts.keys().min() == 1 and counts.keys().max() == sides,
			"d%d: de 1 a %d" % [sides, sides]
		)
		var expected := 2000.0 / sides
		var tolerance := 5.0 * sqrt(expected)
		for value in counts:
			check(absf(counts[value] - expected) < tolerance, "d%d: %d saiu %d vezes" % [
				sides, value, counts[value]
			])


func test_total_adds_dice_and_modifier() -> void:
	var roller := DiceRoller.new(LoadedDice.new([3, 5, 1]))
	var result := _roll(roller, "3d6+2", "a")
	check(result.dice == [3, 5, 1], "cada dado: %s" % [result.dice])
	check(result.kept == [0, 1, 2], "todos contam")
	check(result.total == 11, "total: %d" % result.total)
	roller.source = LoadedDice.new([1])
	check(_roll(roller, "1d4-3", "b").total == -2, "um total pode ser negativo")


func test_highest_or_lowest_die_is_kept() -> void:
	var roller := DiceRoller.new(LoadedDice.new([17, 5, 17, 5, 9, 9]))
	var high := _roll(roller, "2d20+1", "a", DiceRequest.Keep.HIGHEST)
	check(high.kept == [0] and high.total == 18, "maior: %s" % high.to_dict())
	var low := _roll(roller, "2d20+1", "b", DiceRequest.Keep.LOWEST)
	check(low.kept == [1] and low.total == 6, "menor: %s" % low.to_dict())
	var tie := _roll(roller, "2d20", "c", DiceRequest.Keep.HIGHEST)
	check(tie.kept == [0] and tie.total == 9, "iguais: conta um só")


func test_only_one_die_is_rerolled() -> void:
	var cases: Array[Array] = [
		# Valores sorteados, dados no fim, posição do que foi rolado de novo.
		[[1, 14], [14], 0, "1d20"],
		[[1, 1], [1], 0, "1d20"],
		[[13, 1, 20], [13, 20], 1, "2d20"],
		[[1, 1, 8], [8, 1], 0, "2d20"],
		[[2, 3], [2, 3], -1, "2d20"],
	]
	for index in cases.size():
		var values: Array[int] = []
		values.assign(cases[index][0])
		var roller := DiceRoller.new(LoadedDice.new(values))
		var request := _create_request(cases[index][3], "r")
		request.rerolls_one = true
		var result := roller.roll(request)
		check(result.dice == cases[index][1], "%s vira %s" % [values, result.dice])
		check(result.rerolled == cases[index][2], "posição %d" % result.rerolled)
	var plain := DiceRoller.new(LoadedDice.new([1, 20]))
	check(_roll(plain, "1d20", "a").total == 1, "sem a regra, o 1 vale")


func test_a_request_is_rolled_once() -> void:
	var dice := LoadedDice.new([4, 19])
	var roller := DiceRoller.new(dice)
	_events.clear()
	var first := _roll(roller, "1d20", "same")
	var second := _roll(roller, "1d20+5", "same")
	check(first == second, "o mesmo pedido devolve o mesmo resultado")
	check(dice.count == 1, "nenhum dado a mais")
	check(roller.get_history().size() == 1, "uma linha no histórico")
	check(_count_rolls() == 1, "um só evento")
	check(_roll(roller, "1d20", "other").total == 19, "outro pedido rola de novo")


func test_history_tells_who_rolled() -> void:
	var roller := DiceRoller.new(LoadedDice.new([12]))
	_events.clear()
	var request := DiceRequest.new("x", DiceExpression.parse("1d20+3"), "Ana", 2)
	request.purpose = "Percepção"
	roller.roll(request)
	var entry := roller.get_history()[0]
	check(entry.character == "Ana" and entry.player == 2, "responsável")
	check(entry.purpose == "Percepção" and entry.expression == "1d20+3", "o que foi rolado")
	var event: GameEvent = _events[-1]
	check(event.type == GameEvent.DICE_ROLLED, "publicado na central")
	check(event.data.character == "Ana" and event.data.total == 15, "com os mesmos dados")
	check(event.data == entry.to_dict(), "idênticos ao histórico")
	var history := roller.get_history()
	history.clear()
	check(roller.get_history().size() == 1, "quem lê o histórico não o altera")


func test_results_cannot_be_changed() -> void:
	var result := _roll(DiceRoller.new(LoadedDice.new([2])), "1d20", "a")
	result.total = 20
	check(result.total == 2, "o total não muda")
	check(result.dice.is_read_only() and result.to_dict().is_read_only(), "nem os dados")


func test_same_seed_repeats_the_sequence() -> void:
	var sequences: Array[Array] = []
	for number: int in [42, 42, 43]:
		var roller := DiceRoller.new(DiceSource.from_seed(number))
		sequences.append(_roll(roller, "20d20", "a").dice)
	check(sequences[0] == sequences[1], "mesma semente, mesmos valores")
	check(sequences[0] != sequences[2], "outra semente, outros valores")
	var free := [DiceSource.new(), DiceSource.new()].map(func(source: DiceSource) -> Array:
		return _roll(DiceRoller.new(source), "20d20", "a").dice
	)
	check(free[0] != free[1], "sem semente, cada partida é diferente")


func _create_request(text: String, id: String) -> DiceRequest:
	return DiceRequest.new(id, DiceExpression.parse(text), "Ana", 0)


func _roll(
	roller: DiceRoller, text: String, id: String, keep := DiceRequest.Keep.ALL
) -> DiceRoll:
	var request := _create_request(text, id)
	request.keep = keep
	return roller.roll(request)


func _count_rolls() -> int:
	return _events.filter(
		func(event: GameEvent) -> bool: return event.type == GameEvent.DICE_ROLLED
	).size()
