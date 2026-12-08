extends TestSuite
## Cálculos de combate: iniciativa, ataques, dano, defesas, condições e vida. Nada aqui tem turnos.

var _dice := LoadedDice.new()
var _roller := DiceRoller.new(_dice)
var _count := 0


func test_attack_must_reach_the_armor_class() -> void:
	var sheet := create_sheet_as("warrior", "human", {Attributes.STRENGTH: 15})
	var target := create_sheet_as("rogue", "elf", {Attributes.DEXTERITY: 15})
	check(target.get_armor_class() == 14, "couro 11 + Destreza 3: %d" % target.get_armor_class())
	var attack := Attack.with_weapon(sheet, "longsword")
	check(attack.test.get_modifiers() == [
		{"reason": "Força", "value": 3}, {"reason": "Proficiência", "value": 2},
	], "atributo e proficiência: %s" % [attack.test.get_modifiers()])
	check(_attack(attack, [9], target.get_armor_class()).is_success, "9 + 5 iguala 14")
	check(not _attack(attack, [8], target.get_armor_class()).is_success, "8 + 5 não")


func test_natural_rolls_decide_attacks() -> void:
	var weak := Attack.new("Rato", "Mordida", "1", Damage.PIERCING)
	weak.test.add_modifier("Ataque", -4)
	var result := _attack(weak, [20], 30)
	check(result.total == 16 and result.is_success, "20 natural acerta qualquer armadura")
	check(Attack.is_critical(result), "e é crítico")
	var strong := Attack.new("Dragão", "Garra", "2d6+8", Damage.SLASHING)
	strong.test.add_modifier("Ataque", 14)
	result = _attack(strong, [1], 5)
	check(result.total == 15 and not result.is_success, "1 natural erra qualquer armadura")
	check(not Attack.is_critical(result, true), "errar nunca é crítico")
	result = _attack(strong, [19], 5)
	check(result.is_success and not Attack.is_critical(result), "19 é um acerto comum")


func test_natural_roll_is_the_one_that_counts() -> void:
	var attack := Attack.new("Lobo", "Mordida", "2d4+2", Damage.PIERCING)
	attack.test.add_disadvantage("Alvo distante")
	var result := _attack(attack, [20, 5], 4)
	check(result.is_success and not Attack.is_critical(result), "com desvantagem, vale o 5")
	attack = Attack.new("Lobo", "Mordida", "2d4+2", Damage.PIERCING)
	attack.test.add_advantage("Matilha")
	check(Attack.is_critical(_attack(attack, [1, 20], 30)), "com vantagem, vale o 20")

	var halfling := create_sheet_as("rogue", "halfling")
	result = _attack(Attack.with_weapon(halfling, "dagger"), [1, 15], 10)
	check(result.is_success and result.rerolled == 0, "a sorte do halfling salva o 1 natural")


func test_weapon_chooses_attribute_and_dice() -> void:
	var agile := {Attributes.STRENGTH: 8, Attributes.DEXTERITY: 15}
	var strong := {Attributes.STRENGTH: 15, Attributes.DEXTERITY: 8}
	var cases: Array[Array] = [
		# Classe, raça, atributos, arma, bônus do ataque, dados e ajuste do dano.
		["rogue", "human", agile, "dagger", 5, 4, 3],
		["rogue", "human", strong, "dagger", 5, 4, 3],
		["rogue", "human", agile, "shortbow", 5, 6, 3],
		["rogue", "human", strong, "shortbow", 1, 6, -1],
		["warrior", "human", agile, "longsword", 1, 8, -1],
		["mage", "human", strong, "longsword", 3, 8, 3],
		["mage", "elf", strong, "longsword", 4, 8, 2],
		["cleric", "human", strong, "mace", 5, 6, 3],
	]
	for case in cases:
		var sheet := create_sheet_as(case[0], case[1], case[2])
		var attack := Attack.with_weapon(sheet, case[3])
		var title := "%s %s com %s" % [case[0], case[1], case[3]]
		check(attack.test.get_total_modifier() == case[4], "%s: ataque %+d" % [
			title, attack.test.get_total_modifier()
		])
		_dice.load_values([case[5]])
		var damage := attack.roll_damage(_roller, _next_id())
		check(damage.amount == maxi(case[5] + case[6], 0), "%s: dano %d" % [title, damage.amount])
		check(_roller.get_history()[-1].expression == "1d%d%+d" % [case[5], case[6]], title)


