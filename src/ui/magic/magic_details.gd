class_name MagicDetails
extends DetailsBox
## Tudo o que se sabe de uma magia ou de um talento: as regras, a descrição e os números de quem o usa.


## Os números são os de quem conjura, com o espaço dado. `is_short` deixa espaço para as ações.
func show_spell(spell: Spell, magic: Spellcasting, slot := 0, is_short := false) -> void:
	clear()
	add_title(spell.name)
	add_kind(spell.get_level_text() + (" · Ritual" if spell.is_ritual else ""))
	if not is_short:
		add_text(spell.description)
	for line: String in [
		SpellTexts.describe_power(spell, maxi(slot, spell.level), magic),
		SpellTexts.describe_test(spell, magic),
	]:
		if not line.is_empty():
			add_fact(line)
	if is_short:
		return
	add_note("%s · %s" % [Spell.TIME_NAMES[spell.time], SpellTexts.describe_range(spell)])
	if spell.duration != SpellSchema.INSTANT:
		add_note(SpellTexts.describe_duration(spell))
	add_note(SpellTexts.describe_components(spell))
	if not spell.higher_text.is_empty():
		add_note("Espaço maior: %s" % SpellTexts.lower_first(spell.higher_text))


## Só o que cabe em um painel estreito.
func show_brief(spell: Spell, magic: Spellcasting) -> void:
	clear()
	add_title(spell.name, 20)
	add_note(spell.get_level_text())
	add_note(spell.description)
	var power := SpellTexts.describe_power(spell, spell.level, magic)
	if not power.is_empty():
		add_fact(power)


## Com `uses`, conta os usos que restam.
func show_talent(talent: Talent, uses: TalentUses = null) -> void:
	clear()
	add_title(talent.name)
	add_kind("Talento de nível %d · %s" % [talent.level, Talent.TIME_NAMES[talent.time]])
	add_text(talent.description)
	if uses == null or uses.get_max(talent) == 0:
		return
	add_fact("Usos: %d de %d" % [uses.get_left(talent), uses.get_max(talent)])
	var recovery := uses.find(talent.uses_from).recovery
	var rest := "um descanso longo" if recovery == "long" else "qualquer descanso"
	add_note("Volta com %s" % rest)
