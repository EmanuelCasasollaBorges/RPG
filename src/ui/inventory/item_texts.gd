class_name ItemTexts
## Frases sobre itens: o que cada um faz, quanto pesa e o que muda ao equipá-lo.

const BETTER_COLOR := Color(0.13, 0.4, 0.16)
const WORSE_COLOR := Color(0.66, 0.08, 0.06)

const _WEAPON_KINDS: Dictionary[String, String] = {"simple": "simples", "martial": "marcial"}
const _ARMOR_KINDS: Dictionary[String, String] = {
	"light": "leve", "medium": "média", "heavy": "pesada"
}
const _WEAPON_TRAITS: Dictionary[String, String] = {
	"finesse": "ágil", "light": "leve", "heavy": "pesada", "two_handed": "duas mãos",
	"loading": "recarga",
}


## Tipo e raridade, como "Arma marcial · Incomum".
static func get_kind(item: Item) -> String:
	var kind := item.get_category_name()
	if not item.weapon.is_empty():
		kind += " " + _WEAPON_KINDS[item.weapon.category]
	elif not item.armor.is_empty():
		kind += " " + _ARMOR_KINDS[item.armor.category]
	return kind if item.rarity == "common" else "%s · %s" % [kind, item.get_rarity_name()]


## O que as regras dizem do item, uma coisa por linha. O que a descrição já explica fica de fora.
static func describe(item: Item) -> Array[String]:
	var lines: Array[String] = []
	if not item.weapon.is_empty():
		lines.append_array(_describe_weapon(item.weapon))
	if not item.armor.is_empty():
		lines.append_array(_describe_armor(item.armor))
	if not item.shield.is_empty():
		lines.append("%+d na classe de armadura" % item.shield.armor_class)
	if item.wear.get("attunement", false):
		lines.append("Exige sintonia: até %d itens por vez" % Equipment.MAX_ATTUNED)
	if not item.classes.is_empty():
		var names := item.classes.map(func(id: String) -> String:
			return CharacterCatalog.find_class(id).display_name.to_lower()
		)
		lines.append("Só para %s" % BattleTexts.join(names))
	return lines


## Peso e preço, como "1,5 kg · 15 PO".
static func describe_cost(item: Item) -> String:
	if item.is_essential():
		return "Do grupo inteiro"
	var price := "Sem valor" if item.value == 0 else "Vale %s" % Purse.describe(item.value)
	return "%s · %s" % [describe_weight(item.weight), price]


static func describe_weight(grams: int) -> String:
	if grams == 0:
		return "Sem peso"
	if grams < 1000:
		return "%d g" % grams
	return "%s kg" % to_kilograms(grams)


## Gramas em quilos, com uma casa.
static func to_kilograms(grams: int) -> String:
	return ("%.1f" % (grams / 1000.0)).trim_suffix(".0").replace(".", ",")


## O que muda com o item equipado. Cada linha tem `text` e `change`: positivo é melhor, negativo é
## pior e 0 não muda nada.
static func compare(hero: Hero, item: Item) -> Array[Dictionary]:
	var lines: Array[Dictionary] = []
	var sheet := hero.sheet
	# Uma arma leve também serve na outra mão, mas o que importa é como ela se sai na principal.
	var after := hero.preview(item, Equipment.list_slots(item)[0] if not item.weapon.is_empty() else "")
	if not item.weapon.is_empty():
		lines.append_array(_compare_weapon(sheet, after))
	var armor_class := after.get_armor_class() - sheet.get_armor_class()
	if armor_class != 0 or not item.armor.is_empty() or not item.shield.is_empty():
		lines.append(_create_change(
			"CA", str(sheet.get_armor_class()), str(after.get_armor_class()), armor_class
		))
	var speed := after.get_speed() - sheet.get_speed()
	if speed != 0:
		lines.append(_create_change(
			"Deslocamento", "%s m" % Strike.to_meters(sheet.get_speed()),
			"%s m" % Strike.to_meters(after.get_speed()), speed
		))
	return lines


