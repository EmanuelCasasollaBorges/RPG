extends TestSuite
## Catálogos de magias e de talentos e o que um herói sabe conjurar.

const _MAGE := "mage"
const _CLERIC := "cleric"


func test_catalogs_are_valid() -> void:
	var catalog := JsonCatalog.new()
	var spells := catalog.load_from(SpellCatalog.DIRECTORY, SpellSchema.SPELL)
	check(catalog.problems.is_empty(), "magias: %s" % "\n".join(catalog.problems))
	var problems := SpellCatalog.find_problems(spells)
	check(problems.is_empty(), "magias: %s" % "\n".join(problems))
	var classes := catalog.load_from(TalentCatalog.DIRECTORY, TalentSchema.CLASS)
	check(catalog.problems.is_empty(), "classes: %s" % "\n".join(catalog.problems))
	problems = TalentCatalog.find_problems(classes)
	check(problems.is_empty(), "classes: %s" % "\n".join(problems))


## Cada magia das duas listas do SRD, do truque ao nível 3, ou está no jogo ou está nas pendentes, com
## o motivo. Nenhuma aparece duas vezes.
func test_every_spell_is_either_playable_or_pending() -> void:
	var counts: Dictionary[String, Array] = {_CLERIC: [0, 0, 0, 0], _MAGE: [0, 0, 0, 0]}
	var names: Dictionary[String, bool] = {}
	var pending: Array = JSON.parse_string(
		FileAccess.get_file_as_string(SpellCatalog.PENDING_PATH)
	)
	for entry: Dictionary in pending:
		check(not entry.reason.is_empty(), "%s diz por que espera" % entry.srd)
		names[entry.srd] = true
		for class_id: String in entry.classes:
			counts[class_id][int(entry.level)] += 1
	var spells := JsonCatalog.new().load_from(SpellCatalog.DIRECTORY, SpellSchema.SPELL)
	for spell: Dictionary in spells.values():
		names[spell.srd] = true
		for class_id: String in spell.classes:
			counts[class_id][spell.level] += 1
	check(names.size() == pending.size() + spells.size(), "sem repetições")
	check(counts[_CLERIC] == [7, 15, 17, 19], "clérigo: %s" % [counts[_CLERIC]])
	check(counts[_MAGE] == [14, 27, 31, 28], "mago: %s" % [counts[_MAGE]])


func test_texts_show_the_numbers_of_the_caster() -> void:
	var mage := _create(_MAGE, 1)
	var missile := SpellCatalog.find("magic_missile")
	check(SpellTexts.describe_power(missile, 1, mage) == "3 × 1d4+1 energia", "três dardos")
	check(SpellTexts.describe_power(missile, 2, mage) == "4 × 1d4+1 energia", "quatro")
	var hands := SpellCatalog.find("burning_hands")
	check(
		SpellTexts.describe_test(hands, mage) == "Resistência de Destreza 13, metade do dano",
		SpellTexts.describe_test(hands, mage)
	)
	check(SpellTexts.describe_short_test(hands, mage) == "Destreza 13 reduz à metade", "em resumo")
	check(SpellTexts.describe_range(hands) == "Cone de 4,5 m", SpellTexts.describe_range(hands))
	var bolt := SpellCatalog.find("fire_bolt")
	check(SpellTexts.describe_power(bolt, 0, mage) == "1d10 fogo", "um dado no começo")
	check(SpellTexts.describe_test(bolt, mage) == "Ataque +5", SpellTexts.describe_test(bolt, mage))
	check(SpellTexts.describe_range(bolt) == "36 m", SpellTexts.describe_range(bolt))

	var expert := _create(_MAGE, 5)
	check(SpellTexts.describe_power(bolt, 0, expert) == "2d10 fogo", "dois no nível 5")
	var ball := SpellCatalog.find("fireball")
	check(SpellTexts.describe_power(ball, 3, expert) == "8d6 fogo", "bola de fogo")
	check(SpellTexts.describe_power(ball, 4, expert) == "9d6 fogo", "com um espaço maior")
	check(SpellTexts.describe_range(ball) == "45 m, raio de 6 m", SpellTexts.describe_range(ball))

	var cleric := _create(_CLERIC, 1)
	var cure := SpellCatalog.find("cure_wounds")
	check(SpellTexts.describe_range(cure) == "Toque", "de perto")
	check(SpellTexts.describe_components(cure) == "Verbal e gestual", "componentes")
	var bless := SpellCatalog.find("bless")
	check("concentração" in SpellTexts.describe_duration(bless), "o que exige concentração avisa")


func test_every_spell_has_texts_for_the_screen() -> void:
	for spell in SpellCatalog.get_all():
		for class_id: String in spell.classes:
			var magic := _create(class_id, 5)
			for slot in [spell.level, 3]:
				var power := SpellTexts.describe_power(spell, slot, magic)
				check(not "{" in power and not "%" in power, "%s: %s" % [spell.id, power])
			check(not SpellTexts.describe_range(spell).is_empty(), "%s: alcance" % spell.id)
			check(not SpellTexts.describe_duration(spell).is_empty(), "%s: duração" % spell.id)
			check(not SpellTexts.describe_components(spell).is_empty(), "%s: componentes" % spell.id)
			var has_test := not spell.save.is_empty() or not spell.attack.is_empty()
			check(SpellTexts.describe_test(spell, magic).is_empty() != has_test, "%s: teste" % spell.id)


func _create(class_id: String, level: int) -> Spellcasting:
	var sheet := create_hero_sheet(class_id)
	sheet.experience = Progression.get_experience_for(level)
	var hero := Hero.new(sheet)
	hero.grow_alone()
	return hero.magic
