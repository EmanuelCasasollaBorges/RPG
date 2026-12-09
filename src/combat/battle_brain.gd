class_name BattleBrain
extends RefCounted
## Escolhe o próximo comando de quem não tem jogador.
##
## Só conhece o que qualquer um vê na arena, não rola dados e age pelos mesmos comandos dos
## jogadores. Há um limite de comandos por turno, então nenhum turno dura para sempre.

const MAX_COMMANDS := 14

const _END := {"do": "end_turn"}
## Até onde procura um caminho quando ninguém está ao alcance, em pés.
const _FAR := 600
## Casas de tiro comparadas a fundo, depois de uma primeira escolha.
const _MAX_FIRING_CELLS := 14
## Quem guarda um lugar só sai dele por alguém a esta distância, em pés, ou depois de algumas
## rodadas.
const _GUARD_DISTANCE := 40
const _GUARD_ROUNDS := 3
## Distância, em pés, que um atirador gosta de manter.
const _COMFORT := 25
## Bebe uma poção com a vida em um terço ou menos.
const _DIRE := 3
## Vida que o fogo pode tirar em dois turnos.
const _DEADLY_FIRE := 8

## Uma das dificuldades de `Difficulty`.
var difficulty := Difficulty.ADVENTURE

var _battle: Battle
var _actor: Combatant
var _turn := ""
var _command_count := 0
var _has_attacked := false
var _magic := MagicBrain.new()


## Próximo comando de quem está na vez. Se a luta o recusar, o certo é encerrar o turno.
func choose(battle: Battle) -> Dictionary:
	_battle = battle
	_actor = battle.get_current()
	var turn := "%s/%s/%d" % [battle.id, _actor.id, battle.round_number]
	if turn != _turn:
		_turn = turn
		_command_count = 0
		_has_attacked = false
	_command_count += 1
	if _command_count > MAX_COMMANDS:
		return _END
	if _actor.vitality.is_dying:
		return {"do": "death_save"}
	var command := _decide()
	_has_attacked = _has_attacked or command.do in ["attack", "cast"]
	return command


func _decide() -> Dictionary:
	if _actor.conditions.has(Conditions.PRONE) and _can({"do": "stand_up"}):
		return {"do": "stand_up"}
	if _actor.vitality.boons.is_any("turned"):
		return _flee_from_turner()
	if not _actor.is_hero() and _battle.is_routed():
		return _run_away()
	var off_hand := _find_off_hand_attack()
	if not off_hand.is_empty():
		return off_hand
	if _actor.has_bonus_action:
		var quick := _magic.find_best(_battle, true)
		if not quick.is_empty():
			return quick.command
	if _actor.has_action or _actor.attacks_left > 0:
		var plan := _find_best_plan()
		var spell := _magic.find_best(_battle, false) if _actor.has_action else {}
		if not spell.is_empty() and spell.score > plan.get("score", 0.0):
			return spell.command
		var care := _find_care()
		if not care.is_empty():
			return care
		if plan.is_empty():
			return {"do": "extinguish"} if _can({"do": "extinguish"}) else _approach()
		if plan.cell != _actor.cell:
			return {"do": "move", "to": plan.cell}
		return {"do": "attack", "strike": plan.strike.id, "target": plan.target.id}
	if _has_attacked:
		var surge := {"do": "talent", "talent": BattleTalents.ACTION_SURGE}
		if _can(surge) and not _list_targets().is_empty():
			return surge
		return _withdraw()
	return _approach()


## Jeito de lutar. Quem vive de magia se mantém longe, como um arqueiro.
func _get_behavior() -> String:
	var is_frail := _actor.magic != null and _actor.magic.has_book()
	return "ranged" if is_frail else _actor.behavior


## O mais longe possível de quem o expulsou. Se essa pessoa já caiu ou saiu, só se protege.
func _flee_from_turner() -> Dictionary:
	var turners := BattleTalents.list_turners(_battle, _actor)
	if turners.is_empty():
		return {"do": "dodge"} if _actor.has_action else _END
	var turner := turners[0]
	var reach := BattleMoves.find_reach(_battle, _actor)
	var best := _actor.cell
	var farthest := _battle.get_distance(_actor, turner)
	for cell in reach:
		var distance := BattleGrid.get_distance(cell, turner.cell, _actor.size, turner.size)
		if reach[cell].can_stop and distance > farthest:
			farthest = distance
			best = cell
	if best != _actor.cell and _can({"do": "move", "to": best}):
		return {"do": "move", "to": best}
	if not _actor.has_action:
		return _END
	return {"do": "dash"} if _actor.dash_count == 0 and _actor.get_speed() > 0 else {"do": "dodge"}