## Avisos de quem não sabe usar o item direito. Não impedem de equipá-lo.
static func list_warnings(hero: Hero, item: Item) -> Array[String]:
	var warnings: Array[String] = []
	var problem := hero.find_class_problem(item)
	if not problem.is_empty():
		warnings.append(problem)
		return warnings
	if not item.weapon.is_empty() and not Weapons.is_proficient(item.id, hero.sheet):
		warnings.append("Sem treino: ataca sem a proficiência")
	if not item.armor.is_empty() or not item.shield.is_empty():
		var after := hero.preview(item)
		if not after.is_trained_in_armor():
			warnings.append("Sem treino: desvantagem em tudo que usa Força e Destreza")
		elif Armor.is_too_heavy(after.equipment, after.get_attribute(Attributes.STRENGTH)):
			warnings.append("Pesada demais: anda mais devagar")
	return warnings


## O que aconteceu ao usar um item, como em `ItemUse.apply`.
static func describe_use(results: Array, target_name: String) -> String:
	var texts := PackedStringArray()
	for result: Dictionary in results:
		match result.effect:
			"heal":
				texts.append("recuperou %s" % BattleTexts.count_points(result.amount))
			"temporary":
				texts.append("ganhou %d pontos de vida temporários" % result.amount)
			"cure":
				texts.append("livrou-se de %s" % Conditions.NAMES[result.condition].to_lower())
			"stabilize":
				texts.append("parou de correr perigo")
			"ward":
				texts.append("vai resistir melhor a %s" % BattleTexts.THREAT_NAMES[result.threat])
	return "%s %s." % [target_name, BattleTexts.join(texts)]


static func _describe_weapon(weapon: Dictionary) -> Array[String]:
	var damage := "Dano %s %s" % [weapon.damage, Damage.NAMES[weapon.type]]
	if not weapon.versatile.is_empty():
		damage += ", %s com as duas mãos" % weapon.versatile
	var lines: Array[String] = [damage]
	if weapon.bonus > 0:
		lines.append("%+d no ataque e no dano" % weapon.bonus)
	var traits := PackedStringArray()
	for trait_id in _WEAPON_TRAITS:
		if weapon[trait_id]:
			traits.append(_WEAPON_TRAITS[trait_id])
	if weapon.reach > Strike.MELEE_REACH:
		traits.append("longa")
	if not weapon.ammunition.is_empty():
		traits.append("usa %s" % ItemCatalog.find(weapon.ammunition).name.to_lower())
	if not traits.is_empty():
		lines.append(BattleTexts.upper_first(", ".join(traits)))
	for kind: String in ["range", "thrown"]:
		if not weapon[kind].is_empty():
			lines.append("%s a até %s/%s m" % [
				"Atira" if kind == "range" else "Arremessa", Strike.to_meters(weapon[kind][0]),
				Strike.to_meters(weapon[kind][1]),
			])
	return lines


static func _describe_armor(armor: Dictionary) -> Array[String]:
	var base := "CA %d" % (armor.base + armor.bonus)
	match armor.category:
		Armor.LIGHT:
			base += " + Destreza"
		Armor.MEDIUM:
			base += " + Destreza, até %d" % Armor.MEDIUM_DEXTERITY_LIMIT
	var lines: Array[String] = [base]
	if armor.strength > 0:
		lines.append("Pede Força %d" % armor.strength)
	if armor.noisy:
		lines.append("Atrapalha a Furtividade")
	return lines


static func _compare_weapon(sheet: CharacterSheet, after: CharacterSheet) -> Array[Dictionary]:
	var before := _create_attack(sheet)
	var next := _create_attack(after)
	var bonus := next.test.get_total_modifier() - before.test.get_total_modifier()
	var damage := next.get_average_damage() - before.get_average_damage()
	return [
		_create_change(
			"Ataque", "%+d" % before.test.get_total_modifier(),
			"%+d" % next.test.get_total_modifier(), bonus
		),
		_create_change("Dano", before.get_damage_text(), next.get_damage_text(), signf(damage)),
	]


static func _create_attack(sheet: CharacterSheet) -> Attack:
	var held := sheet.equipment.get_item(Equipment.MAIN_HAND)
	var has_free_hand := sheet.equipment.get_item(Equipment.OFF_HAND) == null
	return Attack.with_weapon(sheet, Weapons.UNARMED if held == null else held.id, has_free_hand)


static func _create_change(what: String, before: String, after: String, change: float) -> Dictionary:
	var text := "%s %s" % [what, after]
	if before != after:
		text = "%s %s → %s" % [what, before, after]
	return {"text": text, "change": signf(change)}
