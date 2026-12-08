class_name Attack
extends RefCounted
## Um ataque à espera dos dados: a rolagem contra a classe de armadura e o dano, se acertar.
##
## Só calcula. Quem ataca quem, de onde e em que turno é assunto do combate. Crie um para cada
## ataque, porque as vantagens ficam guardadas nele.

const _ARCHERY_BONUS := 2
const _DUELING_BONUS := 2
const _GREAT_WEAPON_REROLL := 2

## Rolagem contra a classe de armadura. Um 1 natural sempre erra, e um 20 natural sempre acerta.
var test: D20Test

## Dados do dano, já com o ajuste, ou `null` se ele for fixo.
var _dice: DiceExpression
var _fixed_damage := 0
var _damage_type: String
## Dados de dano que derem até este valor são rolados de novo, uma vez.
var _rerolls_up_to := 0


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
	var style := sheet.growth.style
	var has_full_damage := not is_off_hand or style == Growth.TWO_WEAPONS
	var extra := modifier if has_full_damage else mini(modifier, 0)
	var damage := str(Weapons.UNARMED_DAMAGE + extra)
	var is_held_in_both := false
	if not data.is_empty():
		# Quem duela prefere uma mão só: o bônus do estilo rende mais que o dado maior.
		var is_stronger: bool = (
			uses_two_hands and not data.versatile.is_empty() and style != Growth.DUELING
		)
		is_held_in_both = data.two_handed or is_stronger
		if style == Growth.DUELING and _is_duel(sheet, data, is_off_hand):
			extra += _DUELING_BONUS
		extra += data.bonus
		damage = data.versatile if is_stronger else data.damage
		damage += "%+d" % extra if extra != 0 else ""
	var attack := Attack.new(
		sheet.character_name, Weapons.get_title(weapon), damage, data.get("type", Damage.BLUDGEONING)
	)
	var is_shot: bool = not data.is_empty() and not data.range.is_empty()
	if style == Growth.GREAT_WEAPON and is_held_in_both and not is_shot:
		attack._rerolls_up_to = _GREAT_WEAPON_REROLL
	attack.test.rerolls_one = sheet.race.is_lucky
	attack.test.add_modifier(Attributes.NAMES[attribute], modifier)
	if style == Growth.ARCHERY and is_shot:
		attack.test.add_modifier("Arquearia", _ARCHERY_BONUS)
	if Weapons.is_proficient(weapon, sheet):
		attack.test.add_modifier(D20Test.PROFICIENCY, sheet.get_proficiency_bonus())
	if data.get("bonus", 0) > 0:
		attack.test.add_modifier("Arma mágica", data.bonus)
	if data.get("heavy", false) and sheet.race.size == BodySize.SMALL:
		attack.test.add_disadvantage("Arma pesada")
	attack.test.add_armor_penalty(sheet, attribute)
	return attack


## Uma arma de perto em uma só mão, e nenhuma na outra.
static func _is_duel(sheet: CharacterSheet, weapon: Dictionary, is_off_hand: bool) -> bool:
	var other := sheet.equipment.get_item(Equipment.OFF_HAND)
	return (
		weapon.range.is_empty() and not weapon.two_handed and not is_off_hand
		and (other == null or other.weapon.is_empty())
	)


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
## `Conditions.is_helpless`. `lowest` é o menor valor do dado que já serve.
static func is_critical(result: D20Result, is_target_helpless := false, lowest := 20) -> bool:
	return result.is_success and (result.natural >= lowest or is_target_helpless)


## Rola o dano de um acerto. O crítico dobra os dados, mas não o ajuste.
func roll_damage(
	roller: DiceRoller, id: String, has_critical := false, player := DiceRequest.NO_PLAYER
) -> Damage:
	if _dice == null:
		return Damage.new(_fixed_damage, _damage_type, has_critical)
	var dice := _dice.with_double_dice() if has_critical else _dice
	var request := DiceRequest.new(id, dice, test.character, player)
	request.purpose = "Dano: %s" % test.title
	request.rerolls_up_to = _rerolls_up_to
	return Damage.new(roller.roll(request).total, _damage_type, has_critical)
