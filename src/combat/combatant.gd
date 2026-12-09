class_name Combatant
extends RefCounted
## Alguém em uma luta: um herói ou uma criatura, com o lugar, a vida e o que ainda pode fazer no
## turno.
##
## Só responde perguntas sobre si. Quem confere e executa os comandos é a `Battle`.

enum Team { HEROES, ENEMIES }

const NO_PLAYER := -1

## Único na luta, como `hero_0` ou `wolf_2`.
var id: String
var name: String
var team: Team
## Vaga de quem o comanda, ou `NO_PLAYER`.
var player := NO_PLAYER
## Ficha de um herói, ou `null`.
var sheet: CharacterSheet
## Criatura do catálogo, ou `null`.
var creature: Creature
var vitality: Vitality
## Mochila de um herói, ou `null`.
var pack: Inventory
## Magias de um herói, ou `null`.
var magic: Spellcasting
## Talentos de classe de um herói, ou `null`.
var talents: TalentUses
## Grupo de inimigos a que pertence no encontro.
var group := ""
## Um dos comportamentos de `CreatureSchema`.
var behavior := ""

var cell := Vector2i.ZERO
## Total da iniciativa.
var initiative := 0

var has_action := false
var has_bonus_action := false
var has_reaction := false
## Ataques que restam da ação de atacar.
var attacks_left := 0
## Movimento gasto no turno, em pés.
var movement_used := 0
## Quantas vezes o deslocamento foi somado de novo.
var dash_count := 0

## Interação livre do turno, que serve para trocar de arma.
var has_interaction := true
## Já atacou com uma arma leve: pode atacar com a da outra mão.
var has_light_attack := false
## Conjurou com a ação bônus, ou gastou um espaço, neste turno.
var has_cast_bonus := false
var has_cast_spell := false
## Turno do último Ataque Furtivo, como em `Battle.get_turn_key`.
var last_sneak := ""
## Armas lentas que já dispararam com a ação em curso.
var fired: Array[String] = []
## Munição gasta e armas arremessadas na luta, com a quantidade de cada uma.
var spent_ammunition: Dictionary[String, int] = {}
var thrown_weapons: Dictionary[String, int] = {}
## O que tinha em cada mão no começo da luta.
var first_hands: Dictionary[String, String] = {}
## Arma que saiu da outra mão para dar lugar a uma que ocupa as duas.
var stowed_weapon := ""

## Perde o primeiro turno.
var is_surprised := false
var is_dodging := false
var is_disengaged := false
## Os inimigos não sabem onde ele está.
var is_hidden := false
## Última casa em que os inimigos o viram.
var last_seen := Vector2i.ZERO
## Ataque preparado, à espera de um alvo, ou `null`.
var readied: Strike
## Rodada em que morreu.
var death_round := 0
## Saiu da luta por vontade própria.
var has_left := false
## Largou as armas: saiu da luta, mas foi vencido. Também tem `has_left`.
var has_surrendered := false

var conditions: Conditions:
	get:
		return vitality.conditions
## Lado do espaço que ocupa, em casas.
var size: int:
	get:
		return BodySize.get_cells(get_size_name())

var _strikes: Array[Strike] = []


## Sem `hero_magic` e `hero_talents`, só luta com o que carrega.
static func from_hero(
	slot: int, hero_sheet: CharacterSheet, hero_vitality: Vitality, hero_pack: Inventory,
	hero_magic: Spellcasting = null, hero_talents: TalentUses = null
) -> Combatant:
	var combatant := Combatant.new()
	combatant.id = Spellcasting.CASTER_ID % slot
	combatant.name = hero_sheet.character_name
	combatant.team = Team.HEROES
	combatant.player = slot
	combatant.sheet = hero_sheet
	combatant.vitality = hero_vitality
	combatant.pack = hero_pack
	combatant.magic = hero_magic
	combatant.talents = hero_talents
	for hand: String in [Equipment.MAIN_HAND, Equipment.OFF_HAND]:
		var item := hero_sheet.equipment.get_item(hand)
		if item != null:
			combatant.first_hands[hand] = item.id
	return combatant


## `number` distingue as criaturas iguais, a partir de 1. `own_name` é o nome de uma que não precisa
## do número, como a única da espécie ou alguém com nome próprio.
static func from_creature(
	creature_id: String, number := 1, creature_behavior := "", own_name := ""
) -> Combatant:
	var combatant := Combatant.new()
	var definition := CreatureCatalog.find(creature_id)
	combatant.id = "%s_%d" % [creature_id, number]
	combatant.name = "%s %d" % [definition.name, number] if own_name.is_empty() else own_name
	combatant.team = Team.ENEMIES
	combatant.creature = definition
	combatant.behavior = (
		definition.behavior if creature_behavior.is_empty() else creature_behavior
	)
	combatant.vitality = Vitality.new(combatant.name, definition.hit_points)
	combatant.vitality.dies_at_zero = true
	combatant.vitality.defenses = definition.create_defenses()
	combatant.conditions.immunities.assign(definition.condition_immunities)
	for attack: Dictionary in definition.attacks:
		combatant._strikes.append(Strike.from_creature(combatant.name, attack))
	if definition.is_caster():
		combatant.magic = CreatureMagic.new(definition)
	return combatant


