class_name BattleMoves
## Movimento em uma luta: até onde dá para ir, por onde e o que isso provoca.


## Casas que o combatente alcança com o movimento que resta, como em `BattleGrid.find_reach`.
static func find_reach(
	battle: Battle, mover: Combatant, budget := -1
) -> Dictionary[Vector2i, Dictionary]:
	return battle.grid.find_reach(
		mover.cell, mover.get_movement_left() if budget < 0 else budget,
		battle.list_occupied(mover), mover.size, mover.conditions.has(Conditions.PRONE),
		BattleZones.list_slow_cells(battle, mover)
	)


static func find_problem(battle: Battle, mover: Combatant, to: Vector2i) -> String:
	if to == mover.cell:
		return "Já está nessa casa."
	if mover.get_speed() == 0:
		return "Não consegue sair do lugar."
	var reach := find_reach(battle, mover)
	if not reach.has(to):
		return "Longe demais para o movimento que resta."
	if not reach[to].can_stop:
		return "Já há alguém nessa casa."
	if _approaches_fear(battle, mover, to):
		return "Tem medo demais para se aproximar."
	if BattleTalents.is_repelled(battle, mover, to):
		return "Não consegue chegar perto de quem o expulsou."
	return ""


## Anda pelo caminho mais barato. Uma reação pode interromper o caminho no meio.
static func walk(battle: Battle, mover: Combatant, to: Vector2i) -> void:
	var reach := find_reach(battle, mover)
	var was_prone := mover.conditions.has(Conditions.PRONE)
	var walked: Array[Vector2i] = []
	var from := mover.cell
	for next in BattleGrid.trace_path(reach, to):
		var enemies := _list_provoked(battle, mover, next)
		if not enemies.is_empty():
			# Quem reage ataca antes de o alvo sair do alcance.
			_tell_steps(battle, mover, from, walked)
			from = mover.cell
			walked = []
			for enemy in enemies:
				await _react(battle, enemy, "opportunity", enemy.get_melee_strike(), mover)
			# Quem cai no meio do caminho também para: o custo do resto mudou.
			if not _can_go_on(battle, mover) or mover.conditions.has(Conditions.PRONE) != was_prone:
				_step_back(battle, mover, reach)
				return
		var ready_ones := _list_waiting(battle, mover)
		var previous := mover.cell
		mover.movement_used += reach[next].cost - reach[mover.cell].cost
		mover.cell = next
		walked.append(next)
		update_sight(battle)
		BattleZones.follow(battle, mover)
		if BattleZones.would_enter(battle, mover, previous):
			_tell_steps(battle, mover, from, walked)
			from = mover.cell
			walked = []
			BattleZones.enter(battle, mover, previous)
			if not _can_go_on(battle, mover) or mover.conditions.has(Conditions.PRONE) != was_prone:
				_step_back(battle, mover, reach)
				return
		for enemy: Combatant in ready_ones:
			if not BattleAttacks.find_problem(battle, enemy, enemy.readied, mover).is_empty():
				continue
			_tell_steps(battle, mover, from, walked)
			from = mover.cell
			walked = []
			await _react(battle, enemy, "ready", enemy.readied, mover)
			if not _can_go_on(battle, mover):
				_step_back(battle, mover, reach)
				return
	_tell_steps(battle, mover, from, walked)


## Inimigos que atacariam quem fizesse esse caminho.
static func list_threats(
	battle: Battle, mover: Combatant, path: Array[Vector2i]
) -> Array[Combatant]:
	var threats: Array[Combatant] = []
	var start := mover.cell
	for next in path:
		for enemy in _list_provoked(battle, mover, next):
			if enemy not in threats:
				threats.append(enemy)
		mover.cell = next
	mover.cell = start
	return threats


## Quem se escondeu aparece se alguém passa a vê-lo direito, ou se ele sai para o aberto.
static func update_sight(battle: Battle) -> void:
	for combatant in battle.get_present():
		if combatant.is_hidden:
			if not can_stay_hidden(battle, combatant):
				BattleActions.reveal(battle, combatant)
		else:
			combatant.last_seen = combatant.cell


## Só se esconde quem está bem coberto de todos os inimigos que enxergam.
static func can_stay_hidden(battle: Battle, combatant: Combatant) -> bool:
	if combatant.conditions.has(Conditions.INVISIBLE):
		return true
	return battle.get_opponents(combatant).all(func(enemy: Combatant) -> bool:
		return not enemy.conditions.can_see() or battle.grid.get_cover(
			enemy.cell, combatant.cell, enemy.size, combatant.size
		) >= BattleGrid.Cover.THREE_QUARTERS
	)


## Inimigos que podem atacar quem sai do alcance deles ao pisar em `next`.
static func _list_provoked(
	battle: Battle, mover: Combatant, next: Vector2i
) -> Array[Combatant]:
	if mover.is_disengaged or mover.is_hidden:
		return []
	return battle.get_opponents(mover).filter(func(enemy: Combatant) -> bool:
		var strike := enemy.get_melee_strike()
		if strike == null or not enemy.can_react() or not battle.can_see(enemy, mover):
			return false
		var after := BattleGrid.get_distance(enemy.cell, next, enemy.size, mover.size)
		return battle.get_distance(enemy, mover) <= strike.reach and after > strike.reach
	)


## Inimigos com um ataque preparado que ainda não alcança quem anda.
static func _list_waiting(battle: Battle, mover: Combatant) -> Array[Combatant]:
	return battle.get_opponents(mover).filter(func(enemy: Combatant) -> bool:
		return (
			enemy.readied != null and enemy.can_react()
			and not BattleAttacks.find_problem(battle, enemy, enemy.readied, mover).is_empty()
		)
	)


static func _react(
	battle: Battle, enemy: Combatant, kind: String, strike: Strike, mover: Combatant
) -> void:
	if not enemy.can_react() or battle.is_interrupted(mover):
		return
	if not BattleAttacks.find_problem(battle, enemy, strike, mover).is_empty():
		return
	if not await battle.ask_reaction(enemy, kind, mover, strike):
		return
	enemy.has_reaction = false
	if kind == "ready":
		enemy.readied = null
	await BattleAttacks.resolve(battle, enemy, strike, mover, true)


static func _can_go_on(battle: Battle, mover: Combatant) -> bool:
	return not battle.is_interrupted(mover) and mover.get_speed() > 0


## Ninguém para na casa de outro: quem é interrompido ali volta à última casa livre.
static func _step_back(
	battle: Battle, mover: Combatant, reach: Dictionary[Vector2i, Dictionary]
) -> void:
	var from := mover.cell
	while not reach[mover.cell].can_stop:
		mover.cell = reach[mover.cell].from
	if mover.cell != from:
		_tell_steps(battle, mover, from, [mover.cell])


static func _approaches_fear(battle: Battle, mover: Combatant, to: Vector2i) -> bool:
	return mover.conditions.get_sources(Conditions.FRIGHTENED).any(
		func(source: String) -> bool:
			var cause := battle.find(source)
			return cause != null and cause.is_present() and (
				BattleGrid.get_distance(to, cause.cell, mover.size, cause.size)
				< battle.get_distance(mover, cause)
			)
	)


static func _tell_steps(
	battle: Battle, mover: Combatant, from: Vector2i, path: Array[Vector2i]
) -> void:
	if not path.is_empty():
		battle.tell("moved", {"combatant": mover.id, "from": from, "path": path.duplicate()})
