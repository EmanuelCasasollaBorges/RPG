extends TestSuite
## Catálogo de itens, mochila e equipamento.


func test_catalog_has_every_category_of_the_game() -> void:
	var found: Dictionary[String, bool] = {}
	for item_id in ItemCatalog.get_ids():
		var item := ItemCatalog.find(item_id)
		found[item.category] = true
		check(ResourceLoader.exists(item.get_icon_path()), "%s tem ícone" % item_id)
		check(item.name.length() <= ItemSchema.MAX_NAME_LENGTH, "%s cabe na tela" % item_id)
		var art: String = item.weapon.get("art", "")
		check(art.is_empty() or art in CharacterLayers.WEAPONS, "%s: desenho %s" % [item_id, art])
		for kind: String in item.splash.get("only", []):
			check(kind in CreatureSchema.KINDS, "%s fere %s" % [item_id, kind])
	for category in ItemSchema.CATEGORIES:
		# Chaves e itens de missão são de cada campanha.
		if category not in ItemSchema.ESSENTIAL:
			check(found.has(category), "há itens da categoria %s" % category)
		check(Item.CATEGORY_NAMES.has(category), "nome de %s" % category)
	check(ItemSchema.TOOLS == D20Test.TOOL_NAMES.keys(), "ferramentas dos testes")
	check(ItemSchema.WARDS == D20Test.THREATS, "ameaças dos testes")
	check(ItemCatalog.find("inexistente") == null, "o que não existe")


func test_catalog_refuses_what_does_not_fit_together() -> void:
	var cases: Dictionary[String, Dictionary] = {
		"'category' e 'weapon'": {"category": "weapon"},
		"'category' e 'armor'": {"armor": {"category": "light", "base": 11}},
		"não existe a munição": {
			"category": "weapon",
			"weapon": {
				"category": "simple", "damage": "1d6", "type": "piercing", "range": [80, 320],
				"ammunition": "bean",
			},
		},
		"não se empilha": {"charges": 3, "stack": 2},
		"não tem 'value'": {"category": "key", "value": 10},
		"não existe a classe": {"classes": ["bard"]},
		"não existe o ícone": {"icon": "nothing"},
	}
	for expected in cases:
		var data := {
			"id": "thing", "name": "Coisa", "description": "Uma coisa.", "category": "tool",
			"icon": "torch",
		}
		data.merge(cases[expected], true)
		var reader := SchemaReader.new()
		var element: Dictionary = reader.read(data, ItemSchema.ITEM, "thing")
		check(reader.problems.is_empty(), "a forma está certa: %s" % [reader.problems])
		var problems := ItemCatalog.find_problems({"thing": element}, {"thing": element})
		check(
			problems.size() == 1 and expected in problems[0], "%s: %s" % [expected, problems]
		)


func test_campaign_adds_its_own_items() -> void:
	var reader := SchemaReader.new()
	var relic: Dictionary = reader.read({
		"id": "relic", "name": "Relíquia", "description": "Antiga.", "category": "quest",
		"icon": "medal",
	}, ItemSchema.ITEM, "relic")
	check(ItemCatalog.find("relic") == null, "antes da campanha")
	ItemCatalog.open_campaign({"relic": relic})
	check(ItemCatalog.find("relic").is_essential(), "com a campanha aberta")
	check(ItemCatalog.find("torch") != null, "os do jogo continuam")
	check(ItemCatalog.find_common("relic") == null, "não é do jogo")
	ItemCatalog.open_campaign({})
	check(ItemCatalog.find("relic") == null, "depois dela")


func test_inventory_stacks_up_to_the_limit() -> void:
	var pack := Inventory.new()
	pack.add("healing_potion", 4)
	pack.add("healing_potion", 8)
	check(pack.get_size() == 2, "dois espaços: %s" % [pack.get_stacks()])
	check(pack.peek(0).count == 10 and pack.peek(1).count == 2, "o primeiro enche antes")
	check(pack.count("healing_potion") == 12, "total")
	check(pack.get_weight() == 12 * 250, "peso: %d" % pack.get_weight())
	pack.add("longsword", 2)
	check(pack.get_size() == 4, "espadas não se empilham")


