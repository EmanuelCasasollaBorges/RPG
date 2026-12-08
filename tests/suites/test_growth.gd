extends TestSuite
## Subida de nível, magias conhecidas, usos dos talentos e o que cada descanso devolve.

const _MIND := {
	Attributes.INTELLIGENCE: 15, Attributes.WISDOM: 15, Attributes.CONSTITUTION: 13
}
const _BODY := {Attributes.STRENGTH: 15, Attributes.DEXTERITY: 14, Attributes.CONSTITUTION: 13}


func test_first_level_waits_for_choices() -> void:
	var hero := _create("warrior", _BODY, 0)
	check(hero.get_next_level() == 1, "as escolhas do primeiro nível")
	check(not hero.sheet.growth.has("second_wind"), "ainda sem talentos")
	var plan := hero.plan_level()
	var style := plan.find_choice("fighting_style")
	check(style.options.size() == 6 and style.picks == ["dueling"], "já com uma sugestão")
	check(plan.find_pick_problem(style, "archery") != "", "só cabe um estilo")
	plan.unpick(style, "dueling")
	check(hero.grow(plan) == "Estilo de Luta: falta 1.", "sem escolher, não sobe")
	check(plan.pick(style, "defense") == "", "troca")
	var armor_class := hero.sheet.get_armor_class()
	check(hero.grow(plan) == "", "aceita")
	check(hero.sheet.get_armor_class() == armor_class + 1, "Defesa vale na hora")
	check(hero.get_next_level() == 0, "nada mais espera")
	check(hero.grow(plan) != "", "o mesmo plano não vale duas vezes")


func test_experience_opens_one_level_at_a_time() -> void:
	var hero := _create("warrior", _BODY, 1)
	hero.sheet.experience = 299
	check(hero.get_next_level() == 0, "falta um ponto")
	hero.sheet.experience = 900
	check(hero.get_next_level() == 2, "um nível de cada vez")
	var before := hero.vitality.max_hit_points
	hero.grow(hero.plan_level())
	check(hero.sheet.level == 2 and hero.get_next_level() == 3, "agora o terceiro")
	# Metade do d10 mais 1, e a Constituição 14.
	check(hero.vitality.max_hit_points == before + 8, "6 + 2 de vida")
	hero.grow_alone()
	check(hero.sheet.level == 3, "até onde a experiência leva")
	hero.sheet.experience = 355_000
	hero.grow_alone()
	check(hero.sheet.level == TalentSchema.READY_LEVELS, "e até onde o jogo descreve")


func test_hurt_hero_keeps_the_wounds() -> void:
	var hero := _create("rogue", _BODY, 1)
	hurt(hero.vitality, 3)
	var missing := hero.vitality.max_hit_points - 3
	hero.sheet.experience = 300
	hero.grow_alone()
	check(hero.vitality.max_hit_points - hero.vitality.hit_points == missing, "só o novo entrou")


func test_each_class_gets_its_talents_on_time() -> void:
	var expected := {
		"warrior": [
			["fighting_style", "second_wind"], ["action_surge"], ["improved_critical"],
			["attribute_4"], ["extra_attack"],
		],
		"rogue": [
			["expertise", "sneak_attack"], ["cunning_action"], ["fast_hands"], ["attribute_4"],
			["uncanny_dodge"],
		],
		"mage": [["spellbook", "arcane_recovery"], ["sculpt_spells"], [], ["attribute_4"], []],
		"cleric": [
			["disciple_of_life"], ["channel_divinity", "turn_undead", "preserve_life"], [],
			["attribute_4"], ["destroy_undead"],
		],
	}
	for class_id: String in expected:
		for level in range(1, 6):
			var found := TalentCatalog.list_at(class_id, level).map(
				func(talent: Talent) -> String: return talent.id
			)
			check(found == expected[class_id][level - 1], "%s %d: %s" % [class_id, level, found])


