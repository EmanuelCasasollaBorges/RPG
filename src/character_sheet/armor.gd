class_name Armor
## Armaduras e o cálculo da classe de armadura.

const LIGHT := "light"
const MEDIUM := "medium"
const HEAVY := "heavy"
const SHIELD := "shield"

const UNARMORED_CLASS := 10
const SHIELD_BONUS := 2
## Quanto da Destreza a armadura média aproveita.
const MEDIUM_DEXTERITY_LIMIT := 2
## Quanto a armadura pesada atrasa quem não tem força para ela, em pés.
const SLOWDOWN := 10

## Categoria, valor base, Força exigida e se atrapalha quem quer passar despercebido.
const TABLE: Dictionary[String, Dictionary] = {
	"padded": {"category": LIGHT, "base": 11, "strength": 0, "is_noisy": true},
	"leather": {"category": LIGHT, "base": 11, "strength": 0, "is_noisy": false},
	"studded_leather": {"category": LIGHT, "base": 12, "strength": 0, "is_noisy": false},
	"hide": {"category": MEDIUM, "base": 12, "strength": 0, "is_noisy": false},
	"chain_shirt": {"category": MEDIUM, "base": 13, "strength": 0, "is_noisy": false},
	"scale_mail": {"category": MEDIUM, "base": 14, "strength": 0, "is_noisy": true},
	"breastplate": {"category": MEDIUM, "base": 14, "strength": 0, "is_noisy": false},
	"half_plate": {"category": MEDIUM, "base": 15, "strength": 0, "is_noisy": true},
	"ring_mail": {"category": HEAVY, "base": 14, "strength": 0, "is_noisy": true},
	"chain_mail": {"category": HEAVY, "base": 16, "strength": 13, "is_noisy": true},
	"splint": {"category": HEAVY, "base": 17, "strength": 15, "is_noisy": true},
	"plate": {"category": HEAVY, "base": 18, "strength": 15, "is_noisy": true},
}


## Classe de armadura de quem usa a armadura, ou nenhuma, se `armor` for vazio.
static func get_class_for(armor: String, dexterity_modifier: int, has_shield: bool) -> int:
	var shield := SHIELD_BONUS if has_shield else 0
	if armor.is_empty():
		return UNARMORED_CLASS + dexterity_modifier + shield
	var row := TABLE[armor]
	match row.category:
		MEDIUM:
			dexterity_modifier = mini(dexterity_modifier, MEDIUM_DEXTERITY_LIMIT)
		HEAVY:
			dexterity_modifier = 0
	return row.base + dexterity_modifier + shield


static func is_noisy(armor: String) -> bool:
	return not armor.is_empty() and TABLE[armor].is_noisy


## Verdadeiro se a armadura pesa demais para quem tem essa Força.
static func is_too_heavy(armor: String, strength: int) -> bool:
	return not armor.is_empty() and strength < TABLE[armor].strength