func test_two_hands_and_bare_hands() -> void:
	var sheet := create_sheet_as("warrior", "human", {Attributes.STRENGTH: 15})
	Attack.with_weapon(sheet, "longsword", true).roll_damage(_roller, _next_id())
	check(_roller.get_history()[-1].expression == "1d10+3", "espada longa com as duas mãos")
	Attack.with_weapon(sheet, "mace", true).roll_damage(_roller, _next_id())
	check(_roller.get_history()[-1].expression == "1d6+3", "a maça não muda")

	var mage := create_sheet_as("mage", "human", {Attributes.STRENGTH: 8})
	var punch := Attack.with_weapon(mage, "unarmed")
	check(punch.test.get_total_modifier() == 1, "todos sabem socar: -1 + 2")
	var count := _roller.get_history().size()
	check(punch.roll_damage(_roller, _next_id()).amount == 0, "1 - 1 = 0, nunca negativo")
	var strong_punch := Attack.with_weapon(sheet, "unarmed")
	check(strong_punch.roll_damage(_roller, _next_id(), true).amount == 4, "sem dados a dobrar")
	check(_roller.get_history().size() == count, "nem a rolar")


func test_critical_doubles_only_the_dice() -> void:
	var attack := Attack.new("Lobo", "Mordida", "2d4+2", Damage.PIERCING)
	_dice.load_values([1, 2])
	var damage := attack.roll_damage(_roller, _next_id())
	check(damage.amount == 5 and not damage.is_critical, "1 + 2 + 2")
	_dice.load_values([1, 2, 3, 4])
	damage = attack.roll_damage(_roller, _next_id(), true)
	check(damage.amount == 12 and damage.is_critical, "1 + 2 + 3 + 4 + 2, com o ajuste uma vez")
	check(_roller.get_history()[-1].expression == "4d4+2", "quatro dados")


func test_damage_roll_is_not_repeated() -> void:
	var attack := Attack.new("Lobo", "Mordida", "2d4+2", Damage.PIERCING)
	_dice.load_values([4, 4, 1, 1])
	check(attack.roll_damage(_roller, "lobo").amount == 10, "primeiro pedido")
	check(attack.roll_damage(_roller, "lobo").amount == 10, "o mesmo pedido dá o mesmo dano")


func test_defenses_follow_the_order() -> void:
	var defenses := Defenses.new()
	defenses.resistances = [Damage.FIRE, Damage.FIRE, Damage.BLUDGEONING, Damage.COLD]
	defenses.vulnerabilities = [Damage.RADIANT, Damage.RADIANT, Damage.COLD]
	defenses.immunities = [Damage.POISON]
	var cases: Array[Array] = [
		[Damage.SLASHING, 7, 7, "sem defesa"],
		[Damage.FIRE, 7, 3, "metade para baixo, uma só vez"],
		[Damage.FIRE, 1, 0, "pode zerar"],
		[Damage.RADIANT, 7, 14, "dobro, uma só vez"],
		[Damage.COLD, 7, 6, "primeiro a metade, depois o dobro"],
		[Damage.POISON, 99, 0, "imune"],
		[Damage.BLUDGEONING, 25 - 5, 10, "os outros ajustes vêm antes"],
	]
	for case in cases:
		var final := defenses.get_final(Damage.new(case[1], case[0]))
		check(final == case[2], "%s: %d" % [case[3], final])
	check(Damage.new(-3, Damage.FIRE).amount == 0, "o dano nunca é negativo")

	var dwarf := Vitality.for_sheet(create_sheet_as("warrior", "dwarf"))
	check(dwarf.take([Damage.new(9, Damage.POISON)]) == 4, "o anão resiste ao veneno")


