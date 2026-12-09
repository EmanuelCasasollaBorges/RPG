extends TestSuite
## Regras da ficha: modificadores, proficiência, vida, armadura, deslocamento e arquivos antigos.


func test_modifiers_follow_the_table() -> void:
	var expected: Dictionary[int, int] = {
		1: -5, 2: -4, 3: -4, 4: -3, 5: -3, 6: -2, 7: -2, 8: -1, 9: -1, 10: 0, 11: 0, 12: 1, 13: 1,
		14: 2, 15: 2, 16: 3, 17: 3, 18: 4, 19: 4, 20: 5, 21: 5, 22: 6, 23: 6, 24: 7, 25: 7, 26: 8,
		27: 8, 28: 9, 29: 9, 30: 10,
	}
	for score in expected:
		var modifier := Attributes.get_modifier(score)
		check(modifier == expected[score], "%d dá %+d" % [score, modifier])
	check(Attributes.get_modifier(0) == -5, "abaixo do mínimo, vale o mínimo")
	check(Attributes.get_modifier(40) == 10, "acima do máximo, vale o máximo")


func test_proficiency_and_experience_follow_the_level() -> void:
	var expected: Array[int] = [2, 2, 2, 2, 3, 3, 3, 3, 4, 4, 4, 4, 5, 5, 5, 5, 6, 6, 6, 6]
	for index in expected.size():
		var bonus := Progression.get_proficiency_bonus(index + 1)
		check(bonus == expected[index], "nível %d: %+d" % [index + 1, bonus])
	var levels: Dictionary[int, int] = {
		0: 1, 299: 1, 300: 2, 899: 2, 900: 3, 6_500: 5, 354_999: 19, 355_000: 20, 999_999: 20
	}
	for experience in levels:
		var level := Progression.get_level_for(experience)
		check(level == levels[experience], "%d de experiência: nível %d" % [experience, level])
	for level in range(1, Progression.MAX_LEVEL + 1):
		check(Progression.get_level_for(Progression.get_experience_for(level)) == level, "tabela")


func test_standard_set_is_a_legal_purchase() -> void:
	var sheet := CharacterSheet.new()
	check(not sheet.has_standard_set(), "a ficha nova ainda não o tem")
	sheet.character_class = CharacterCatalog.find_class("cleric")
	sheet.apply_standard_set()
	check(sheet.has_standard_set() and sheet.get_points_left() == 0, "custa exatamente os pontos")
	check(sheet.get_base_attribute(Attributes.WISDOM) == 15, "o maior no atributo da classe")
	check(not sheet.swap_attribute(Attributes.WISDOM, 1), "o maior não sobe")
	check(sheet.swap_attribute(Attributes.WISDOM, -1), "mas troca com o de baixo")
	check(sheet.get_base_attribute(Attributes.WISDOM) == 14, "desceu")
	check(sheet.get_base_attribute(Attributes.CONSTITUTION) == 15, "o outro subiu")
	check(sheet.has_standard_set(), "e o conjunto continua inteiro")


## Nem o maior valor inicial com o maior bônus de raça passa do limite.
func test_attributes_stay_within_the_limits() -> void:
	for race in CharacterCatalog.RACES:
		for attribute in Attributes.ALL:
			var sheet := create_sheet_as("warrior", race.id, {attribute: Attributes.MAX_VALUE})
			check(not sheet.raise_attribute(attribute), "15 é o maior valor inicial")
			var value := sheet.get_attribute(attribute)
			check(value <= Attributes.ADVENTURER_LIMIT, "%s, %s: %d" % [race.id, attribute, value])
			while sheet.lower_attribute(attribute):
				pass
			check(sheet.get_base_attribute(attribute) == Attributes.MIN_VALUE, "8 é o menor")


