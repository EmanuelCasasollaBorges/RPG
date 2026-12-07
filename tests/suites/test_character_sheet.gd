extends TestSuite


func test_catalog_has_the_expected_options() -> void:
	var races := CharacterCatalog.RACES.map(func(race: CharacterRace) -> String: return race.id)
	var classes := CharacterCatalog.CLASSES.map(
		func(character_class: CharacterClass) -> String: return character_class.id
	)
	check(races == ["human", "elf", "dwarf", "halfling"], "raças: %s" % [races])
	check(classes == ["warrior", "mage", "rogue", "cleric"], "classes: %s" % [classes])
	for race in CharacterCatalog.RACES:
		check(race.description and race.traits and race.get_bonus_text(), "textos de %s" % race.id)
	for item in CharacterCatalog.CLASSES:
		check(item.description and item.traits and item.key_attributes, "textos de %s" % item.id)


func test_attribute_points_are_respected() -> void:
	var sheet := CharacterSheet.new()
	check(sheet.get_points_left() == 27, "27 pontos no início")
	check(not sheet.lower_attribute(Attributes.STRENGTH), "não desce do mínimo")

	var raises := 0
	while sheet.raise_attribute(Attributes.STRENGTH):
		raises += 1
	check(raises == 7 and sheet.get_base_attribute(Attributes.STRENGTH) == 15, "máximo é 15")
	check(sheet.get_points_left() == 18, "chegar a 15 custa 9")

	while sheet.raise_attribute(Attributes.DEXTERITY):
		pass
	while sheet.raise_attribute(Attributes.WISDOM):
		pass
	check(sheet.get_points_left() == 0, "pontos esgotados")
	check(not sheet.raise_attribute(Attributes.CHARISMA), "sem pontos não sobe")
	sheet.lower_attribute(Attributes.STRENGTH)
	check(sheet.get_points_left() == 2, "descer de 15 devolve 2")


func test_every_point_can_always_be_spent() -> void:
	seed(1)
	for _attempt in 200:
		var sheet := CharacterSheet.new()
		var attributes := Attributes.ALL.duplicate()
		var is_stuck := false
		while not is_stuck:
			attributes.shuffle()
			is_stuck = not attributes.any(sheet.raise_attribute)
		if sheet.get_points_left() != 0:
			check(false, "sobraram %d pontos impossíveis de gastar" % sheet.get_points_left())
			return


func test_race_bonus_is_added_to_the_total() -> void:
	var sheet := CharacterSheet.new()
	sheet.race = CharacterCatalog.find_race("dwarf")
	check(sheet.get_attribute(Attributes.CONSTITUTION) == 10, "anão: constituição +2")
	check(sheet.get_base_attribute(Attributes.CONSTITUTION) == 8, "a base não muda")
	sheet.race = CharacterCatalog.find_race("elf")
	check(sheet.get_attribute(Attributes.CONSTITUTION) == 8, "trocar de raça troca o bônus")


func test_names_are_cleaned() -> void:
	var cases: Dictionary[String, String] = {
		"João": "João",
		"Ana  Maria": "Ana Maria",
		"  Zé": "Zé",
		"D'Ávila-Sá": "D'Ávila-Sá",
		"R2-D2!": "R-D",
		"123": "",
		"Um nome comprido demais": "Um nome compri",
	}
	for text in cases:
		var cleaned := CharacterSheet.clean_name(text)
		check(cleaned == cases[text], "'%s' virou '%s'" % [text, cleaned])


func test_saved_character_is_restored() -> void:
	var sheet := create_sheet("Íris d'Água")
	sheet.race = CharacterCatalog.find_race("halfling")
	sheet.character_class = CharacterCatalog.find_class("cleric")
	for index in CharacterAppearance.ALL.size():
		sheet.appearance.cycle(CharacterAppearance.ALL[index], index + 1)
	check(CharacterStore.save(sheet) == OK, "gravação sem erro")

	var loaded := CharacterStore.load_all()
	check(loaded.size() == 1, "um personagem salvo")
	if loaded.size() != 1:
		return
	var restored := loaded[0]
	check(restored.id == sheet.id, "identificador")
	check(restored.character_name == "Íris d'Água", "nome: %s" % restored.character_name)
	check(restored.get_summary() == "Halfling Clérigo", "raça e classe")
	for option in CharacterAppearance.ALL:
		var choice := sheet.appearance.get_choice(option)
		check(restored.appearance.get_choice(option) == choice, "aparência: %s" % option)
	for attribute in Attributes.ALL:
		var value := sheet.get_base_attribute(attribute)
		check(restored.get_base_attribute(attribute) == value, "atributo: %s" % attribute)

	CharacterStore.save(restored)
	check(CharacterStore.load_all().size() == 1, "salvar de novo não duplica")


func test_saved_characters_are_sorted_and_may_share_a_name() -> void:
	for character_name: String in ["bia", "Caio", "Ana", "Ana"]:
		CharacterStore.save(create_sheet(character_name))
	var names := CharacterStore.load_all().map(
		func(sheet: CharacterSheet) -> String: return sheet.character_name
	)
	check(names == ["Ana", "Ana", "bia", "Caio"], "ordem: %s" % [names])


func test_invalid_files_are_ignored() -> void:
	var valid := create_sheet("Ana")
	CharacterStore.save(valid)
	var contents: Array[String] = ["", "{", "[]", "{}", "{\"version\": 1}"]
	for change: Dictionary in [
		{"version": 99}, {"race": "orc"}, {"class": null}, {"name": ""}, {"id": ""},
		{"appearance": {}}, {"appearance": 3}, {"attributes": {}},
		{"attributes": {"strength": 99}},
	]:
		contents.append(JSON.stringify(valid.to_dict().merged(change, true)))
	# Atributos válidos isoladamente, mas que somam mais pontos que o permitido.
	var cheated := valid.to_dict()
	for attribute in Attributes.ALL:
		cheated.attributes[attribute] = 15
	contents.append(JSON.stringify(cheated))

	for index in contents.size():
		var path := CharacterStore.directory.path_join("invalid%d.json" % index)
		FileAccess.open(path, FileAccess.WRITE).store_string(contents[index])
	var loaded := CharacterStore.load_all()
	check(loaded.size() == 1, "só o válido é carregado, mas vieram %d" % loaded.size())
	check(
		DirAccess.get_files_at(CharacterStore.directory).size() == contents.size() + 1,
		"arquivos inválidos não são apagados"
	)
