class_name BattleWeapons
## Armas mágicas que lutam sozinhas, com a ação bônus de quem as chamou.
##
## Cada uma é um dicionário em `Battle.weapons`: `id`, `spell`, `name`, `slot`, `source`, `cell` e
## `rounds`. Ela voa: nada no chão a atrapalha, e ninguém a ataca.


## Chama a arma ao lado do alvo e já ataca. A mesma magia de novo substitui a anterior.
static func summon(
	battle: Battle, caster: Combatant, spell: Spell, slot: int, target: Combatant
) -> void:
	var old := find_for(battle, caster)
	if not old.is_empty():
		end(battle, old)
	var weapon := {
		"id": battle.create_id(), "spell": spell.id, "name": spell.name, "slot": slot,
		"source": caster.id, "cell": _choose_cell(battle, caster.cell, target),
		"rounds": SpellLife.get_rounds(spell.duration),
	}
	battle.weapons.append(weapon)
	_tell(battle, weapon)
	await _attack(battle, caster, weapon, target)


static func end(battle: Battle, weapon: Dictionary) -> void:
	battle.weapons.erase(weapon)
	battle.tell("weapon_ended", {"weapon": weapon.id, "name": weapon.name})


## Arma de alguém, ou vazio.
static func find_for(battle: Battle, caster: Combatant) -> Dictionary:
	for weapon in battle.weapons:
		if weapon.source == caster.id:
			return weapon
	return {}


## Inimigos que a arma alcança neste turno.
static func list_targets(battle: Battle, caster: Combatant) -> Array[Combatant]:
	var weapon := find_for(battle, caster)
	if weapon.is_empty():
		return []
	var speed: int = SpellCatalog.find(weapon.spell).get_effect("weapon").speed
	return battle.get_opponents(caster).filter(func(target: Combatant) -> bool:
		var distance := BattleGrid.get_distance(weapon.cell, target.cell, 1, target.size)
		return not target.is_hidden and distance <= speed + Strike.MELEE_REACH
	)


static func find_problem(battle: Battle, caster: Combatant, target: Combatant) -> String:
	if find_for(battle, caster).is_empty():
		return "Não há arma mágica."
	if not caster.has_bonus_action:
		return "Já usou a ação bônus deste turno."
	return "" if target in list_targets(battle, caster) else "A arma não alcança esse alvo."


static func run(battle: Battle, caster: Combatant, target: Combatant) -> void:
	caster.has_bonus_action = false
	var weapon := find_for(battle, caster)
	if BattleGrid.get_distance(weapon.cell, target.cell, 1, target.size) > Strike.MELEE_REACH:
		weapon.cell = _choose_cell(battle, weapon.cell, target)
		_tell(battle, weapon)
	await _attack(battle, caster, weapon, target)


## Conta o tempo no começo do turno de quem a chamou.
static func update(battle: Battle, actor: Combatant) -> void:
	var weapon := find_for(battle, actor)
	if not weapon.is_empty():
		weapon.rounds -= 1
		if weapon.rounds <= 0:
			end(battle, weapon)


static func _attack(
	battle: Battle, caster: Combatant, weapon: Dictionary, target: Combatant
) -> void:
	var strike := Strike.from_spell(caster, SpellCatalog.find(weapon.spell), weapon.slot)
	await BattleAttacks.resolve_from(battle, caster, weapon.cell, strike, target)


## Casa ao lado do alvo mais perto de onde a arma está, de preferência livre.
static func _choose_cell(battle: Battle, from: Vector2i, target: Combatant) -> Vector2i:
	var best := target.cell
	var lowest := INF
	var bodies := battle.list_occupied(target)
	for y in range(-1, target.size + 1):
		for x in range(-1, target.size + 1):
			var cell := target.cell + Vector2i(x, y)
			if BattleGrid.get_distance(cell, target.cell, 1, target.size) != 5:
				continue
			if cell in BattleGrid.list_cells(target.cell, target.size):
				continue
			var cost := Vector2(cell - from).length() + (100.0 if bodies.has(cell) else 0.0)
			if battle.grid.is_blocked(cell):
				cost += 1000.0
			if cost < lowest:
				lowest = cost
				best = cell
	return best


static func _tell(battle: Battle, weapon: Dictionary) -> void:
	battle.tell("weapon_moved", {
		"weapon": weapon.id, "spell": weapon.spell, "name": weapon.name, "cell": weapon.cell,
		"source": weapon.source,
	})
