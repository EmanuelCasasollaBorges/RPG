class_name Attack
extends RefCounted
## Um ataque à espera dos dados: a rolagem contra a classe de armadura e o dano, se acertar.
##
## Só calcula. Quem ataca quem, de onde e em que turno é assunto do combate. Crie um para cada
## ataque, porque as vantagens ficam guardadas nele.

## Rolagem contra a classe de armadura. Um 1 natural sempre erra, e um 20 natural sempre acerta.
var test: D20Test

## Dados do dano, já com o ajuste, ou `null` se ele for fixo.
var _dice: DiceExpression
var _fixed_damage := 0
var _damage_type: String


## Ataque de quem não tem ficha, como um animal: some a `test` o bônus dele. `damage` é uma
## expressão como "2d4+2" ou um número.
func _init(character_name: String, title: String, damage: String, damage_type: String) -> void:
	test = D20Test.new(character_name, title)
	test.is_decided_by_naturals = true
	_damage_type = damage_type
	if damage.is_valid_int():
		_fixed_damage = damage.to_int()
	else:
		_dice = DiceExpression.parse(damage)


## Ataque de um personagem com uma arma do catálogo, ou sem nenhuma. O mesmo atributo entra no ataque
## e no dano, e a proficiência, só no ataque. O golpe da outra mão, com `is_off_hand`, não soma o
## atributo ao dano, a menos que ele seja negativo.
static func with_weapon(
	sheet: CharacterSheet, weapon: String, uses_two_hands := false, is_off_hand := false
) -> Attack:
	var data := Weapons.find(weapon)
	var attribute := Weapons.get_attribute(weapon, sheet)
	var modifier := sheet.get_modifier(attribute)
	var extra := mini(modifier, 0) if is_off_hand else modifier
	var damage := str(Weapons.UNARMED_DAMAGE + extra)
	if not data.is_empty():
		var is_stronger: bool = uses_two_hands and not data.versatile.is_empty()
		extra += data.bonus
		damage = data.versatile if is_stronger else data.damage
		damage += "%+d" % extra if extra != 0 else ""
	var attack := Attack.new(
		sheet.character_name, Weapons.get_title(weapon), damage, data.get("type", Damage.BLUDGEONING)
	)
	attack.test.rerolls_one = sheet.race.is_lucky
	attack.test.add_modifier(Attributes.NAMES[attribute], modifier)
	if Weapons.is_proficient(weapon, sheet):
		attack.test.add_modifier(D20Test.PROFICIENCY, sheet.get_proficiency_bonus())
	if data.get("bonus", 0) > 0:
		attack.test.add_modifier("Arma mágica", data.bonus)
	if data.get("heavy", false) and sheet.race.size == BodySize.SMALL:
		attack.test.add_disadvantage("Arma pesada")
	attack.test.add_armor_penalty(sheet, attribute)
	return attack


## Dano em texto, como "1d8+3 cortante".
func get_damage_text() -> String:
	var amount := str(_fixed_damage) if _dice == null else str(_dice)
	return "%s %s" % [amount, Damage.NAMES[_damage_type]]


## Média do dano de um acerto comum.
func get_average_damage() -> float:
	if _dice == null:
		return maxf(_fixed_damage, 0.0)
	return maxf(_dice.count * (_dice.sides + 1) / 2.0 + _dice.modifier, 0.0)


## Rola contra a classe de armadura. Acertou se `is_success`.
func roll(
	roller: DiceRoller, id: String, armor_class: int, player := DiceRequest.NO_PLAYER
) -> D20Result:
	return test.roll(roller, id, player, armor_class)


## Verdadeiro se o acerto é crítico: com um 20 natural ou contra quem não pode se defender, como diz
## `Conditions.is_helpless`.
static func is_critical(result: D20Result, is_target_helpless := false) -> bool:
	return result.is_success and (result.natural == 20 or is_target_helpless)


## Rola o dano de um acerto. O crítico dobra os dados, mas não o ajuste.
func roll_damage(
	roller: DiceRoller, id: String, has_critical := false, player := DiceRequest.NO_PLAYER
) -> Damage:
	if _dice == null:
		return Damage.new(_fixed_damage, _damage_type, has_critical)
	var dice := _dice.with_double_dice() if has_critical else _dice
	var request := DiceRequest.new(id, dice, test.character, player)
	request.purpose = "Dano: %s" % test.title
	return Damage.new(roller.roll(request).total, _damage_type, has_critical)