func test_attributes_improve_at_the_fourth_level() -> void:
	var hero := _create("warrior", _BODY, 3)
	hero.sheet.experience = 2_700
	var plan := hero.plan_level()
	var choice := plan.find_choice("attribute_4")
	for option: String in choice.picks.duplicate():
		plan.unpick(choice, option)
	check(plan.pick(choice, "strength") == "" and plan.pick(choice, "strength") == "", "2 no mesmo")
	check(plan.pick(choice, "dexterity") != "", "só dois pontos")
	hero.grow(plan)
	check(hero.sheet.get_attribute("strength") == 18, "16 + 2")
	hero.sheet.growth.increases.strength = 4
	hero.sheet.level = 3
	var late := LevelPlan.new(hero, 4)
	choice = late.find_choice("attribute_4")
	check("strength" not in choice.picks, "a sugestão respeita o máximo")
	late.unpick(choice, choice.picks[0])
	check(late.find_pick_problem(choice, "strength") == "Já está no máximo.", "ninguém passa de 20")


func test_constitution_counts_for_every_level() -> void:
	var hero := _create("warrior", _BODY, 3)
	hero.sheet.experience = 2_700
	var before := hero.vitality.max_hit_points
	var plan := hero.plan_level()
	var choice := plan.find_choice("attribute_4")
	for option: String in choice.picks.duplicate():
		plan.unpick(choice, option)
	plan.pick(choice, "constitution")
	plan.pick(choice, "constitution")
	hero.grow(plan)
	# 14 vira 16: +1 por nível, nos quatro níveis, além dos 8 do nível novo.
	check(hero.vitality.max_hit_points == before + 8 + 4, "%d" % hero.vitality.max_hit_points)


func test_rogue_doubles_the_proficiency() -> void:
	var hero := _create("rogue", _BODY, 0)
	choose_skills(hero.sheet)
	var plan := hero.plan_level()
	var choice := plan.find_choice("expertise")
	check(choice.options.any(
		func(option: Dictionary) -> bool: return option.id == "thieves_tools"
	), "as ferramentas servem")
	var skill: String = hero.sheet.get_skills()[0]
	for option: String in choice.picks.duplicate():
		plan.unpick(choice, option)
	plan.pick(choice, skill)
	plan.pick(choice, "thieves_tools")
	var before := D20Test.for_skill(hero.sheet, skill).get_total_modifier()
	hero.grow(plan)
	check(D20Test.for_skill(hero.sheet, skill).get_total_modifier() == before + 2, "+2 na perícia")
	var lock := D20Test.for_ability(hero.sheet, Attributes.DEXTERITY, "", "thieves_tools")
	check(lock.get_total_modifier() == 2 + 4, "Destreza 15 e proficiência em dobro")


func test_mage_knows_prepares_and_learns() -> void:
	var hero := _create("mage", _MIND, 1)
	var magic := hero.magic
	check(magic.cantrips.size() == 3, "três truques")
	check(magic.book.size() == 6, "seis magias no livro")
	check(magic.get_prepared_limit() == 4, "Inteligência 16 e nível 1")
	check(magic.prepared.size() == 4, "já com sugestões")
	check(magic.get_max_slots(1) == 2 and magic.get_max_slots(2) == 0, "dois espaços")
	var unprepared: Array = magic.book.filter(
		func(spell: String) -> bool: return spell not in magic.prepared
	)
	check(magic.prepare(unprepared[0]).begins_with("Já há 4"), "o limite vale")
	check(magic.forget(magic.prepared[0]) == "", "no começo, pode trocar")
	check(magic.prepare(unprepared[0]) == "", "outra no lugar")
	check(magic.prepare("fireball") != "", "fora do livro, não")
	magic.spend_slot(1)
	check(magic.forget(magic.prepared[0]) == "Só depois de um descanso longo.", "agora, não")
	hero.take_long_rest()
	check(magic.forget(magic.prepared[0]) == "", "depois de dormir, sim")
	hero.sheet.experience = 6_500
	hero.grow_alone()
	check(magic.book.size() == 14 and magic.cantrips.size() == 4, "duas por nível")
	check("fireball" in magic.book, "a sugestão do quinto nível")
	var slots := [1, 2, 3].map(magic.get_max_slots)
	check(slots == [4, 3, 2], "%s" % [slots])