func test_damage_and_healing() -> void:
	var life := Vitality.new("Íris", 12)
	check(life.take([Damage.new(5, Damage.FIRE), Damage.new(2, Damage.COLD)]) == 7, "dois tipos")
	check(life.hit_points == 5, "12 - 7")
	check(life.heal(4) == 4 and life.hit_points == 9, "cura")
	check(life.heal(10) == 3 and life.hit_points == 12, "até o máximo")
	check(life.heal(-5) == 0 and life.hit_points == 12, "cura negativa não fere")


func test_temporary_hit_points_go_first() -> void:
	var life := Vitality.new("Íris", 12)
	life.gain_temporary(5)
	life.gain_temporary(3)
	check(life.temporary_hit_points == 5, "fica o maior, sem somar")
	life.take([Damage.new(7, Damage.FIRE)])
	check(life.temporary_hit_points == 0 and life.hit_points == 10, "5 temporários e 2 de verdade")
	life.gain_temporary(8)
	life.take([Damage.new(3, Damage.FIRE)])
	check(life.temporary_hit_points == 5 and life.hit_points == 10, "só os temporários")
	life.heal(2)
	check(life.temporary_hit_points == 5, "a cura não os recupera")

	life = Vitality.new("Íris", 12, 0)
	life.gain_temporary(4)
	check(life.is_dying and not life.conditions.can_act(), "não acordam ninguém")
	life.take([Damage.new(4, Damage.FIRE)])
	check(life.death_failures == 0, "mas protegem quem caiu")


func test_falling_and_dying() -> void:
	var life := Vitality.new("Íris", 12, 6)
	life.take([Damage.new(17, Damage.FIRE)])
	check(life.hit_points == 0 and life.is_dying and not life.is_dead, "sobram 11: cai")
	check(life.conditions.has(Conditions.UNCONSCIOUS), "inconsciente")
	check(life.heal(3) == 3 and not life.conditions.has(Conditions.UNCONSCIOUS), "a cura acorda")
	check(life.conditions.has(Conditions.PRONE), "mas continua no chão")

	life = Vitality.new("Íris", 12, 6)
	life.take([Damage.new(18, Damage.FIRE)])
	check(life.is_dead and not life.is_dying, "sobram 12, o máximo: morre na hora")
	check(life.heal(5) == 0 and life.hit_points == 0, "cura não ressuscita")
	check(life.take([Damage.new(5, Damage.FIRE)]) == 0, "nem há mais o que ferir")

	var wolf := Vitality.new("Lobo", 11)
	wolf.dies_at_zero = true
	wolf.take([Damage.new(11, Damage.SLASHING)])
	check(wolf.is_dead, "um inimigo comum morre a 0")


func test_damage_while_down() -> void:
	var life := Vitality.new("Íris", 12, 0)
	life.take([Damage.new(1, Damage.FIRE)])
	check(life.death_failures == 1, "qualquer dano é uma falha")
	life.take([Damage.new(1, Damage.FIRE, true), Damage.new(1, Damage.COLD)])
	check(life.is_dead, "um crítico, duas")
	life = Vitality.new("Íris", 12, 0)
	life.take([Damage.new(12, Damage.FIRE)])
	check(life.is_dead, "e o máximo de uma vez mata")
	life = Vitality.new("Íris", 12, 0)
	life.stabilize()
	life.take([Damage.new(2, Damage.FIRE)])
	check(not life.is_stable and life.death_failures == 1, "ferir quem estava estável")