## O que vem antes de atacar: socorrer quem está morrendo ao lado, beber uma poção no aperto e
## apagar o fogo que está para matar.
func _find_care() -> Dictionary:
	if not _actor.has_action:
		return {}
	var fallen := BattleActions.list_fallen(_battle, _actor)
	var patient := _actor if fallen.is_empty() else fallen[0]
	var vitality := patient.vitality
	if patient != _actor or vitality.hit_points * _DIRE <= vitality.max_hit_points:
		for item in BattleItems.list_usable(_actor):
			var command := {"do": "use_item", "item": item.id, "target": patient.id}
			if item.category == ItemSchema.POTION and _can(command):
				return command
	if patient != _actor:
		return {"do": "stabilize", "target": patient.id}
	var sleepers := BattleActions.list_sleepers(_battle, _actor)
	if not sleepers.is_empty() and difficulty != Difficulty.STORY:
		return {"do": "wake", "target": sleepers[0].id}
	var is_dire := vitality.hit_points <= _DEADLY_FIRE
	return {"do": "extinguish"} if is_dire and _can({"do": "extinguish"}) else {}


## O golpe da outra mão em quem já está ao alcance.
func _find_off_hand_attack() -> Dictionary:
	if not _actor.has_light_attack or not _actor.has_bonus_action:
		return {}
	for strike in _actor.get_strikes():
		for target in _list_targets():
			var command := {"do": "attack", "strike": strike.id, "target": target.id}
			if strike.is_off_hand and not strike.is_thrown and _can(command):
				return command
	return {}


## Ataques que ainda cabem neste turno.
func _list_strikes() -> Array[Strike]:
	return _actor.get_strikes().filter(func(strike: Strike) -> bool:
		return (
			not strike.is_off_hand and Arsenal.find_problem(_actor, strike).is_empty()
			and Arsenal.find_turn_problem(_actor, strike).is_empty()
		)
	)


func _can(command: Dictionary) -> bool:
	return _battle.find_problem(command).is_empty()


## Adversários que ele pode atacar: os de pé e à vista. No Desafio, também os caídos, se não houver
## outro.
func _list_targets() -> Array[Combatant]:
	var seen := _battle.get_opponents(_actor).filter(
		func(enemy: Combatant) -> bool: return not enemy.is_hidden
	)
	var standing := seen.filter(
		func(enemy: Combatant) -> bool: return enemy.is_standing()
	)
	return seen if standing.is_empty() and difficulty == Difficulty.CHALLENGE else standing


## Melhor par de casa e ataque deste turno, ou vazio se não alcançar ninguém.
func _find_best_plan() -> Dictionary:
	var reach := BattleMoves.find_reach(_battle, _actor)
	var strikes := _list_strikes()
	var best := {}
	for target in _list_targets():
		if _is_guarding(target):
			continue
		for strike in strikes:
			for cell in _list_cells_for(reach, strike, target):
				var score := _rate(cell, reach[cell].cost, strike, target)
				if best.is_empty() or score > best.score:
					best = {"cell": cell, "strike": strike, "target": target, "score": score}
	return best


## Quem guarda um lugar não corre atrás de quem está longe.
func _is_guarding(target: Combatant) -> bool:
	return (
		_actor.behavior == "defensive" and _battle.round_number < _GUARD_ROUNDS
		and _battle.get_distance(_actor, target) > _GUARD_DISTANCE
		and _actor.get_strikes().all(func(strike: Strike) -> bool: return not strike.is_ranged)
	)


func _list_cells_for(
	reach: Dictionary[Vector2i, Dictionary], strike: Strike, target: Combatant
) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for cell in reach:
		if not reach[cell].can_stop:
			continue
		var distance := BattleGrid.get_distance(cell, target.cell, _actor.size, target.size)
		if distance <= strike.get_limit():
			cells.append(cell)
	if strike.is_ranged and cells.size() > _MAX_FIRING_CELLS:
		var comfort: Dictionary[Vector2i, float] = {}
		for cell in cells:
			comfort[cell] = _rate_comfort(cell) - reach[cell].cost * 0.02
		cells.sort_custom(
			func(a: Vector2i, b: Vector2i) -> bool: return comfort[a] > comfort[b]
		)
		cells = cells.slice(0, _MAX_FIRING_CELLS) + ([_actor.cell] as Array[Vector2i])
	return cells.filter(func(cell: Vector2i) -> bool:
		return BattleAttacks.find_problem_at(_battle, _actor, cell, strike, target).is_empty()
	)


