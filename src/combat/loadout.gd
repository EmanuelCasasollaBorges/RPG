class_name Loadout
## Armas que cada classe leva para a luta enquanto não há inventário, entre as iniciais do SRD.

## Arma e, se for o caso, o arremesso dela.
const _WEAPONS: Dictionary[String, Array] = {
	"warrior": ["longsword", "handaxe"],
	"mage": ["quarterstaff", "light_crossbow"],
	"rogue": ["shortsword", "shortbow", "dagger"],
	"cleric": ["mace", "javelin"],
}


static func get_weapons(sheet: CharacterSheet) -> Array:
	return _WEAPONS[sheet.character_class.id]


## Ataques possíveis com as armas da classe. Sem escudo, a arma que aceita as duas mãos as usa.
static func get_strikes(sheet: CharacterSheet) -> Array[Strike]:
	var strikes: Array[Strike] = []
	for weapon: String in get_weapons(sheet):
		var row := Weapons.TABLE[weapon]
		strikes.append(Strike.from_weapon(sheet, weapon, not sheet.character_class.has_shield))
		if row.has("range") and not row.get("is_ranged", false):
			strikes.append(Strike.from_weapon(sheet, weapon, false, true))
	return strikes
