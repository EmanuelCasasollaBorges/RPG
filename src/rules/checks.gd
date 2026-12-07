class_name Checks
## Dificuldades, testes em grupo e disputas.

const VERY_EASY := 5
const EASY := 10
const MEDIUM := 15
const HARD := 20
const VERY_HARD := 25
const NEARLY_IMPOSSIBLE := 30

const _DIFFICULTY_NAMES: Dictionary[int, String] = {
	NEARLY_IMPOSSIBLE: "quase impossível",
	VERY_HARD: "muito difícil",
	HARD: "difícil",
	MEDIUM: "média",
	EASY: "fácil",
}


## Nome da faixa em que a dificuldade está: 15 é média, e 17 também.
static func get_difficulty_name(difficulty: int) -> String:
	for limit in _DIFFICULTY_NAMES:
		if difficulty >= limit:
			return _DIFFICULTY_NAMES[limit]
	return "muito fácil"


## O grupo passa se ao menos metade passar.
static func is_group_success(results: Array[D20Result]) -> bool:
	var count := results.reduce(
		func(sum: int, result: D20Result) -> int: return sum + int(result.is_success), 0
	) as int
	return not results.is_empty() and count * 2 >= results.size()


## Quem vence a disputa, ou `null` no empate, em que tudo fica como estava.
static func get_contest_winner(first: D20Result, second: D20Result) -> D20Result:
	if first.total == second.total:
		return null
	return first if first.total > second.total else second
