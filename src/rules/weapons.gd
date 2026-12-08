class_name Weapons
## Armas que combinam com cada classe, e o golpe sem arma. As demais virão com o inventário.

const SIMPLE := "simple"
const MARTIAL := "martial"
## Todos sabem lutar sem arma.
const UNARMED := "unarmed"

const UNARMED_DAMAGE := 1

## `dice` é o dano com uma das mãos, e `two_handed`, se existir, com as duas. Uma arma ágil, com
## `is_finesse`, usa Força ou Destreza. `range` é a distância normal e a longa, em pés: de uma arma
## de tiro, com `is_ranged`, ou de uma que também se arremessa. `art` é o desenho dela na mão de
## alguém.
const TABLE: Dictionary[String, Dictionary] = {
	"unarmed": {
		"name": "Golpe desarmado", "category": UNARMED, "type": Damage.BLUDGEONING,
	},
	"dagger": {
		"name": "Adaga", "category": SIMPLE, "dice": "1d4", "art": "dagger", "type": Damage.PIERCING,
		"is_finesse": true, "range": [20, 60], "projectile": "dagger",
	},
	"handaxe": {
		"name": "Machadinha", "category": SIMPLE, "dice": "1d6", "art": "axe", "type": Damage.SLASHING,
		"range": [20, 60], "projectile": "handaxe",
	},
	"javelin": {
		"name": "Azagaia", "category": SIMPLE, "dice": "1d6", "type": Damage.PIERCING,
		"range": [30, 120], "projectile": "javelin",
	},
	"mace": {"name": "Maça", "category": SIMPLE, "dice": "1d6", "art": "mace", "type": Damage.BLUDGEONING},
	"quarterstaff": {
		"name": "Bordão", "category": SIMPLE, "dice": "1d6", "art": "staff", "type": Damage.BLUDGEONING,
		"two_handed": "1d8",
	},
	"light_crossbow": {
		"name": "Besta leve", "category": SIMPLE, "dice": "1d8", "art": "crossbow", "type": Damage.PIERCING,
		"is_ranged": true, "range": [80, 320], "projectile": "bolt",
	},
	"shortbow": {
		"name": "Arco curto", "category": SIMPLE, "dice": "1d6", "art": "bow", "type": Damage.PIERCING,
		"is_ranged": true, "range": [80, 320], "projectile": "arrow",
	},
	"longsword": {
		"name": "Espada longa", "category": MARTIAL, "dice": "1d8", "art": "sword", "type": Damage.SLASHING,
		"two_handed": "1d10",
	},
	"shortsword": {
		"name": "Espada curta", "category": MARTIAL, "dice": "1d6", "art": "sword", "type": Damage.PIERCING,
		"is_finesse": true,
	},
}


## Atributo com que o personagem usa a arma: Força de perto, Destreza de longe e, com uma arma ágil,
## o maior dos dois.
static func get_attribute(weapon: String, sheet: CharacterSheet) -> String:
	var row := TABLE[weapon]
	var strength := sheet.get_modifier(Attributes.STRENGTH)
	var is_better := sheet.get_modifier(Attributes.DEXTERITY) > strength
	if row.get("is_ranged", false) or (row.get("is_finesse", false) and is_better):
		return Attributes.DEXTERITY
	return Attributes.STRENGTH


static func is_proficient(weapon: String, sheet: CharacterSheet) -> bool:
	var category: String = TABLE[weapon].category
	return category == UNARMED or sheet.has_weapon(weapon, category)
