class_name BattleZones
## Áreas de magia que continuam na arena, paradas ou em volta de quem as conjurou.
##
## Uma zona é um dicionário em `Battle.zones`:
##
## - `id`: único na luta;
## - `spell`, `name`, `slot` e `source`: a magia, o nome, o espaço gasto e quem conjurou;
## - `cells`: as casas, como chaves;
## - `zone`: o que ela faz, como no `SpellSchema`;
## - `save`, `difficulty` e `caster_level`: como resistir e a força dela;
## - `rounds`: quantos turnos de `source` ainda dura, ou 0 se durar mais que a luta;
## - `is_concentration`: acaba com a concentração;
## - `touched`: em que turno cada um já sofreu o efeito de entrar.


static func add(
	battle: Battle, caster: Combatant, spell: Spell, slot: int, cells: Dictionary[Vector2i, bool]
) -> void:
	var zone := {
		"id": battle.create_id(), "spell": spell.id, "name": spell.name, "slot": slot,
		"source": caster.id, "cells": cells,
		"zone": spell.get_effect("zone").zone, "save": spell.save,
		"difficulty": caster.magic.get_difficulty(spell), "caster_level": caster.magic.get_level(),
		"rounds": SpellLife.get_rounds(spell.duration),
		"is_concentration": spell.needs_concentration, "touched": {},
	}
	battle.zones.append(zone)
	_tell(battle, zone)
	if "appear" in zone.zone.when:
		for target in BattleArea.list_inside(battle, cells):
			_touch(battle, zone, target)


static func end(battle: Battle, zone: Dictionary) -> void:
	battle.zones.erase(zone)
	battle.tell("zone_ended", {"zone": zone.id, "spell": zone.spell, "name": zone.name})


## Casas em que andar custa o dobro para alguém.
static func list_slow_cells(battle: Battle, mover: Combatant) -> Dictionary[Vector2i, bool]:
	var slow: Dictionary[Vector2i, bool] = {}
	for zone in battle.zones:
		if zone.zone.slows and _affects(battle, zone, mover):
			slow.merge(zone.cells)
	return slow


## Verdadeiro se quem acabou de sair de `previous` entrou em uma zona que age nessa hora.
static func would_enter(battle: Battle, mover: Combatant, previous: Vector2i) -> bool:
	return not _list_entered(battle, mover, previous).is_empty()


static func enter(battle: Battle, mover: Combatant, previous: Vector2i) -> void:
	for zone in _list_entered(battle, mover, previous):
		if mover.is_present():
			_touch(battle, zone, mover)


## Leva junto as zonas que acompanham quem andou.
static func follow(battle: Battle, mover: Combatant) -> void:
	for zone in battle.zones:
		if zone.zone.follows and zone.source == mover.id:
			zone.cells = BattleArea.list_cells(
				battle, mover, SpellCatalog.find(zone.spell), mover.cell
			)
			_tell(battle, zone)


## Age em quem começa ou termina o turno em uma zona, e conta o tempo das de quem está na vez.
static func update(battle: Battle, actor: Combatant, when: String) -> void:
	for zone: Dictionary in battle.zones.duplicate():
		if when == "start" and zone.source == actor.id and zone.rounds > 0:
			zone.rounds -= 1
			if zone.rounds == 0:
				end(battle, zone)
				continue
		var acts: bool = when in zone.zone.when and _affects(battle, zone, actor)
		if acts and actor.is_present() and BattleArea.is_inside(actor, actor.cell, zone.cells):
			_touch(battle, zone, actor)


static func _list_entered(
	battle: Battle, mover: Combatant, previous: Vector2i
) -> Array[Dictionary]:
	return battle.zones.filter(func(zone: Dictionary) -> bool:
		return (
			"enter" in zone.zone.when and _affects(battle, zone, mover)
			and zone.touched.get(mover.id, "") != battle.get_turn_key()
			and BattleArea.is_inside(mover, mover.cell, zone.cells)
			and not BattleArea.is_inside(mover, previous, zone.cells)
		)
	)


static func _affects(battle: Battle, zone: Dictionary, one: Combatant) -> bool:
	return (
		zone.zone.who == SpellSchema.ANYONE or battle.find(zone.source).is_against(one)
	)


static func _touch(battle: Battle, zone: Dictionary, target: Combatant) -> void:
	# Só quem entra tem um limite por turno, mas começar o turno dentro também conta como sofrer.
	zone.touched[target.id] = battle.get_turn_key()
	var is_prone_only: bool = zone.zone.effects.all(func(effect: Dictionary) -> bool:
		return effect.get("condition", "") == Conditions.PRONE
	)
	if is_prone_only and target.conditions.has(Conditions.PRONE):
		return
	var spell := SpellCatalog.find(zone.spell)
	var source := battle.find(zone.source)
	var passed := BattleEffects.resist(
		battle, target, zone.save.attribute, zone.difficulty, zone.name
	)
	for effect: Dictionary in zone.zone.effects:
		if effect.has("damage"):
			var dice := spell.get_dice(effect.damage, effect.higher, zone.slot, zone.caster_level)
			var rolled := BattleEffects.roll_dice(battle, source, dice, "Dano: %s" % zone.name)
			if passed:
				@warning_ignore("integer_division")
				rolled = rolled / 2 if zone.save.half else 0
			if rolled > 0:
				BattleEffects.deal(battle, target, [Damage.new(rolled, effect.type)], source)
		elif not passed and target.is_standing():
			BattleEffects.add_condition(battle, target, effect.condition, source.id)


static func _tell(battle: Battle, zone: Dictionary) -> void:
	battle.tell("zone_changed", {
		"zone": zone.id, "spell": zone.spell, "source": zone.source, "name": zone.name,
		"cells": zone.cells.keys(), "follows": zone.zone.follows,
	})