func test_hit_points_follow_class_race_and_constitution() -> void:
	# Classe, raça, Constituição sem a raça, nível e vida esperada.
	var cases: Array[Array] = [
		["warrior", "human", 15, 1, 13], ["warrior", "human", 8, 1, 9], ["mage", "elf", 8, 1, 5],
		["mage", "elf", 10, 1, 6], ["rogue", "halfling", 14, 1, 10], ["cleric", "dwarf", 15, 1, 12],
		["cleric", "dwarf", 15, 3, 12 + 2 * 9], ["warrior", "elf", 12, 5, 11 + 4 * 7],
		["mage", "elf", 8, 20, 5 + 19 * 3],
	]
	for case in cases:
		var sheet := create_sheet_as(case[0], case[1], {Attributes.CONSTITUTION: case[2]})
		sheet.level = case[3]
		check(sheet.get_max_hit_points() == case[4], "%s: %d" % [case, sheet.get_max_hit_points()])
		check(sheet.hit_points == case[4], "começa com a vida cheia")


func test_current_hit_points_stay_in_range() -> void:
	var sheet := create_sheet_as("warrior", "human", {Attributes.CONSTITUTION: 15})
	sheet.hit_points = 5
	check(sheet.hit_points == 5, "ferido")
	sheet.hit_points = -3
	check(sheet.hit_points == 0, "nunca abaixo de 0")
	sheet.hit_points = 99
	check(sheet.hit_points == sheet.get_max_hit_points(), "nunca acima do máximo")


func test_armor_class_follows_the_armor() -> void:
	# Armadura, modificador de Destreza, escudo e resultado.
	var cases: Array[Array] = [
		["", 3, false, 13], ["", -1, false, 9], ["", 2, true, 14], ["leather", 3, false, 14],
		["studded_leather", -1, false, 11], ["scale_mail", 4, true, 18],
		["scale_mail", 1, true, 17], ["scale_mail", -1, false, 13],
		["chain_mail", 4, true, 18], ["chain_mail", -1, false, 16],
		["plate", 5, true, 20],
	]
	for case in cases:
		var equipment := Equipment.new()
		if not case[0].is_empty():
			equipment.put(Equipment.ARMOR, Inventory.create_stack(case[0]))
		if case[2]:
			equipment.put(Equipment.OFF_HAND, Inventory.create_stack("shield"))
		var result := Armor.get_class_for(equipment, case[1])
		check(result == case[3], "%s: %d" % [case, result])
	check(create_sheet_as("warrior", "human").get_armor_class() == 18, "guerreiro: malha e escudo")
	check(
		create_sheet_as("cleric", "human").get_armor_class() == 16 - 1, "clérigo: brunea e escudo"
	)
	check(
		create_sheet_as("rogue", "elf", {Attributes.DEXTERITY: 15}).get_armor_class() == 14,
		"ladino"
	)
	check(
		create_sheet_as("mage", "elf", {Attributes.DEXTERITY: 14}).get_armor_class() == 13, "mago"
	)


func test_speed_depends_on_race_and_heavy_armor() -> void:
	check(create_sheet_as("mage", "human").get_speed() == 30, "humano")
	check(create_sheet_as("rogue", "halfling").get_speed() == 25, "halfling")
	check(
		create_sheet_as("warrior", "human", {Attributes.STRENGTH: 12}).get_speed() == 30,
		"Força 13 basta"
	)
	check(
		create_sheet_as("warrior", "human", {Attributes.STRENGTH: 11}).get_speed() == 20,
		"Força 12, não"
	)
	check(
		create_sheet_as("warrior", "dwarf", {Attributes.STRENGTH: 8}).get_speed() == 25,
		"anão não se atrasa"
	)


