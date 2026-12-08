class_name Loadout
## Ataques que alguém tem com as armas que leva.


## Com a outra mão livre, a arma que aceita as duas mãos as usa.
static func get_strikes(sheet: CharacterSheet) -> Array[Strike]:
	var weapons: Array[String] = [sheet.equipment.get_item(Equipment.MAIN_HAND).id]
	for item_id in sheet.character_class.starting_items:
		if not ItemCatalog.find(item_id).weapon.is_empty():
			weapons.append(item_id)
	var strikes: Array[Strike] = []
	for weapon in weapons:
		strikes.append(Strike.from_weapon(sheet, weapon, not sheet.equipment.has_shield()))
		if not Weapons.find(weapon).thrown.is_empty():
			strikes.append(Strike.from_weapon(sheet, weapon, false, true))
	return strikes
