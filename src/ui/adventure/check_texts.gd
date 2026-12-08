class_name CheckTexts
## Textos de um teste, iguais na janela e no diário.


## A conta, como "14 + 3 = 17".
static func get_sum(natural: int, total: int) -> String:
	return "%d %s = %d" % [natural, get_signed(total - natural), total]


## Um ajuste, como "+ 3" ou "− 1".
static func get_signed(value: int) -> String:
	return "+ %d" % value if value >= 0 else "− %d" % -value


## O que é rolado e contra o quê.
static func get_rule(title: String, is_group: bool, difficulty: int, is_secret: bool) -> String:
	var rule := "%s do grupo" % title if is_group else title
	if is_secret:
		return "%s · Dificuldade secreta" % rule
	return "%s · Dificuldade %d, %s" % [
		rule, difficulty, Checks.get_difficulty_name(difficulty)
	]


## Conta de um personagem no diário, como "Íris: 14 + 3 = 17, com vantagem". `result` tem os campos
## de `D20Result`.
static func get_entry(result: Dictionary) -> String:
	var text := "%s: %s" % [result.character, get_sum(result.dice[result.kept], result.total)]
	match result.stance:
		D20Test.Stance.ADVANTAGE:
			return "%s, com vantagem" % text
		D20Test.Stance.DISADVANTAGE:
			return "%s, com desvantagem" % text
	return text
