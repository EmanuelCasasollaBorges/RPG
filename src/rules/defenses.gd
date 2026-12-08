class_name Defenses
extends RefCounted
## Tipos de dano que uma criatura sofre menos, mais ou nada.

var resistances: Array[String] = []
var vulnerabilities: Array[String] = []
var immunities: Array[String] = []


static func for_sheet(sheet: CharacterSheet) -> Defenses:
	var defenses := Defenses.new()
	defenses.resistances = (
		sheet.race.damage_resistances + sheet.equipment.list_all("resistances")
	)
	defenses.immunities = sheet.equipment.list_all("immunities")
	return defenses


## Quanto do dano chega. Primeiro a resistência, pela metade e arredondada para baixo; depois a
## vulnerabilidade, em dobro. Ter a mesma duas vezes não muda nada. Qualquer outro ajuste vem antes,
## no próprio `Damage`.
func get_final(damage: Damage, resists_everything := false) -> int:
	if damage.type in immunities:
		return 0
	var amount := damage.amount
	if resists_everything or damage.type in resistances:
		@warning_ignore("integer_division")
		amount = amount / 2
	if damage.type in vulnerabilities:
		amount *= 2
	return amount