func test_inventory_never_gives_more_than_it_has() -> void:
	var pack := Inventory.new()
	pack.add("arrow", 45)
	check(not pack.remove("arrow", 46), "mais do que há")
	check(pack.count("arrow") == 45, "nada saiu")
	check(not pack.remove("arrow", 0) and not pack.remove("arrow", -3), "quantidades sem sentido")
	check(not pack.remove("bolt"), "o que não há")
	check(pack.remove("arrow", 42), "de dois espaços")
	check(pack.count("arrow") == 3 and pack.get_size() == 1, "sobram 3 em um")
	check(pack.take(0, 4).is_empty() and pack.take(9).is_empty(), "espaço curto ou inexistente")
	var taken := pack.take(0, 2)
	check(taken.item == "arrow" and taken.count == 2, "duas flechas")
	check(not pack.take(0).is_empty() and pack.is_empty(), "a última esvazia a mochila")
	check(pack.take(0).is_empty(), "e não sai outra")


func test_inventory_can_be_organized() -> void:
	var pack := Inventory.new()
	pack.add("torch")
	pack.add("healing_potion", 6)
	pack.add("longsword")
	check(pack.split(1, 2), "separar")
	check(pack.peek(1).count == 4 and pack.peek(2).count == 2, "em dois espaços")
	check(not pack.split(1, 4) and not pack.split(0, 1), "nada sobraria")
	check(pack.move(0, 3), "trocar de lugar")
	check(pack.peek(0).item == "longsword" and pack.peek(3).item == "torch", "trocaram")
	check(pack.move(2, 1), "juntar iguais")
	check(pack.get_size() == 3 and pack.peek(1).count == 6, "juntos: %s" % [pack.get_stacks()])
	pack.add("dagger")
	pack.sort()
	var order := pack.get_stacks().map(func(stack: Dictionary) -> String: return stack.item)
	check(
		order == ["dagger", "longsword", "healing_potion", "torch"],
		"por categoria e nome: %s" % [order]
	)
	check(not pack.move(0, 9) and not pack.move(1, 1), "lugares sem sentido")


func test_items_with_charges_last_until_the_last_one() -> void:
	var pack := Inventory.new()
	pack.add("healers_kit")
	for use in 9:
		check(pack.spend(0), "uso %d" % (use + 1))
	check(pack.peek(0).charges == 1, "sobra um")
	pack.spend(0)
	check(pack.is_empty(), "acabou")
	pack.add("healing_potion", 2)
	pack.spend(0)
	check(pack.count("healing_potion") == 1, "uma poção se gasta inteira")


func test_inventory_survives_as_plain_data() -> void:
	var pack := Inventory.new()
	pack.add("healers_kit")
	pack.spend(0)
	pack.add("arrow", 12)
	var saved: Dictionary = JSON.parse_string(JSON.stringify(pack.to_dict()))
	var other := Inventory.new()
	other.add("torch")
	other.load_dict(saved)
	check(other.get_stacks() == pack.get_stacks(), "igual: %s" % [other.get_stacks()])
	var equipment := Equipment.create({Equipment.MAIN_HAND: "mace", Equipment.OFF_HAND: "shield"})
	saved = JSON.parse_string(JSON.stringify(equipment.to_dict()))
	var worn := Equipment.new()
	worn.load_dict(saved)
	check(worn.to_dict() == equipment.to_dict(), "equipamento: %s" % [worn.to_dict()])


