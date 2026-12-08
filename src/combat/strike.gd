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
## Desenho da arma na mão, ou vazio.
var art := ""
## O que o acerto provoca além do dano, como no `CreatureSchema`, ou vazio.
var on_hit: Dictionary = {}

var _create: Callable


## Ataque com uma arma. `is_thrown` arremessa o que também serviria de perto.
static func from_weapon(
	sheet: CharacterSheet, weapon_id: String, uses_two_hands := false, is_thrown := false
) -> Strike:
	var data := Weapons.find(weapon_id)
	var strike := Strike.new()
	strike.id = weapon_id + ("_thrown" if is_thrown else "")
	strike.name = Weapons.get_title(weapon_id) + (" (arremesso)" if is_thrown else "")
	strike.weapon = weapon_id
	strike.art = data.get("art", "")
	strike.reach = data.get("reach", MELEE_REACH)
	var distances: Array = data.get("thrown" if is_thrown else "range", [])
	strike.is_ranged = not distances.is_empty()
	if strike.is_ranged:
		strike.normal_range = distances[0]
		strike.long_range = distances[1]
		strike.projectile = data.projectile
	strike._create = Attack.with_weapon.bind(sheet, weapon_id, uses_two_hands)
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


## Alcance em texto, como "24/96 m" ou "1,5 m".
func get_range_text() -> String:
	if is_ranged:
		return "%s/%s m" % [to_meters(normal_range), to_meters(long_range)]
	return "%s m" % to_meters(reach)


## Pés em metros, com 5 pés iguais a 1,5 m.
static func to_meters(feet: int) -> String:
	var meters := feet * 0.3
	return ("%.1f" % meters).trim_suffix(".0").replace(".", ",")
