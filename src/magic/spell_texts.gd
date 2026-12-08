class_name SpellTexts
## Números de uma magia em texto, para as telas e para o registro da luta.


## Força de cada efeito com certo espaço, como "3d6 fogo" ou "Cura 1d8+3". Vazio, se não houver
## números.
static func describe_power(spell: Spell, slot: int, magic: Spellcasting) -> String:
	var parts := PackedStringArray()
	for effect: Dictionary in spell.effects:
		var text := _describe(spell, effect, maxi(slot, spell.level), magic)
		if not text.is_empty():
			parts.append(text)
	var count := spell.get_target_count(slot)
	if not spell.targets.is_empty() and spell.targets.repeat and not parts.is_empty():
		parts[0] = "%d × %s" % [count, parts[0]]
	return ", ".join(parts)


## Como o alvo escapa, como "Resistência de Destreza 13, metade do dano" ou "Ataque +5".
static func describe_test(spell: Spell, magic: Spellcasting) -> String:
	if not spell.attack.is_empty():
		return "Ataque %+d" % magic.get_attack_bonus(spell)
	if spell.save.is_empty():
		return ""
	return "Resistência de %s %d%s" % [
		Attributes.NAMES[spell.save.attribute], magic.get_difficulty(spell),
		", metade do dano" if spell.save.half else "",
	]


## O mesmo, em menos palavras, como "Destreza 13 evita".
static func describe_short_test(spell: Spell, magic: Spellcasting) -> String:
	if spell.save.is_empty():
		return describe_test(spell, magic)
	return "%s %d%s" % [
		Attributes.NAMES[spell.save.attribute], magic.get_difficulty(spell),
		" reduz à metade" if spell.save.half else " evita",
	]


static func describe_range(spell: Spell) -> String:
	if not spell.area.is_empty() and spell.distance == 0:
		return _describe_area(spell.area)
	var distance := "Você" if spell.distance == 0 else "%s m" % to_meters(spell.distance)
	if spell.distance == Spell.TOUCH:
		distance = "Toque"
	if spell.area.is_empty():
		return distance
	return "%s, %s" % [distance, _describe_area(spell.area).to_lower()]


static func describe_duration(spell: Spell) -> String:
	var text := SpellLife.NAMES[spell.duration]
	return "%s, com concentração" % text if spell.needs_concentration else text


## Componentes, como "Verbal, gestual e material (uma gota de sangue)".
static func describe_components(spell: Spell) -> String:
	var names := PackedStringArray()
	for letter in spell.components:
		names.append(Spell.COMPONENT_NAMES[letter])
	var text := names[0]
	if names.size() > 1:
		text = "%s e %s" % [", ".join(names.slice(0, -1)), names[-1]]
	if not spell.material.is_empty():
		text += " (%s)" % spell.material
	return text[0].to_upper() + text.substr(1)


## Pés em metros, com 5 pés iguais a 1,5 m.
static func to_meters(feet: int) -> String:
	return ("%.1f" % (feet * 0.3)).trim_suffix(".0").replace(".", ",")


## O que uma magia fez fora da luta. `results` tem `player` e `amount`, e `names`, o nome de cada um
## pela vaga.
static func describe_results(spell: Spell, results: Array, names: Dictionary) -> String:
	if spell.has_effect("sense"):
		return "Você passa a sentir a magia por perto."
	var parts := PackedStringArray()
	for result: Dictionary in results:
		var text: String = names[result.player]
		if spell.has_effect("heal"):
			text += " recupera %d de vida" % result.amount
		elif spell.has_effect("temporary"):
			text += " ganha %d pontos temporários" % result.amount
		parts.append(text)
	if spell.has_effect("light"):
		return "Uma luz forte acompanha %s." % ", ".join(parts)
	if spell.has_effect("heal") or spell.has_effect("temporary"):
		return "%s." % ", ".join(parts)
	return "%s em %s." % [spell.name, ", ".join(parts)]


static func lower_first(text: String) -> String:
	return text.left(1).to_lower() + text.substr(1)


static func _describe(
	spell: Spell, effect: Dictionary, slot: int, magic: Spellcasting
) -> String:
	var level := magic.get_level()
	if effect.has("damage"):
		return "%s %s" % [
			spell.get_dice(effect.damage, effect.higher, slot, level), Damage.NAMES[effect.type]
		]
	if effect.has("heal"):
		return "Cura %s" % magic.get_healing_dice(spell, effect, slot)
	if effect.has("temporary"):
		return "%s pontos temporários" % Spellcasting.get_temporary_dice(spell, effect, slot)
	if effect.has("sleep"):
		return "%s de vida" % spell.get_dice(effect.sleep, effect.higher, slot, level)
	if effect.has("weapon"):
		return "%s %s por turno" % [
			Spellcasting.add_modifier(
				spell.get_dice(effect.weapon, effect.higher, slot, level, effect.step),
				magic.get_modifier(spell)
			),
			Damage.NAMES[effect.type],
		]
	if effect.has("zone"):
		for zone_effect: Dictionary in effect.zone.effects:
			if zone_effect.has("damage"):
				return "%s %s" % [
					spell.get_dice(zone_effect.damage, zone_effect.higher, slot, level),
					Damage.NAMES[zone_effect.type],
				]
	if effect.has("grant") and effect.grant.hit_points > 0:
		return "+%d de vida" % Spellcasting.get_grant(spell, effect, slot).hit_points
	return ""


static func _describe_area(area: Dictionary) -> String:
	var size := to_meters(area.size)
	match area.shape:
		SpellSchema.SPHERE:
			return "Raio de %s m" % size
		SpellSchema.CONE:
			return "Cone de %s m" % size
		SpellSchema.LINE:
			return "Linha de %s m" % size
	return "Quadrado de %s m" % size