func test_hands_are_only_two() -> void:
	var equipment := Equipment.create({
		Equipment.MAIN_HAND: "longsword", Equipment.OFF_HAND: "shield"
	})
	var removed := equipment.put(Equipment.MAIN_HAND, Inventory.create_stack("greatsword"))
	check(removed.size() == 2, "a espada e o escudo saem: %s" % [removed])
	check(not equipment.has_shield(), "sem escudo")
	removed = equipment.put(Equipment.OFF_HAND, Inventory.create_stack("shield"))
	check(removed.size() == 1 and removed[0].item == "greatsword", "o escudo tira a espada grande")
	check(equipment.get_item(Equipment.MAIN_HAND) == null, "mão vazia")
	check(equipment.take(Equipment.MAIN_HAND).is_empty(), "nada para tirar")

	var dagger := ItemCatalog.find("dagger")
	check(Equipment.create({}).choose_slot(dagger) == Equipment.MAIN_HAND, "primeiro a principal")
	check(
		Equipment.create({Equipment.MAIN_HAND: "shortsword"}).choose_slot(dagger)
		== Equipment.OFF_HAND, "depois a outra"
	)
	check(
		Equipment.create({Equipment.MAIN_HAND: "longbow"}).choose_slot(dagger)
		== Equipment.MAIN_HAND, "o arco ocupa as duas"
	)
	check(
		Equipment.list_slots(ItemCatalog.find("longsword")) == ([Equipment.MAIN_HAND] as Array[String]),
		"só arma leve vai na outra mão"
	)
	check(Equipment.list_slots(ItemCatalog.find("torch")).is_empty(), "nem tudo se equipa")


func test_attunement_has_a_limit() -> void:
	var equipment := Equipment.create({
		Equipment.CLOAK: "cloak_of_protection", Equipment.LEFT_RING: "ring_of_protection",
		Equipment.HANDS: "gauntlets_of_ogre_power",
	})
	var stone := ItemCatalog.find("luckstone")
	check(not equipment.find_problem(stone, Equipment.AMULET).is_empty(), "o quarto, não")
	var amulet := ItemCatalog.find("periapt_against_poison")
	check(equipment.find_problem(amulet, Equipment.AMULET).is_empty(), "sem sintonia, sim")
	var cloak := ItemCatalog.find("cloak_of_elvenkind")
	check(equipment.find_problem(cloak, Equipment.CLOAK).is_empty(), "no lugar de outro, sim")
	check(not equipment.find_problem(cloak, Equipment.BOOTS).is_empty(), "capa não é bota")


func test_equipment_changes_the_sheet() -> void:
	var sheet := create_sheet_as("rogue", "human", {Attributes.DEXTERITY: 13})
	check(sheet.get_armor_class() == 11 + 2, "couro: %d" % sheet.get_armor_class())
	sheet.equipment.put(Equipment.CLOAK, Inventory.create_stack("cloak_of_protection"))
	sheet.equipment.put(Equipment.LEFT_RING, Inventory.create_stack("ring_of_protection"))
	check(sheet.get_armor_class() == 11 + 2 + 2, "dois itens de proteção")
	var save := D20Test.for_save(sheet, Attributes.WISDOM)
	check(save.get_total_modifier() == sheet.get_modifier(Attributes.WISDOM) + 2, "resistências")

	check(sheet.get_attribute(Attributes.STRENGTH) == 9, "Força 8, mais 1 de ser humano")
	sheet.equipment.put(Equipment.HANDS, Inventory.create_stack("gauntlets_of_ogre_power"))
	check(sheet.get_attribute(Attributes.STRENGTH) == 19, "manoplas")
	check(sheet.get_base_attribute(Attributes.STRENGTH) == 8, "a ficha não muda")

	var stealth := D20Test.for_skill(sheet, Skills.STEALTH)
	check(stealth.get_advantages().is_empty(), "sem botas")
	sheet.equipment.put(Equipment.BOOTS, Inventory.create_stack("boots_of_elvenkind"))
	stealth = D20Test.for_skill(sheet, Skills.STEALTH)
	check(stealth.get_advantages() == ["Botas élficas"], "com botas")


