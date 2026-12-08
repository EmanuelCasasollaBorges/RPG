class_name Armor
## Classe de armadura e o que a armadura atrapalha. Os itens vêm do `ItemCatalog`.

const LIGHT := "light"
const MEDIUM := "medium"
const HEAVY := "heavy"
const SHIELD := "shield"

const UNARMORED_CLASS := 10
## Quanto da Destreza a armadura média aproveita.
const MEDIUM_DEXTERITY_LIMIT := 2
## Quanto a armadura pesada atrasa quem não tem força para ela, em pés.
const SLOWDOWN := 10


## Classe de armadura com o equipamento.
static func get_class_for(equipment: Equipment, dexterity_modifier: int) -> int:
	var total := equipment.get_bonus("armor_class")
	if equipment.has_shield():
		total += equipment.get_item(Equipment.OFF_HAND).shield.armor_class
	var armor := _get_armor(equipment)
	if armor.is_empty():
		return UNARMORED_CLASS + dexterity_modifier + total
	match armor.category:
		MEDIUM:
			dexterity_modifier = mini(dexterity_modifier, MEDIUM_DEXTERITY_LIMIT)
		HEAVY:
			dexterity_modifier = 0
	return armor.base + armor.bonus + dexterity_modifier + total


## Atrapalha quem quer passar despercebido.
static func is_noisy(equipment: Equipment) -> bool:
	return _get_armor(equipment).get("noisy", false)


## Verdadeiro se a armadura pesa demais para quem tem essa Força.
static func is_too_heavy(equipment: Equipment, strength: int) -> bool:
	return strength < _get_armor(equipment).get("strength", 0)


static func _get_armor(equipment: Equipment) -> Dictionary:
	var item := equipment.get_item(Equipment.ARMOR)
	return {} if item == null else item.armor