## Nota de um ataque: o dano esperado, ajustado pelo jeito de lutar.
func _rate(cell: Vector2i, cost: int, strike: Strike, target: Combatant) -> float:
	var attack := BattleAttacks.prepare(_battle, _actor, cell, strike, target)
	var chance := attack.test.get_chance(
		BattleAttacks.get_armor_class(_battle, _actor, cell, target)
	)
	var average := attack.get_average_damage() + _get_sneak_average(strike, target, attack)
	var score := chance * average
	if average >= target.vitality.hit_points:
		score += chance * 2.0
	if difficulty == Difficulty.STORY:
		# O mais próximo, sem estratégia.
		score -= _battle.get_distance(_actor, target) * 0.5
	elif difficulty == Difficulty.CHALLENGE:
		var lost := 1.0 - float(target.vitality.hit_points) / target.vitality.max_hit_points
		score += lost * 2.0 + _count_allies_near(target)
	if cell != _actor.cell:
		score -= 0.2 + cost * 0.01
		if _get_behavior() != "aggressive":
			score -= _count_escaped(cell) * 2.0
	match _get_behavior():
		"aggressive":
			score += 0.0 if strike.is_ranged else 2.0
		"defensive":
			score += 0.0 if strike.is_ranged else 1.0
		"stealthy":
			score += _rate_comfort(cell) * 0.5
			score += 1.5 if _count_allies_near(target, true) == 0 else 0.0
		"ranged":
			score += _rate_comfort(cell)
	return score


func _get_sneak_average(strike: Strike, target: Combatant, attack: Attack) -> float:
	var dice := BattleTalents.get_sneak_dice(
		_battle, _actor, strike, target, attack.test.get_stance()
	)
	return 0.0 if dice.is_empty() else DiceExpression.parse(dice).count * 3.5


## Quanto uma casa agrada a quem não quer luta de perto.
func _rate_comfort(cell: Vector2i) -> float:
	var comfort := 0.0
	for enemy in _battle.get_opponents(_actor):
		if not enemy.is_standing():
			continue
		var distance := BattleGrid.get_distance(cell, enemy.cell, _actor.size, enemy.size)
		comfort += minf(distance, _COMFORT) * 0.06
		if distance <= BattleAttacks.NEAR:
			comfort -= 2.0
		comfort += _battle.grid.get_cover(enemy.cell, cell, enemy.size, _actor.size) * 0.5
	return comfort


## Companheiros ao lado do alvo. Com `of_target`, os dele.
func _count_allies_near(target: Combatant, of_target := false) -> int:
	var count := 0
	for other in _battle.get_present():
		if other in [_actor, target] or not other.is_standing():
			continue
		if other.is_against(_actor) == of_target and _battle.get_distance(other, target) <= 5:
			count += 1
	return count


## Adversários que ganhariam um ataque de oportunidade se ele fosse até a casa.
func _count_escaped(cell: Vector2i) -> int:
	if _actor.is_disengaged:
		return 0
	var count := 0
	for enemy in _battle.get_opponents(_actor):
		var strike := enemy.get_melee_strike()
		if strike == null or not enemy.can_react():
			continue
		var after := BattleGrid.get_distance(cell, enemy.cell, _actor.size, enemy.size)
		if _battle.get_distance(_actor, enemy) <= strike.reach and after > strike.reach:
			count += 1
	return count


## Ninguém ao alcance: chega mais perto, ou espera com cuidado.
func _approach() -> Dictionary:
	var goal := _find_approach()
	if goal.is_empty():
		return _wait()
	if _is_guarding(goal.target):
		return _wait()
	if _actor.has_bonus_action and _can({"do": "dash", "bonus": true}):
		return {"do": "dash", "bonus": true}
	if goal.cell != _actor.cell:
		return {"do": "move", "to": goal.cell}
	var is_eager := _actor.behavior in ["aggressive", "stealthy"]
	if _actor.has_action and is_eager and _actor.get_speed() > 0 and goal.is_far:
		return {"do": "dash"}
	return _wait()