func test_untrained_armor_hinders_strength_and_dexterity() -> void:
	var sheet := create_sheet_as("mage", "human")
	var plate := Inventory.create_stack("plate")
	check(sheet.is_trained_in_armor(), "sem armadura, nada atrapalha")
	sheet.equipment.put(Equipment.ARMOR, plate)
	check(sheet.get_armor_class() == 18, "protege mesmo assim")
	check(not sheet.is_trained_in_armor(), "mago de placas")
	check(sheet.get_speed() == 20, "e sem força para elas")
	var hindered := func(test: D20Test) -> bool: return not test.get_disadvantages().is_empty()
	check(hindered.call(D20Test.for_save(sheet, Attributes.DEXTERITY)), "resistir com Destreza")
	check(not hindered.call(D20Test.for_save(sheet, Attributes.WISDOM)), "com Sabedoria, não")
	check(hindered.call(D20Test.for_skill(sheet, Skills.ATHLETICS)), "Atletismo")
	check(hindered.call(Attack.with_weapon(sheet, "quarterstaff").test), "atacar")


func test_magic_and_heavy_weapons_change_the_attack() -> void:
	var sheet := create_sheet_as("warrior", "human", {Attributes.STRENGTH: 15})
	var plain := Attack.with_weapon(sheet, "longsword")
	var magic := Attack.with_weapon(sheet, "longsword_1")
	check(magic.test.get_total_modifier() == plain.test.get_total_modifier() + 1, "ataque +1")
	check(plain.get_damage_text() == "1d8+3 cortante", plain.get_damage_text())
	check(magic.get_damage_text() == "1d8+4 cortante", magic.get_damage_text())
	check(
		Attack.with_weapon(sheet, "longsword_1", true).get_damage_text() == "1d10+4 cortante",
		"com as duas mãos"
	)
	check(
		Attack.with_weapon(sheet, "dagger", false, true).get_damage_text() == "1d4 perfurante",
		"a outra mão não soma o atributo"
	)
	check(
		Attack.with_weapon(sheet, Weapons.UNARMED).get_damage_text() == "4 contundente", "desarmado"
	)
	var small := create_sheet_as("warrior", "halfling")
	check(
		not Attack.with_weapon(small, "greataxe").test.get_disadvantages().is_empty(),
		"arma pesada para quem é pequeno"
	)
	check(Attack.with_weapon(small, "longsword").test.get_disadvantages().is_empty(), "comum")
	var elf := create_sheet_as("mage", "elf")
	check(Weapons.is_proficient("longsword_1", elf), "quem domina a comum domina a mágica")


func test_classes_start_with_what_they_can_use() -> void:
	for item in CharacterCatalog.CLASSES:
		var sheet := create_sheet_as(item.id, "human", {Attributes.STRENGTH: 12})
		for slot in item.starting_equipment:
			var worn := ItemCatalog.find(item.starting_equipment[slot])
			check(slot in Equipment.list_slots(worn), "%s: %s em %s" % [item.id, worn.id, slot])
		check(sheet.equipment.get_item(Equipment.MAIN_HAND) != null, "%s tem arma" % item.id)
		for item_id in item.starting_items:
			check(ItemCatalog.find_common(item_id) != null, "%s: existe %s" % [item.id, item_id])
			var weapon := ItemCatalog.find(item_id).weapon
			check(
				weapon.is_empty() or Weapons.is_proficient(item_id, sheet),
				"%s domina %s" % [item.id, item_id]
			)
			check(
				weapon.is_empty() or weapon.ammunition.is_empty()
				or item.starting_items.has(weapon.ammunition), "%s: munição" % item.id
			)


func test_character_files_do_not_keep_the_equipment() -> void:
	var sheet := create_sheet("Lia")
	sheet.equipment.put(Equipment.CLOAK, Inventory.create_stack("cloak_of_protection"))
	check("cloak" not in JSON.stringify(sheet.to_dict()), "o arquivo não muda")
	var copy := sheet.create_copy()
	check(copy.equipment.get_item(Equipment.CLOAK) != null, "a cópia leva o equipamento")
	copy.equipment.take(Equipment.CLOAK)
	check(sheet.equipment.get_item(Equipment.CLOAK) != null, "e não o divide com o original")