func test_death_saves() -> void:
	var life := Vitality.new("Íris", 12, 0)
	for value: int in [10, 9, 10, 9]:
		_resist_death(life, value)
	check(life.death_successes == 2 and life.death_failures == 2, "não precisam ser seguidos")
	_resist_death(life, 11)
	check(life.is_stable and life.hit_points == 0, "três sucessos estabilizam")
	check(life.death_successes == 0 and life.death_failures == 0, "e zeram a conta")
	check(life.conditions.has(Conditions.UNCONSCIOUS), "ainda inconsciente")
	check(life.roll_death_save(_roller, _next_id()) == null, "não rola mais")

	life = Vitality.new("Íris", 12, 0)
	_resist_death(life, 1)
	check(life.death_failures == 2, "1 natural: duas falhas")
	_resist_death(life, 5)
	check(life.is_dead, "três falhas matam")

	life = Vitality.new("Íris", 12, 0)
	_resist_death(life, 4)
	_resist_death(life, 20)
	check(life.hit_points == 1 and life.conditions.can_act(), "20 natural: acorda com 1 ponto")
	check(life.death_failures == 0, "com a conta zerada")


func test_death_save_counts_once() -> void:
	var life := Vitality.new("Íris", 12, 0)
	_dice.load_values([5, 5])
	var first := life.roll_death_save(_roller, "morte")
	check(life.roll_death_save(_roller, "morte").total == first.total, "o mesmo resultado")
	check(life.death_failures == 1, "uma só falha")


func test_death_save_uses_race_and_exhaustion() -> void:
	var sheet := create_sheet_as("cleric", "halfling")
	sheet.hit_points = 0
	var life := Vitality.for_sheet(sheet)
	_dice.load_values([1, 12])
	life.roll_death_save(_roller, _next_id())
	check(life.death_successes == 1, "a sorte vale também aqui")
	life.conditions.exhaustion = 3
	_dice.load_values([15, 2])
	life.roll_death_save(_roller, _next_id())
	check(life.death_failures == 1, "e a exaustão atrapalha")


func test_exhaustion_adds_up() -> void:
	var life := Vitality.new("Íris", 13)
	var conditions := life.conditions
	var expected: Array[Array] = [
		# Teste, ataque, resistência, deslocamento e máximo de pontos, em cada nível.
		[false, false, false, 30, 13], [true, false, false, 30, 13], [true, false, false, 15, 13],
		[true, true, true, 15, 13], [true, true, true, 15, 6], [true, true, true, 0, 6],
	]
	for level in expected.size():
		conditions.exhaustion = level
		check([
			_is_hindered(conditions.affect_check), _is_hindered(conditions.affect_attack),
			_is_hindered(conditions.affect_save), conditions.get_speed(30), life.max_hit_points,
		] == expected[level], "nível %d" % level)
	check(life.hit_points == 6, "os pontos que passavam do máximo se perdem")
	conditions.exhaustion = 0
	check(life.max_hit_points == 13 and life.hit_points == 6, "e não voltam sozinhos")
	conditions.exhaustion = 9
	check(conditions.exhaustion == 6 and life.is_dead, "o sexto nível mata")