func test_classes_grant_their_proficiencies() -> void:
	var saves: Dictionary[String, Array] = {
		"warrior": [Attributes.STRENGTH, Attributes.CONSTITUTION],
		"mage": [Attributes.INTELLIGENCE, Attributes.WISDOM],
		"rogue": [Attributes.DEXTERITY, Attributes.INTELLIGENCE],
		"cleric": [Attributes.WISDOM, Attributes.CHARISMA],
	}
	for item in CharacterCatalog.CLASSES:
		var sheet := create_sheet_as(item.id, "human")
		var proficient := Attributes.ALL.filter(sheet.has_saving_throw)
		check(proficient == saves[item.id], "%s resiste com %s" % [item.id, proficient])
		for skill in item.skill_choices:
			check(skill in Skills.ALL, "%s: existe a perícia %s" % [item.id, skill])
		check(item.skill_choices.size() > item.skill_count, "%s: há o que escolher" % item.id)
		check(sheet.is_trained_in_armor(), "%s sabe usar o que veste" % item.id)
	check(
		create_sheet_as("rogue", "human").has_tool("thieves_tools"),
		"ladino e ferramentas de ladrão"
	)
	check(not create_sheet_as("warrior", "human").has_tool("thieves_tools"), "guerreiro, não")
	check(create_sheet_as("warrior", "human").has_weapon("longsword", "martial"), "por categoria")
	check(create_sheet_as("mage", "elf").has_weapon("longsword", "martial"), "pela raça")
	check(
		not create_sheet_as("mage", "human").has_weapon("longsword", "martial"),
		"sem nenhuma das duas"
	)


func test_skills_come_from_class_and_race() -> void:
	var sheet := create_sheet_as("warrior", "human")
	check(sheet.get_skills_left() == 2, "guerreiro escolhe duas")
	check(not sheet.choose_skill(Skills.ARCANA), "só entre as da classe")
	check(sheet.choose_skill(Skills.PERCEPTION), "escolheu uma")
	check(not sheet.choose_skill(Skills.PERCEPTION), "não vale repetir")
	check(sheet.choose_skill(Skills.ATHLETICS), "escolheu outra")
	check(not sheet.choose_skill(Skills.HISTORY), "não há uma terceira")
	check(sheet.get_skills_problem().is_empty(), "completo")

	sheet.race = CharacterCatalog.find_race("elf")
	check(sheet.has_skill(Skills.PERCEPTION), "o elfo já tem Percepção")
	check(sheet.get_skills_left() == 1, "então a escolha volta para o jogador")
	check(Skills.PERCEPTION not in sheet.get_skill_choices(), "e ela sai da lista")
	sheet.character_class = CharacterCatalog.find_class("mage")
	check(sheet.get_skills() == [Skills.PERCEPTION], "trocar de classe descarta as que ela não tem")
	check(sheet.drop_skill(Skills.PERCEPTION) == false, "a da raça não sai")


func test_fewer_choices_after_changing_class() -> void:
	var sheet := create_sheet_as("rogue", "human")
	for skill: String in [
		Skills.ACROBATICS, Skills.ATHLETICS, Skills.INSIGHT, Skills.PERCEPTION, Skills.STEALTH
	]:
		sheet.choose_skill(skill)
	check(sheet.get_skills().size() == 4, "ladino tem quatro")
	sheet.character_class = CharacterCatalog.find_class("warrior")
	check(
		sheet.get_skills().size() == 2 and sheet.get_skills_left() == 0, "guerreiro fica com duas"
	)


func test_rules_are_saved_with_the_character() -> void:
	var sheet := create_sheet("Íris")
	sheet.level = 3
	sheet.experience = 1000
	sheet.hit_points = 7
	CharacterStore.save(sheet)
	var loaded := CharacterStore.load_all()[0]
	check(loaded.level == 3 and loaded.experience == 1000, "nível e experiência")
	check(loaded.hit_points == 7, "vida atual")
	check(loaded.get_skills() == sheet.get_skills(), "perícias")
	check(loaded.to_dict() == sheet.to_dict(), "nada se perde")


func test_impossible_rules_are_refused() -> void:
	var valid := create_sheet("Ana")
	valid.id = "a"
	for change: Dictionary in [
		{"level": 0}, {"level": 21}, {"level": "3"}, {"level": 2, "experience": 299},
		{"experience": -5}, {"experience": null}, {"hit_points": -1}, {"hit_points": null},
		{"skills": null}, {"skills": ["arcana"]}, {"skills": ["athletics", "athletics"]},
		{"skills": ["athletics", "perception", "history"]}, {"skills": [3]}, {"version": 3},
	]:
		var data := valid.to_dict().merged(change, true)
		check(CharacterSheet.from_dict(data) == null, "recusada: %s" % [change])
	check(CharacterSheet.from_dict(valid.to_dict()) != null, "a original é aceita")
	var healed := CharacterSheet.from_dict(valid.to_dict().merged({"hit_points": 500}, true))
	check(
		healed != null and healed.hit_points == healed.get_max_hit_points(), "vida acima do máximo"
	)


