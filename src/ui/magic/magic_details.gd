class_name MagicDetails
extends VBoxContainer
## Tudo o que se sabe de uma magia ou de um talento: as regras, os números de quem o usa e a descrição.

const _TITLE_SIZE := 24
const _TEXT_SIZE := 19
const _NOTE_SIZE := 18


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override("separation", 3)


func clear() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()


func show_text(title: String, text := "") -> void:
	clear()
	_add(title, &"InkTitleLabel", _TITLE_SIZE)
	if not text.is_empty():
		_add(text, &"InkLabel", _TEXT_SIZE)


## Os números são os de quem conjura, com o espaço dado.
func show_spell(spell: Spell, magic: Spellcasting, slot := 0) -> void:
	clear()
	_add(spell.name, &"InkTitleLabel", _TITLE_SIZE)
	_add(spell.get_level_text() + (" · Ritual" if spell.is_ritual else ""), &"InkStrongLabel", _NOTE_SIZE)
	_add(spell.description, &"InkLabel", _TEXT_SIZE)
	var power := SpellTexts.describe_power(spell, maxi(slot, spell.level), magic)
	for line: String in [power, SpellTexts.describe_test(spell, magic)]:
		if not line.is_empty():
			_add("• %s" % line, &"InkStrongLabel", _TEXT_SIZE)
	_add("%s · %s" % [Spell.TIME_NAMES[spell.time], SpellTexts.describe_range(spell)], &"InkLabel", _NOTE_SIZE)
	if spell.duration != SpellSchema.INSTANT:
		_add(SpellTexts.describe_duration(spell), &"InkLabel", _NOTE_SIZE)
	_add(SpellTexts.describe_components(spell), &"InkLabel", _NOTE_SIZE)
	if not spell.higher_text.is_empty():
		_add("Espaço maior: %s" % SpellTexts.lower_first(spell.higher_text), &"InkLabel", _NOTE_SIZE)


func show_talent(talent: Talent, uses: TalentUses = null) -> void:
	clear()
	_add(talent.name, &"InkTitleLabel", _TITLE_SIZE)
	_add("Talento de nível %d · %s" % [talent.level, Talent.TIME_NAMES[talent.time]], &"InkStrongLabel", _NOTE_SIZE)
	_add(talent.description, &"InkLabel", _TEXT_SIZE)
	if uses != null and uses.get_max(talent) > 0:
		_add("• Usos: %d de %d" % [uses.get_left(talent), uses.get_max(talent)], &"InkStrongLabel", _TEXT_SIZE)
		_add(
			"Volta com %s" % ("um descanso longo" if talent.recovery == "long" else "qualquer descanso"),
			&"InkLabel", _NOTE_SIZE
		)


func add_warning(text: String) -> void:
	_add(text, &"WarningLabel", _NOTE_SIZE)


func add_note(text: String) -> void:
	_add(text, &"InkStrongLabel", _TEXT_SIZE)


func _add(text: String, style: StringName, font_size: int) -> Label:
	var label := Label.new()
	label.theme_type_variation = style
	label.add_theme_font_size_override("font_size", font_size)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.text = text
	add_child(label)
	return label