func test_cleric_prepares_from_the_whole_list() -> void:
	var hero := _create("cleric", _MIND, 1)
	var magic := hero.magic
	check(not magic.has_book() and magic.get_prepared_limit() == 4, "Sabedoria e nível")
	check(magic.is_ready("bless") and magic.is_ready("cure_wounds"), "o domínio já deixa prontas")
	check("bless" not in magic.prepared, "sem contar no limite")
	check(not magic.is_ready("spiritual_weapon"), "ainda não")
	check(hero.sheet.has_armor("heavy"), "o domínio ensina a armadura pesada")
	hero.sheet.experience = 900
	hero.grow_alone()
	check(magic.is_ready("spiritual_weapon"), "com o terceiro nível")


func test_elf_knows_one_more_cantrip() -> void:
	var hero := Hero.new(create_sheet_as("warrior", "elf", _BODY))
	var plan := hero.plan_level()
	check(plan.find_choice(TalentSchema.RACE_CANTRIP).count == 1, "um truque de mago")
	hero.grow(plan)
	var spell := SpellCatalog.find(hero.magic.race_cantrip)
	check(hero.magic.is_ready(spell.id), "que pode conjurar")
	check(hero.magic.get_attribute(spell) == Attributes.INTELLIGENCE, "com a Inteligência")
	check(hero.magic.get_prepared_limit() == 0 and not hero.magic.is_caster(), "e mais nada")
	var mage := Hero.new(create_sheet_as("mage", "elf", _MIND))
	mage.grow_alone()
	check(mage.magic.race_cantrip not in mage.magic.cantrips, "sem repetir os da classe")


func test_casting_needs_a_slot_and_known_armor() -> void:
	var hero := _create("mage", _MIND, 1)
	var missile := SpellCatalog.find("magic_missile")
	var bolt := SpellCatalog.find("fire_bolt")
	check(hero.magic.list_slots_for(missile) == [1], "nível 1")
	check(hero.magic.find_problem(missile, 2) == "Não há espaço para essa magia.", "sem nível 2")
	hero.magic.spend_slot(1)
	hero.magic.spend_slot(1)
	check(hero.magic.find_problem(missile, 1).contains("acabaram"), "acabaram")
	check(hero.magic.find_problem(bolt, 0) == "", "o truque continua")
	check(hero.magic.get_difficulty(missile) == 13, "8 + 2 + 3")
	check(hero.magic.get_attack_bonus(bolt) == 5, "2 + 3")
	hero.pack.add("chain_mail")
	hero.equip(hero.pack.find("chain_mail"))
	check(hero.magic.find_problem(bolt, 0).contains("armadura"), "na cota, não conjura")


func test_short_rest_returns_only_its_part() -> void:
	var warrior := _create("warrior", _BODY, 2)
	warrior.talent_uses.spend("second_wind")
	warrior.talent_uses.spend("action_surge")
	check(warrior.talent_uses.find_problem("second_wind") != "", "já usou")
	check(warrior.needs_rest(Hero.SHORT_REST), "o descanso ajuda")
	_rest(warrior)
	check(warrior.talent_uses.find_problem("second_wind") == "", "voltou")
	check(not warrior.needs_rest(Hero.SHORT_REST), "nada mais a recuperar")

	var cleric := _create("cleric", _MIND, 2)
	cleric.talent_uses.spend("turn_undead")
	check(cleric.talent_uses.find_problem("preserve_life") != "", "os dois gastam a mesma energia")
	cleric.magic.spend_slot(1)
	_rest(cleric)
	check(cleric.talent_uses.find_problem("preserve_life") == "", "a divindade volta")
	check(cleric.magic.get_slots_left(1) == 2, "os espaços, não")
	cleric.take_long_rest()
	check(cleric.magic.get_slots_left(1) == 3, "só dormindo")