## Casa deste turno mais perto de alcançar alguém: `cell`, `target` e se ainda falta andar, em
## `is_far`.
func _find_approach() -> Dictionary:
	var far := BattleMoves.find_reach(_battle, _actor, _FAR)
	var best := {}
	for target in _battle.get_opponents(_actor):
		if target.vitality.hit_points == 0 and target not in _list_targets():
			continue
		for cell in far:
			if not far[cell].can_stop:
				continue
			var gap := BattleGrid.get_distance(cell, target.last_seen, _actor.size, target.size)
			var score: int = far[cell].cost + maxi(gap - 5, 0) * 10
			if best.is_empty() or score < best.score:
				best = {"to": cell, "target": target, "score": score}
	if best.is_empty():
		return {}
	var left := _actor.get_movement_left()
	var cell := _actor.cell
	for step in BattleGrid.trace_path(far, best.to):
		if far[step].cost <= left and far[step].can_stop and _can({"do": "move", "to": step}):
			cell = step
	return {"cell": cell, "target": best.target, "is_far": best.to != cell}


func _wait() -> Dictionary:
	if _actor.has_action:
		if _can({"do": "search"}):
			return {"do": "search"}
		if not _battle.get_opponents(_actor).is_empty():
			return {"do": "dodge"}
	return _END


## Depois de atacar: some, se afasta ou fica onde está.
func _withdraw() -> Dictionary:
	match _get_behavior():
		"stealthy":
			return _vanish()
		"ranged":
			return _keep_away()
	return _END


func _vanish() -> Dictionary:
	if not _actor.has_bonus_action or _actor.is_hidden:
		return _END
	if _can({"do": "hide", "bonus": true}):
		return {"do": "hide", "bonus": true}
	var reach := BattleMoves.find_reach(_battle, _actor)
	var best := _actor.cell
	var lowest := INF
	for cell in reach:
		if not reach[cell].can_stop or _count_escaped(cell) > 0 or not _is_sheltered(cell):
			continue
		if reach[cell].cost < lowest:
			lowest = reach[cell].cost
			best = cell
	if best != _actor.cell:
		return {"do": "move", "to": best}
	if not _actor.is_disengaged and _is_cornered() and _can({"do": "disengage", "bonus": true}):
		return {"do": "disengage", "bonus": true}
	return _END


func _keep_away() -> Dictionary:
	var reach := BattleMoves.find_reach(_battle, _actor)
	var best := _actor.cell
	var highest := _rate_comfort(_actor.cell) + 0.5
	for cell in reach:
		if reach[cell].can_stop and _count_escaped(cell) == 0:
			var comfort: float = _rate_comfort(cell) - reach[cell].cost * 0.02
			if comfort > highest:
				highest = comfort
				best = cell
	return _END if best == _actor.cell else {"do": "move", "to": best}


## Verdadeiro se nenhum adversário o veria bem ali.
func _is_sheltered(cell: Vector2i) -> bool:
	return _battle.get_opponents(_actor).all(func(enemy: Combatant) -> bool:
		return not enemy.conditions.can_see() or _battle.grid.get_cover(
			enemy.cell, cell, enemy.size, _actor.size
		) >= BattleGrid.Cover.THREE_QUARTERS
	)


func _has_way_out() -> bool:
	var far := BattleMoves.find_reach(_battle, _actor, _FAR)
	return far.keys().any(func(cell: Vector2i) -> bool:
		return far[cell].can_stop and _battle.grid.is_edge(cell, _actor.size)
	)


func _is_cornered() -> bool:
	return _battle.get_opponents(_actor).any(func(enemy: Combatant) -> bool:
		return enemy.is_able() and _battle.get_distance(_actor, enemy) <= 5
	)


## Foge pela borda. Quem está encurralado, ou não tem por onde sair, larga as armas se souber.
func _run_away() -> Dictionary:
	if _can({"do": "flee"}):
		return {"do": "flee"}
	if _can({"do": "surrender"}) and (_is_cornered() or not _has_way_out()):
		return {"do": "surrender"}
	if not _actor.is_disengaged and _is_cornered() and _can({"do": "disengage", "bonus": true}):
		return {"do": "disengage", "bonus": true}
	var far := BattleMoves.find_reach(_battle, _actor, _FAR)
	var exit := _actor.cell
	var lowest := INF
	for cell in far:
		if far[cell].can_stop and _battle.grid.is_edge(cell, _actor.size):
			if far[cell].cost < lowest:
				lowest = far[cell].cost
				exit = cell
	var left := _actor.get_movement_left()
	var next := _actor.cell
	for step in BattleGrid.trace_path(far, exit):
		if far[step].cost <= left and far[step].can_stop:
			next = step
	if next != _actor.cell and _can({"do": "move", "to": next}):
		return {"do": "move", "to": next}
	if _actor.has_action and lowest < INF and _actor.get_speed() > 0:
		return {"do": "dash"}
	return _END
