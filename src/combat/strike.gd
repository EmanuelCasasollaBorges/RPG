class_name Strike
extends RefCounted
## Um jeito de atacar que alguém tem à mão: uma arma, um arremesso ou os dentes.

const MELEE_REACH := 5

var id: String
var name: String
## Verdadeiro se o alvo fica longe, mesmo que a arma também sirva de perto.
var is_ranged := false
## Até onde alcança de perto, em pés.
var reach := MELEE_REACH
## Distância normal e distância longa, em pés.
var normal_range := 0
var long_range := 0
## O que voa até o alvo, ou vazio.
var projectile := ""
## Arma do `ItemCatalog`, ou vazio se for de uma criatura.
var weapon := ""
## Magia do `SpellCatalog`, ou vazio.
var spell := ""
## Arma ágil ou de longe, que serve para o Ataque Furtivo.
var is_precise := false
## Acerta mais fácil quem veste metal.
var favors_metal := false
## Desenho da arma na mão, ou vazio.
var art := ""
## O que o acerto provoca além do dano, como no `CreatureSchema`, ou vazio.
var on_hit: Dictionary = {}
## Munição que cada ataque gasta, ou vazio.
var ammunition := ""
## A própria arma vai embora com o ataque.
var is_thrown := false
## Feito com a arma da outra mão, com a ação bônus.
var is_off_hand := false
## Arma leve de perto: permite o ataque com a da outra mão.
var is_light := false
## Só dispara uma vez por ação.
var is_slow := false
## Ainda está na mochila.
var needs_draw := false
## Só fere criaturas destes tipos de `CreatureSchema`. Vazio, se ferir qualquer uma.
var only: Array = []
## Dano no começo de cada turno do alvo: `damage`, `type` e `difficulty`. Vazio, se não houver.
var burn: Dictionary = {}

var _create: Callable


## Ataque com uma arma do catálogo, ou sem nenhuma. `throws` arremessa o que também serviria de
## perto, e `uses_off_hand` é o golpe da outra mão.
static func from_weapon(
	sheet: CharacterSheet, weapon_id: String, uses_two_hands := false, throws := false,
	uses_off_hand := false
) -> Strike:
	var data := Weapons.find(weapon_id)
	var strike := Strike.new()
	strike.id = weapon_id + ("_thrown" if throws else "") + ("_off" if uses_off_hand else "")
	strike.name = Weapons.get_title(weapon_id) + (" (arremesso)" if throws else "")
	strike.weapon = weapon_id
	strike.art = data.get("art", "")
	strike.reach = data.get("reach", MELEE_REACH)
	var distances: Array = data.get("thrown" if throws else "range", [])
	strike.is_ranged = not distances.is_empty()
	if strike.is_ranged:
		strike.normal_range = distances[0]
		strike.long_range = distances[1]
		strike.projectile = data.projectile
		strike.ammunition = "" if throws else data.ammunition
		strike.is_thrown = strike.ammunition.is_empty()
	strike.is_off_hand = uses_off_hand
	strike.is_light = data.get("light", false) and data.range.is_empty()
	strike.is_slow = data.get("loading", false)
	strike.is_precise = data.get("finesse", false) or not data.get("range", []).is_empty()
	strike._create = Attack.with_weapon.bind(sheet, weapon_id, uses_two_hands, uses_off_hand)
	return strike


## Frasco que se joga em alguém. É uma arma improvisada: usa a Destreza, sem proficiência, e não
## soma nada ao dano (SRD, p. 66).
static func from_splash(sheet: CharacterSheet, item: Item) -> Strike:
	var data := item.splash
	var strike := Strike.new()
	strike.id = item.id
	strike.name = item.name
	strike.is_ranged = true
	strike.normal_range = data.range
	strike.long_range = data.range
	strike.projectile = "flask"
	strike.only = data.only
	if not data.burn.is_empty():
		strike.burn = {"damage": data.burn, "type": data.type, "difficulty": data.difficulty}
	strike._create = func() -> Attack:
		var attack := Attack.new(
			sheet.character_name, item.name, "0" if data.damage.is_empty() else data.damage, data.type
		)
		attack.test.rerolls_one = sheet.race.is_lucky
		attack.test.add_modifier(
			Attributes.NAMES[Attributes.DEXTERITY], sheet.get_modifier(Attributes.DEXTERITY)
		)
		attack.test.add_armor_penalty(sheet, Attributes.DEXTERITY)
		return attack
	return strike