func test_old_file_is_never_changed() -> void:
	var path := _write_old_file()
	var original := FileAccess.get_file_as_bytes(path)
	var sheet := CharacterStore.load_all()[0]
	check(sheet.level == 1 and sheet.experience == 0, "entra no nível 1")
	check(sheet.hit_points == sheet.get_max_hit_points(), "com a vida cheia")
	check(sheet.get_base_attribute(Attributes.WISDOM) == 15, "com os mesmos atributos")
	check(sheet.get_skills_left() == 2, "e as perícias por escolher")
	choose_skills(sheet)
	check(CharacterStore.save(sheet) == OK, "gravado")
	check(FileAccess.get_file_as_bytes(path) == original, "o original continua idêntico")
	var loaded := CharacterStore.load_all()
	check(loaded.size() == 1 and loaded[0].get_skills_left() == 0, "vale a cópia nova")

	DirAccess.remove_absolute(CharacterStore.directory.path_join("old-1.v2.json"))
	check(CharacterStore.load_all()[0].get_skills_left() == 2, "sem a cópia, volta o original")


func test_damaged_copy_is_kept_aside() -> void:
	_write_old_file()
	var copy_path := CharacterStore.directory.path_join("old-1.v2.json")
	for content: String in ["{ quebrado", "{}"]:
		FileAccess.open(copy_path, FileAccess.WRITE).store_string(content)
		var sheet := CharacterStore.load_all()[0]
		check(sheet.get_skills_left() == 2, "a cópia ilegível não esconde o original")
		choose_skills(sheet)
		CharacterStore.save(sheet)
	check(FileAccess.get_file_as_string(copy_path + ".damaged1") == "{ quebrado", "a primeira")
	check(FileAccess.get_file_as_string(copy_path + ".damaged2") == "{}", "e a segunda")
	check(CharacterStore.load_all()[0].get_skills_left() == 0, "e a nova vale")
	for number: int in [1, 2]:
		DirAccess.remove_absolute("%s.damaged%d" % [copy_path, number])


## Arquivo no formato 1, com os atributos de uma ficha real daquela versão.
func test_continuation_keeps_choices_and_uses_a_new_file() -> void:
	var original := create_sheet("Íris")
	original.character_class = CharacterCatalog.find_class("mage")
	choose_skills(original)
	check(CharacterStore.save(original) == OK, "ficha de entrada gravada")
	var hero := Hero.new(original.create_copy())
	hero.sheet.experience = Progression.get_experience_for(5)
	hero.grow_alone()
	var copy := hero.create_continuation()
	check(CharacterStore.save(copy) == OK, "ficha de continuação gravada")
	var sheets := CharacterStore.load_all()
	check(sheets.size() == 2 and original.id != copy.id, "a cópia não substitui a entrada")
	var restored := sheets.filter(func(sheet: CharacterSheet) -> bool: return sheet.id == copy.id)
	if restored.is_empty():
		return
	var next := Hero.new(restored[0])
	check(next.sheet.level == 5 and next.get_next_level() == 0, "nível e evolução preservados")
	check(next.sheet.growth.to_dict() == hero.sheet.growth.to_dict(), "escolhas de evolução preservadas")
	check(next.magic.book == hero.magic.book, "grimório preservado")
	check(next.vitality.hit_points == next.vitality.max_hit_points, "começa com os recursos restaurados")


func _write_old_file() -> String:
	var path := CharacterStore.directory.path_join("old-1.json")
	FileAccess.open(path, FileAccess.WRITE).store_string("""{
	"appearance": {"beard": 0, "hair_color": 1, "hair_style": 0, "outfit_color": 0, "skin": 3},
	"attributes": {
		"charisma": 11, "constitution": 10, "dexterity": 10, "intelligence": 14, "strength": 12,
		"wisdom": 15
	},
	"class": "mage", "id": "old-1", "name": "Velho", "race": "elf", "version": 1
}""")
	return path