## Para cada condição: o que muda nos testes, nos ataques dela, nos ataques contra ela de perto e de
## longe, se age, quanto anda e se falha ao resistir com Força. 1 é vantagem, e -1, desvantagem.
func test_every_condition() -> void:
	var expected: Dictionary[String, Array] = {
		Conditions.BLINDED: [0, -1, 1, 1, true, 30, false],
		Conditions.CHARMED: [0, 0, 0, 0, true, 30, false],
		Conditions.DEAFENED: [0, 0, 0, 0, true, 30, false],
		Conditions.FRIGHTENED: [-1, -1, 0, 0, true, 30, false],
		Conditions.GRAPPLED: [0, 0, 0, 0, true, 0, false],
		Conditions.INCAPACITATED: [0, 0, 0, 0, false, 30, false],
		Conditions.INVISIBLE: [0, 1, -1, -1, true, 30, false],
		Conditions.PARALYZED: [0, 0, 1, 1, false, 0, true],
		Conditions.PETRIFIED: [0, 0, 1, 1, false, 0, true],
		Conditions.POISONED: [-1, -1, 0, 0, true, 30, false],
		Conditions.PRONE: [0, -1, 1, -1, true, 30, false],
		Conditions.RESTRAINED: [0, -1, 1, 1, true, 0, false],
		Conditions.STUNNED: [0, 0, 1, 1, false, 0, true],
		# De longe, a vantagem contra o inconsciente e a desvantagem contra o caído se anulam.
		Conditions.UNCONSCIOUS: [0, -1, 1, 0, false, 0, true],
	}
	check(Conditions.NAMES.size() == 15, "as 15 do SRD")
	for condition in Conditions.NAMES:
		if condition == Conditions.EXHAUSTION:
			continue
		var conditions := Conditions.new()
		check(conditions.add(condition) and conditions.has(condition), condition)
		var found := [
			_get_effect(conditions.affect_check), _get_effect(conditions.affect_attack),
			_get_effect(conditions.affect_attack_against.bind(true)),
			_get_effect(conditions.affect_attack_against.bind(false)),
			conditions.can_act(), conditions.get_speed(30),
			conditions.fails_save(Attributes.STRENGTH),
		]
		check(found == expected[condition], "%s: %s" % [condition, found])
		check(not conditions.fails_save(Attributes.WISDOM), "%s: com Sabedoria, rola" % condition)


func test_condition_details() -> void:
	var conditions := Conditions.new()
	conditions.add(Conditions.RESTRAINED)
	check(_is_hindered(conditions.affect_save.bind(Attributes.DEXTERITY)), "preso: Destreza")
	check(not _is_hindered(conditions.affect_save.bind(Attributes.WISDOM)), "só ela")

	conditions = Conditions.new()
	conditions.add(Conditions.FRIGHTENED, "lobo")
	check(not _is_hindered(conditions.affect_check.bind(false)), "sem ver a causa, não há medo")
	check(conditions.get_sources(Conditions.FRIGHTENED) == ["lobo"], "sabe quem assusta")

	for condition: String in [Conditions.PARALYZED, Conditions.UNCONSCIOUS, Conditions.STUNNED]:
		conditions = Conditions.new()
		conditions.add(condition)
		var is_expected := condition != Conditions.STUNNED
		check(conditions.is_helpless(true) == is_expected, "%s: crítico de perto" % condition)
		check(not conditions.is_helpless(false), "%s: de longe, não" % condition)
	var result := _attack(Attack.new("Lobo", "Mordida", "2d4", Damage.PIERCING), [15], 10)
	check(Attack.is_critical(result, true), "acertar quem não se defende é crítico")

	conditions = Conditions.new()
	conditions.add(Conditions.BLINDED)
	conditions.add(Conditions.DEAFENED)
	check(not conditions.can_see() and not conditions.can_hear(), "cego e surdo")


func test_same_condition_from_two_sources() -> void:
	var conditions := Conditions.new()
	check(conditions.add(Conditions.POISONED, "cobra"), "primeiro veneno")
	check(not conditions.add(Conditions.POISONED, "cobra"), "o mesmo não conta de novo")
	check(conditions.add(Conditions.POISONED, "chá"), "outro veneno")
	var test := D20Test.new("Íris", "Teste")
	conditions.affect_check(test)
	check(test.get_disadvantages() == ["Envenenamento"], "o efeito não piora")
	conditions.remove(Conditions.POISONED, "cobra")
	check(conditions.has(Conditions.POISONED), "o outro continua")
	check(conditions.remove(Conditions.POISONED, "chá"), "acabou")
	check(not conditions.has(Conditions.POISONED) and conditions.get_all().is_empty(), "livre")
	check(not conditions.remove(Conditions.POISONED, "chá"), "não há o que tirar")