## Ataque de uma magia, já conjurada. O de uma arma mágica é de perto e parte dela.
static func from_spell(caster: Combatant, cast_spell: Spell, slot: int) -> Strike:
	var magic := caster.magic
	var strike := Strike.new()
	strike.id = cast_spell.id
	strike.name = cast_spell.name
	strike.spell = cast_spell.id
	strike.favors_metal = cast_spell.favors_metal
	strike.is_ranged = cast_spell.attack == "ranged"
	strike.normal_range = cast_spell.distance
	strike.long_range = cast_spell.distance
	strike.projectile = cast_spell.look.projectile
	var effect := cast_spell.get_effect("damage")
	var dice: String
	if effect.is_empty():
		effect = cast_spell.get_effect("weapon")
		dice = Spellcasting.add_modifier(
			cast_spell.get_dice(
				effect.weapon, effect.higher, slot, magic.get_level(), effect.step
			),
			magic.get_modifier(cast_spell)
		)
	else:
		dice = cast_spell.get_dice(effect.damage, effect.higher, slot, magic.get_level())
	strike._create = func() -> Attack:
		var attack := Attack.new(caster.name, cast_spell.name, dice, effect.type)
		attack.test.rerolls_one = caster.sheet != null and caster.sheet.race.is_lucky
		attack.test.add_modifier(
			Attributes.NAMES[magic.get_attribute(cast_spell)], magic.get_modifier(cast_spell)
		)
		attack.test.add_modifier(
			D20Test.PROFICIENCY,
			magic.get_attack_bonus(cast_spell) - magic.get_modifier(cast_spell)
		)
		return attack
	return strike


## Ataque do catálogo de criaturas. `attacker_name` distingue uma da outra.
static func from_creature(attacker_name: String, data: Dictionary) -> Strike:
	var strike := Strike.new()
	strike.id = data.id
	strike.name = data.name
	strike.reach = data.reach
	strike.is_ranged = not data.range.is_empty()
	if strike.is_ranged:
		strike.normal_range = data.range[0]
		strike.long_range = data.range[1]
	strike.projectile = data.projectile
	strike.art = data.art
	strike.on_hit = {} if data.on_hit == null else data.on_hit
	strike._create = func() -> Attack:
		var attack := Attack.new(attacker_name, data.name, data.damage, data.type)
		attack.test.add_modifier("Ataque", data.bonus)
		return attack
	return strike


## Distância máxima, em pés.
func get_limit() -> int:
	return long_range if is_ranged else reach


## Ataque novo, sem nada do que depende do lugar e do alvo.
func create_attack() -> Attack:
	return _create.call()


func can_hurt(target: Combatant) -> bool:
	return only.is_empty() or (target.creature != null and target.creature.kind in only)


## Dano em texto, como "1d8+3 cortante" ou "1d4 de fogo por turno".
func get_damage_text() -> String:
	if not burn.is_empty():
		return "%s %s por turno" % [burn.damage, Damage.NAMES[burn.type]]
	return create_attack().get_damage_text()


## Alcance em texto, como "24/96 m" ou "1,5 m".
func get_range_text() -> String:
	if is_ranged and normal_range == long_range:
		return "%s m" % to_meters(normal_range)
	if is_ranged:
		return "%s/%s m" % [to_meters(normal_range), to_meters(long_range)]
	return "%s m" % to_meters(reach)


## Pés em metros, com 5 pés iguais a 1,5 m.
static func to_meters(feet: int) -> String:
	var meters := feet * 0.3
	return ("%.1f" % meters).trim_suffix(".0").replace(".", ",")