func is_hero() -> bool:
	return team == Team.HEROES


func is_against(other: Combatant) -> bool:
	return team != other.team


## Na arena e vivo, mesmo que caído.
func is_present() -> bool:
	return not has_left and not vitality.is_dead


## Na arena e com pontos de vida.
func is_standing() -> bool:
	return is_present() and vitality.hit_points > 0


## Capaz de agir e de reagir.
func is_able() -> bool:
	return is_present() and conditions.can_act()


func can_react() -> bool:
	return (
		is_able() and has_reaction and not is_surprised
		and not vitality.boons.is_any("no_reactions")
	)


func get_size_name() -> String:
	return sheet.race.size if sheet != null else creature.size


## Um dos `CreatureSchema.KINDS`.
func get_kind() -> String:
	return "humanoid" if creature == null else creature.kind


func get_armor_class() -> int:
	if sheet == null:
		return creature.armor_class + vitality.boons.get_armor_bonus(false)
	return sheet.get_armor_class() + vitality.boons.get_armor_bonus(sheet.is_unarmored())


## Deslocamento agora, em pés, já com as magias e as condições.
func get_speed() -> int:
	var speed := sheet.get_speed() if sheet != null else creature.speed
	return conditions.get_speed(maxi(speed + vitality.boons.get_speed_bonus(), 0))


## Movimento que resta no turno, em pés.
func get_movement_left() -> int:
	return maxi(get_speed() * (1 + dash_count) - movement_used, 0)


func get_attribute(attribute: String) -> int:
	return sheet.get_attribute(attribute) if sheet != null else creature.get_attribute(attribute)


func has_trait(trait_id: String) -> bool:
	return creature != null and creature.has_trait(trait_id)


func has_talent(talent_id: String) -> bool:
	return talents != null and sheet.growth.has(talent_id)


## Ataques que tem agora. Os de um herói dependem das mãos e da mochila.
func get_strikes() -> Array[Strike]:
	return _strikes if pack == null else Arsenal.list_strikes(self)


func find_strike(strike_id: String) -> Strike:
	for strike in get_strikes():
		if strike.id == strike_id:
			return strike
	return null


## Ataque de perto que usa para reagir, ou `null` se não tiver nenhum.
func get_melee_strike() -> Strike:
	if pack != null:
		return Arsenal.get_ready_strike(self)
	for strike in _strikes:
		if not strike.is_ranged:
			return strike
	return null


## Ataques feitos com uma só ação.
func get_attack_count() -> int:
	if creature != null:
		return maxi(creature.multiattack.size(), 1)
	return 2 if has_talent("extra_attack") else 1


## Teste de resistência, já com as condições. Antes, veja se elas o fazem falhar sem rolar.
func create_save(attribute: String, against := "") -> D20Test:
	var test: D20Test
	if sheet != null:
		test = D20Test.for_save(sheet, attribute, against)
	else:
		test = D20Test.new(name, "Resistência de %s" % Attributes.NAMES[attribute])
		test.add_modifier(Attributes.NAMES[attribute], creature.get_save_bonus(attribute))
	conditions.affect_save(test, attribute)
	vitality.boons.affect_save(test, attribute)
	if against in vitality.wards:
		test.add_advantage("Proteção")
	if is_dodging and attribute == Attributes.DEXTERITY:
		test.add_advantage("Esquiva")
	return test


func create_check(skill: String) -> D20Test:
	var test: D20Test
	if sheet != null:
		test = D20Test.for_skill(sheet, skill)
	else:
		test = D20Test.new(name, Skills.NAMES[skill])
		test.add_modifier(Skills.NAMES[skill], creature.get_skill_bonus(skill))
	if skill == Skills.PERCEPTION and has_trait("keen_senses"):
		test.add_advantage("Sentidos aguçados")
	conditions.affect_check(test)
	vitality.boons.affect_check(test)
	return test


## Teste de atributo, sem perícia nenhuma.
func create_ability_check(attribute: String) -> D20Test:
	var test: D20Test
	if sheet != null:
		test = D20Test.for_ability(sheet, attribute)
	else:
		test = D20Test.new(name, Attributes.NAMES[attribute])
		test.add_modifier(Attributes.NAMES[attribute], creature.get_modifier(attribute))
	conditions.affect_check(test)
	vitality.boons.affect_check(test)
	return test


func create_initiative() -> D20Test:
	var test: D20Test
	if sheet != null:
		test = Initiative.create_test(sheet)
	else:
		test = D20Test.new(name, "Iniciativa")
		test.add_modifier(
			Attributes.NAMES[Attributes.DEXTERITY], creature.get_modifier(Attributes.DEXTERITY)
		)
	conditions.affect_check(test)
	vitality.boons.affect_check(test)
	return test


func get_passive_perception() -> int:
	return create_check(Skills.PERCEPTION).get_passive_score()


## Devolve tudo o que se usa em um turno.
func refresh_turn() -> void:
	has_action = true
	has_bonus_action = true
	has_reaction = true
	has_interaction = true
	has_light_attack = false
	has_cast_bonus = false
	has_cast_spell = false
	fired.clear()
	attacks_left = 0
	movement_used = 0
	dash_count = 0
	is_dodging = false
	is_disengaged = false
	readied = null
