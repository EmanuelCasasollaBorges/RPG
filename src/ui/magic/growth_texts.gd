class_name GrowthTexts
## O que um nível traz em números, para a janela de evolução.


## `sheet` ainda está no nível anterior. No primeiro, conta tudo o que já tem.
static func describe(sheet: CharacterSheet, plan: LevelPlan) -> PackedStringArray:
	var lines := PackedStringArray()
	var is_first := plan.level == 1
	lines.append(("Vida: %d" if is_first else "Vida: +%d") % plan.get_hit_points())
	var proficiency := Progression.get_proficiency_bonus(plan.level)
	if is_first or proficiency > Progression.get_proficiency_bonus(plan.level - 1):
		lines.append("Proficiência: %+d" % proficiency)
	var class_id := sheet.character_class.id
	var slots := TalentCatalog.get_slots(class_id, plan.level)
	var before: Array = [] if is_first else TalentCatalog.get_slots(class_id, plan.level - 1)
	for index in slots.size():
		var gained: int = slots[index] - (before[index] if index < before.size() else 0)
		if gained > 0:
			lines.append("Espaços de nível %d: %s%d" % [
				index + 1, "" if is_first else "+", gained
			])
	return lines