func test_arcane_recovery_happens_once_a_day() -> void:
	var mage := _create("mage", _MIND, 3)
	for level: int in [2, 2, 1, 1]:
		mage.magic.spend_slot(level)
	_rest(mage)
	# Metade de 3, arredondada para cima: dois níveis.
	check(mage.magic.get_slots_left(2) == 1, "um espaço de nível 2")
	check(mage.magic.get_slots_left(1) == 2, "e nenhum dos outros")
	_rest(mage)
	check(mage.magic.get_slots_left(1) == 2, "o segundo descanso não devolve nada")
	mage.take_long_rest()
	check(mage.magic.get_slots_left(1) == 4, "a noite devolve tudo")
	mage.magic.spend_slot(1)
	_rest(mage)
	check(mage.magic.get_slots_left(1) == 4, "e a recuperação do dia")


func test_boons_end_when_they_should() -> void:
	var expected := {
		"minute": SpellLife.Moment.BATTLE_END, "ten_minutes": SpellLife.Moment.BATTLE_END,
		"hour": SpellLife.Moment.SHORT_REST, "eight_hours": SpellLife.Moment.LONG_REST,
	}
	for duration: String in expected:
		var boons := Boons.new()
		boons.add("test", "Teste", {"armor_class": 1}, {"duration": duration})
		for moment: SpellLife.Moment in SpellLife.Moment.values():
			var copy := Boons.new()
			copy.load_dict(boons.to_dict())
			SpellLife.expire(copy, moment)
			check(
				copy.has("test") == (moment < expected[duration]), "%s em %d" % [duration, moment]
			)


func test_armor_ends_mage_armor() -> void:
	var mage := _create("mage", _MIND, 1)
	var before := mage.get_armor_class()
	mage.vitality.boons.add("mage_armor", "Armadura Arcana", {"armor_class": 3, "unarmored": true})
	check(mage.get_armor_class() == before + 3, "13 mais a Destreza")
	mage.pack.add("leather")
	mage.equip(mage.pack.find("leather"))
	check(not mage.vitality.boons.has("mage_armor"), "a armadura encerra a magia")


func test_everything_is_saved() -> void:
	var hero := _create("mage", _MIND, 5)
	hero.magic.spend_slot(3)
	hero.magic.concentration = {"spell": "detect_magic", "level": 1}
	hero.vitality.boons.add("aid", "Auxílio", {"hit_points": 5}, {"duration": "eight_hours"})
	hurt(hero.vitality, 20)
	var saved := hero.to_dict()
	var copy := _create("mage", _MIND, 0)
	copy.load_dict(JSON.parse_string(JSON.stringify(saved)))
	check(copy.sheet.level == 5 and copy.get_next_level() == 0, "o nível")
	check(copy.magic.get_slots_left(3) == 1, "os espaços")
	check(copy.magic.list_ready().size() == hero.magic.list_ready().size(), "as magias")
	check(copy.sheet.growth.has("sculpt_spells"), "os talentos")
	check(copy.vitality.max_hit_points == hero.vitality.max_hit_points, "a vida máxima")
	check(copy.vitality.hit_points == 20, "e a atual: %d" % copy.vitality.hit_points)
	copy.vitality.boons.remove("aid")
	check(copy.vitality.max_hit_points == hero.vitality.max_hit_points - 5, "sem somar em dobro")


func test_saved_sheet_never_gets_the_progress() -> void:
	var hero := _create("mage", _MIND, 5)
	var data := hero.sheet.to_dict()
	for field: String in ["growth", "talents", "magic", "spells"]:
		check(not data.has(field), "o arquivo não tem '%s'" % field)


func _create(class_id: String, attributes: Dictionary, level: int) -> Hero:
	var hero := Hero.new(create_sheet_as(class_id, "human", attributes))
	if level > 0:
		hero.sheet.experience = Progression.get_experience_for(level)
		hero.grow_alone()
	return hero


func _rest(hero: Hero) -> void:
	hero.take_short_rest(DiceRoller.new(DiceSource.from_seed(7)), "rest", 0)
