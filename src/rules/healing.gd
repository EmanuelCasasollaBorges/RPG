class_name Healing
## Dados de uma cura. Quem está sob certas magias recupera sempre o máximo.


static func roll(
	roller: DiceRoller, id: String, dice: String, character: String, player: int, purpose: String,
	target: Vitality
) -> int:
	var expression := DiceExpression.parse(dice)
	if target.boons.is_any("max_healing"):
		return maxi(expression.count * expression.sides + expression.modifier, 0)
	var request := DiceRequest.new(id, expression, character, player)
	request.purpose = purpose
	return maxi(roller.roll(request).total, 0)
