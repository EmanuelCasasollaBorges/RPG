class_name Weapons
## Com que atributo se usa cada arma, e quem a domina. As armas vêm do `ItemCatalog`.

const SIMPLE := "simple"
const MARTIAL := "martial"
## Golpe sem arma. Todos sabem dá-lo.
const UNARMED := "unarmed"
const UNARMED_NAME := "Golpe desarmado"
const UNARMED_DAMAGE := 1


## Dados da arma, como no `ItemSchema`. Vazio, para o golpe sem arma.
static func find(weapon: String) -> Dictionary:
	return {} if weapon == UNARMED else ItemCatalog.find(weapon).weapon


static func get_title(weapon: String) -> String:
	return UNARMED_NAME if weapon == UNARMED else ItemCatalog.find(weapon).name


## Atributo com que o personagem usa a arma: Força de perto, Destreza de longe e, com uma arma ágil,
## o maior dos dois.
static func get_attribute(weapon: String, sheet: CharacterSheet) -> String:
	var data := find(weapon)
	if data.is_empty():
		return Attributes.STRENGTH
	if data.finesse:
		var strength := sheet.get_modifier(Attributes.STRENGTH)
		var is_better := sheet.get_modifier(Attributes.DEXTERITY) > strength
		return Attributes.DEXTERITY if is_better else Attributes.STRENGTH
	return Attributes.STRENGTH if data.range.is_empty() else Attributes.DEXTERITY


static func is_proficient(weapon: String, sheet: CharacterSheet) -> bool:
	var data := find(weapon)
	if data.is_empty():
		return true
	return sheet.has_weapon(weapon if data.base.is_empty() else data.base, data.category)