func test_stone_resists_everything() -> void:
	var life := Vitality.new("Íris", 20)
	life.conditions.add(Conditions.POISONED)
	life.conditions.add(Conditions.PETRIFIED)
	check(not life.conditions.has(Conditions.POISONED), "o veneno fica suspenso")
	check(not life.conditions.add(Conditions.POISONED, "cobra"), "e outro não pega")
	check(life.take([Damage.new(9, Damage.THUNDER)]) == 4, "metade de qualquer dano")
	check(life.take([Damage.new(9, Damage.POISON)]) == 0, "nada de veneno")
	life.conditions.remove(Conditions.PETRIFIED)
	check(life.conditions.has(Conditions.POISONED), "o veneno volta com a carne")


func test_initiative_order() -> void:
	var quick := create_sheet_as("rogue", "elf", {Attributes.DEXTERITY: 15})
	var test := Initiative.create_test(quick)
	check(test.title == "Iniciativa" and test.get_total_modifier() == 3, "teste de Destreza")
	var order := Initiative.new()
	_add_initiative(order, "lento", 10, 8)
	_add_initiative(order, "primeiro lobo", 14, 15)
	_add_initiative(order, "segundo lobo", 14, 15)
	_add_initiative(order, "ágil", 14, 17)
	_add_initiative(order, "sortudo", 20, 10)
	check(order.get_order() == [
		"sortudo", "ágil", "primeiro lobo", "segundo lobo", "lento"
	], "total, Destreza e ordem de entrada: %s" % [order.get_order()])
	_dice.load_values([20])
	check(not order.add("lento", test.roll(_roller, _next_id()), 8), "ninguém entra duas vezes")
	_dice.load_values([1])
	check(test.roll(_roller, _next_id()).total == 4, "1 natural não tem nada de especial")


## Um ataque inteiro, do jeito que o combate fará.
func test_whole_attack() -> void:
	var sheet := create_sheet_as("warrior", "human", {Attributes.STRENGTH: 15})
	var target := Vitality.new("Lobo", 11)
	target.conditions.add(Conditions.PRONE)
	var attacker := Vitality.for_sheet(sheet)
	var attack := Attack.with_weapon(sheet, "longsword")
	attacker.conditions.affect_attack(attack.test)
	target.conditions.affect_attack_against(attack.test, true)
	var result := _attack(attack, [4, 20], 13)
	check(result.advantages == ["Alvo: Queda"] and result.is_success, "vantagem contra o caído")
	var is_critical := Attack.is_critical(result, target.conditions.is_helpless(true))
	_dice.load_values([3, 4])
	var damage := attack.roll_damage(_roller, _next_id(), is_critical)
	check(target.take([damage]) == 10 and target.hit_points == 1, "3 + 4 + 3")


func _attack(attack: Attack, values: Array[int], armor_class: int) -> D20Result:
	_dice.load_values(values)
	return attack.roll(_roller, _next_id(), armor_class)


func _resist_death(life: Vitality, value: int) -> void:
	_dice.load_values([value])
	life.roll_death_save(_roller, _next_id())


func _add_initiative(order: Initiative, id: String, total: int, dexterity: int) -> void:
	_dice.load_values([total])
	order.add(id, D20Test.new(id, "Iniciativa").roll(_roller, _next_id()), dexterity)


## 1 se o teste ganha vantagem, -1 se ganha desvantagem.
func _get_effect(affect: Callable) -> int:
	var test := D20Test.new("Íris", "Teste")
	affect.call(test)
	return {
		D20Test.Stance.NORMAL: 0, D20Test.Stance.ADVANTAGE: 1, D20Test.Stance.DISADVANTAGE: -1
	}[test.get_stance()]


func _is_hindered(affect: Callable) -> bool:
	return _get_effect(affect) < 0


func _next_id() -> String:
	_count += 1
	return "combate%d" % _count
