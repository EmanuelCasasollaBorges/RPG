class_name Battle
extends RefCounted
## Uma luta: quem participa, de quem é a vez e como termina.
##
## Máquina de estados sem tela. Todos agem por `execute`, que confere o comando, resolve-o inteiro e
## conta cada fato em `happened`. Se alguém puder reagir no meio de um comando, a luta para até
## `answer_reaction`.

## Algo que acabou de acontecer, em um dicionário com `what` e os dados do fato.
signal happened(fact: Dictionary)
signal _reaction_answered(accepts: bool)

enum Phase { PREPARING, TURN, REACTION, ENDED }

const VICTORY := "victory"
const DEFEAT := "defeat"
const RETREAT := "retreat"

## Turnos que ninguém pode jogar, em sequência, antes de desistir. Uma luta normal nunca chega
## perto.
const _MAX_SKIPPED_TURNS := 2000

## Identifica a luta nos pedidos de dados. Uma nova tentativa do mesmo encontro precisa de outro.
var id: String
var grid: BattleGrid
var roller: DiceRoller
var phase := Phase.PREPARING
## `VICTORY`, `DEFEAT`, `RETREAT` ou vazio, se ainda não acabou.
var outcome := ""
var round_number := 0

## Grupo de inimigos cuja derrota encerra a luta. Vazio, se for preciso vencer todos.
var target_group := ""
## Rodadas que os heróis precisam aguentar. Com 0, não há prazo.
var rounds_to_survive := 0
## Os heróis podem deixar a luta pela borda.
var can_retreat := true
## Os inimigos fogem quando restar esta parte da força deles, de 0 a 1.
var flee_at := 0.0
## Os inimigos esperam escondidos: quem não os notar perde o primeiro turno.
var is_ambush := false

## Reação à espera de um jogador: `combatant`, `kind`, `target`, `strike` e `ally`, quem ela protege.
## Vazio, se não houver.
var reaction: Dictionary = {}
## Efeitos que duram, como descrito em `BattleEffects`.
var effects: Array[Dictionary] = []
## Áreas de magia, como descrito em `BattleZones`.
var zones: Array[Dictionary] = []
## Armas mágicas, como descrito em `BattleWeapons`.
var weapons: Array[Dictionary] = []
## Quem ajudou a atacar cada inimigo, pelo identificador do alvo.
var help: Dictionary[String, String] = {}
## Coisas do cenário que podem ser usadas, como descrito em `BattleActions`.
var features: Array[Dictionary] = []

var _combatants: Dictionary[String, Combatant] = {}
var _order: Array[String] = []
var _turn := -1
var _turn_count := 0
var _roll_count := 0
var _id_count := 0
## Grupos que chegam no começo de uma rodada.
var _reinforcements: Dictionary[int, Array] = {}


func _init(battle_id: String, arena: BattleGrid, dice: DiceRoller) -> void:
	id = battle_id
	grid = arena
	roller = dice


## Coloca alguém na luta, na casa que ele já tem.
func add(combatant: Combatant) -> void:
	assert(not _combatants.has(combatant.id), "Já está na luta: %s" % combatant.id)
	_combatants[combatant.id] = combatant
	combatant.last_seen = combatant.cell
	BattleSpells.import_boons(self, combatant)


## Alguém que chega no começo da rodada, se a luta ainda não tiver acabado.
func add_reinforcement(arrival_round: int, combatant: Combatant) -> void:
	_reinforcements.get_or_add(arrival_round, []).append(combatant)


## Rola a iniciativa de todos e passa a vez ao primeiro.
func start() -> void:
	assert(phase == Phase.PREPARING, "A luta já começou.")
	if is_ambush:
		_roll_ambush()
	var initiative := Initiative.new()
	for combatant in get_all():
		# Antes do primeiro turno já se pode reagir, a menos que haja surpresa.
		combatant.has_reaction = true
		_roll_initiative(combatant, initiative)
	_order = initiative.get_order()
	phase = Phase.TURN
	tell("battle_started", {"order": _order.duplicate()})
	_pass_turn()


func find(combatant_id: String) -> Combatant:
	return _combatants.get(combatant_id)


## Todos os que entraram na luta, inclusive os que já saíram dela.
func get_all() -> Array[Combatant]:
	return _combatants.values()


## Os que estão na arena e vivos.
func get_present() -> Array[Combatant]:
	return get_all().filter(func(combatant: Combatant) -> bool: return combatant.is_present())


## Adversários de alguém, na arena e vivos.
func get_opponents(of: Combatant) -> Array[Combatant]:
	return get_present().filter(of.is_against)


## Ordem das vezes, inclusive de quem já saiu da luta.
func get_order() -> Array[Combatant]:
	var order: Array[Combatant] = []
	order.assign(_order.map(find))
	return order


## De quem é a vez, ou `null` se a luta não estiver em andamento.
func get_current() -> Combatant:
	if phase in [Phase.PREPARING, Phase.ENDED] or _turn < 0:
		return null
	return find(_order[_turn])


## Explica por que quem está na vez não pode fazer isso, ou retorna vazio se puder.
func find_problem(command: Dictionary) -> String:
	if phase != Phase.TURN:
		return "Não é possível agir agora."
	return BattleActions.find_problem(self, get_current(), command)


## Executa um comando de quem está na vez. Retorna o motivo da recusa, ou vazio se ele foi feito.
func execute(command: Dictionary) -> String:
	var problem := find_problem(command)
	if problem.is_empty():
		_run(get_current(), command)
	return problem


## Responde à reação oferecida em `reaction`.
func answer_reaction(accepts: bool) -> void:
	if phase == Phase.REACTION:
		_reaction_answered.emit(accepts)


## Pergunta se alguém quer reagir a `target`. Quem não tem jogador sempre reage.
func ask_reaction(
	combatant: Combatant, kind: String, target: Combatant, strike: Strike, ally: Combatant = null
) -> bool:
	if combatant.player == Combatant.NO_PLAYER:
		return true
	reaction = {
		"combatant": combatant.id, "kind": kind, "target": target.id,
		"strike": strike.name if strike != null else "", "ally": "" if ally == null else ally.id,
	}
	phase = Phase.REACTION
	tell("reaction_offered", reaction)
	var accepts: bool = await _reaction_answered
	reaction = {}
	phase = Phase.TURN
	return accepts


## Verdadeiro se a luta acabou ou se quem age não pode continuar o que fazia.
func is_interrupted(combatant: Combatant) -> bool:
	return phase == Phase.ENDED or not combatant.is_able()


func tell(what: String, data := {}) -> void:
	happened.emit(data.merged({"what": what}))


## Identificador novo para uma rolagem.
func create_roll_id() -> String:
	_roll_count += 1
	return "%s/%d" % [id, _roll_count]


## Identificador novo para algo que surge na arena.
func create_id() -> String:
	_id_count += 1
	return "thing_%d" % _id_count


## Distingue um turno de todos os outros da luta.
func get_turn_key() -> String:
	return str(_turn_count)


## Casas ocupadas para quem quer se mover: `true` se dá para passar, mas não parar.
func list_occupied(mover: Combatant) -> Dictionary[Vector2i, bool]:
	var occupied: Dictionary[Vector2i, bool] = {}
	for other in get_present():
		if other != mover:
			var can_pass := _can_pass(mover, other)
			for cell in BattleGrid.list_cells(other.cell, other.size):
				occupied[cell] = can_pass
	return occupied


func get_distance(from: Combatant, to: Combatant) -> int:
	return BattleGrid.get_distance(from.cell, to.cell, from.size, to.size)


## Cobertura do alvo contra quem ataca, dos obstáculos e de outras criaturas no caminho.
func get_cover(from: Combatant, to: Combatant) -> BattleGrid.Cover:
	return get_cover_at(from, from.cell, to)


## O mesmo, se quem ataca estivesse em `cell`.
func get_cover_at(from: Combatant, cell: Vector2i, to: Combatant) -> BattleGrid.Cover:
	var cover := grid.get_cover(cell, to.cell, from.size, to.size)
	if cover != BattleGrid.Cover.NONE:
		return cover
	var bodies: Dictionary[Vector2i, bool] = {}
	for other in get_present():
		if other not in [from, to] and other.is_standing():
			for body_cell in BattleGrid.list_cells(other.cell, other.size):
				bodies[body_cell] = true
	if grid.crosses_any(cell, to.cell, bodies, from.size, to.size):
		return BattleGrid.Cover.HALF
	return cover


## Verdadeiro se `viewer` sabe onde o outro está e consegue vê-lo.
func can_see(viewer: Combatant, other: Combatant) -> bool:
	return (
		viewer.conditions.can_see() and not other.is_hidden
		and not other.conditions.has(Conditions.INVISIBLE)
		and grid.get_cover(viewer.cell, other.cell, viewer.size, other.size)
		!= BattleGrid.Cover.TOTAL
	)


## Verdadeiro se os inimigos restantes perderam a coragem. A força de um bando é a vida que resta a
## cada um, em partes, somada: quem caiu não conta, e quem está sozinho e ferido também foge.
func is_routed() -> bool:
	if flee_at <= 0.0:
		return false
	var count := 0
	var strength := 0.0
	for combatant in get_all():
		if combatant.is_hero():
			continue
		count += 1
		if combatant.is_present():
			var vitality := combatant.vitality
			strength += float(vitality.hit_points) / vitality.max_hit_points
	return strength <= count * flee_at


## Quantos inimigos largaram as armas.
func count_surrendered() -> int:
	return get_all().filter(func(one: Combatant) -> bool: return one.has_surrendered).size()


## Experiência dos inimigos vencidos. Quem fugiu também foi vencido.
func get_experience() -> int:
	var total := 0
	for combatant in get_all():
		if combatant.creature != null and not combatant.is_hero() and not combatant.is_present():
			total += combatant.creature.experience
	return total


func _run(actor: Combatant, command: Dictionary) -> void:
	await BattleActions.run(self, actor, command)
	BattleSpells.sweep(self)
	_check_end()
	if phase == Phase.ENDED:
		return
	# Quem caiu no próprio turno, ou saiu da luta, não tem mais o que fazer.
	if command.do == "end_turn" or not actor.is_able():
		_finish_turn(actor)
		_pass_turn()


## Um herói só é surpreendido se não notar nenhum dos inimigos.
func _roll_ambush() -> void:
	var lowest := 100
	for enemy in get_all():
		if enemy.is_hero():
			continue
		var result := enemy.create_check(Skills.STEALTH).roll(roller, create_roll_id())
		lowest = mini(lowest, result.total)
		enemy.is_hidden = BattleMoves.can_stay_hidden(self, enemy)
		tell("ambush_rolled", {"combatant": enemy.id, "roll": result.to_dict()})
	var surprised: Array[String] = []
	for hero in get_all():
		if hero.is_hero() and hero.get_passive_perception() < lowest:
			hero.is_surprised = true
			surprised.append(hero.id)
	tell("ambushed", {"surprised": surprised})


func _roll_initiative(combatant: Combatant, initiative: Initiative) -> void:
	var result := combatant.create_initiative().roll(roller, create_roll_id(), combatant.player)
	combatant.initiative = result.total
	initiative.add(combatant.id, result, combatant.get_attribute(Attributes.DEXTERITY))
	tell("initiative_rolled", {"combatant": combatant.id, "roll": result.to_dict()})


func _finish_turn(actor: Combatant) -> void:
	actor.is_surprised = false
	BattleZones.update(self, actor, "end")
	BattleEffects.update(self, actor, "end")
	BattleSpells.sweep(self)
	tell("turn_ended", {"combatant": actor.id})
	_check_end()


## Passa a vez até chegar a alguém que tenha algo a decidir.
func _pass_turn() -> void:
	for _attempt in _MAX_SKIPPED_TURNS:
		if phase == Phase.ENDED:
			return
		_turn += 1
		if _turn >= _order.size() or round_number == 0:
			_turn = 0
			_start_round()
			if phase == Phase.ENDED:
				return
		_turn_count += 1
		var actor := find(_order[_turn])
		if not actor.is_present():
			_count_down(actor)
			continue
		actor.refresh_turn()
		_forget_help_from(actor)
		BattleWeapons.update(self, actor)
		BattleZones.update(self, actor, "start")
		BattleEffects.update(self, actor, "start")
		BattleSpells.sweep(self)
		_check_end()
		if phase == Phase.ENDED or not actor.is_present():
			continue
		tell("turn_started", {"combatant": actor.id, "round": round_number})
		if actor.vitality.is_dying or (actor.is_able() and not actor.is_surprised):
			return
		tell("turn_skipped", {
			"combatant": actor.id, "is_surprised": actor.is_surprised and actor.is_able()
		})
		_finish_turn(actor)
	push_error("Ninguém consegue agir na luta %s." % id)
	_end(RETREAT)


## O tempo do que alguém deixou na arena corre mesmo sem ele.
func _count_down(actor: Combatant) -> void:
	BattleWeapons.update(self, actor)
	for when: String in ["start", "end"]:
		BattleZones.update(self, actor, when)
		BattleEffects.update(self, actor, when)
	BattleSpells.sweep(self)


func _start_round() -> void:
	round_number += 1
	if rounds_to_survive > 0 and round_number > rounds_to_survive:
		_end(VICTORY)
		return
	if _reinforcements.has(round_number):
		_bring_reinforcements()
	tell("round_started", {"round": round_number})


## Os recém-chegados entram na ordem conforme a iniciativa deles.
func _bring_reinforcements() -> void:
	var arrived: Array[String] = []
	for combatant: Combatant in _reinforcements[round_number]:
		combatant.cell = find_free_cell(combatant.cell, combatant)
		combatant.has_reaction = true
		add(combatant)
		_roll_initiative(combatant, Initiative.new())
		arrived.append(combatant.id)
		var position := _order.size()
		for index in _order.size():
			if find(_order[index]).initiative < combatant.initiative:
				position = index
				break
		_order.insert(position, combatant.id)
	_reinforcements.erase(round_number)
	tell("reinforcements_arrived", {"combatants": arrived, "order": _order.duplicate()})


## Casa livre mais próxima em que a criatura cabe. Sem nenhuma, devolve a própria casa.
func find_free_cell(near: Vector2i, combatant: Combatant) -> Vector2i:
	var occupied := list_occupied(combatant)
	for distance in maxi(grid.area.size.x, grid.area.size.y):
		for y in range(-distance, distance + 1):
			for x in range(-distance, distance + 1):
				var cell := near + Vector2i(x, y)
				if maxi(absi(x), absi(y)) != distance or not grid.has_room(cell, combatant.size):
					continue
				if not BattleGrid.list_cells(cell, combatant.size).any(
					func(part: Vector2i) -> bool: return occupied.has(part)
				):
					return cell
	return near


## Passa-se por um aliado, por quem está caído sem defesa e por quem tem um tamanho muito diferente.
func _can_pass(mover: Combatant, other: Combatant) -> bool:
	if not mover.is_against(other) or other.vitality.hit_points == 0:
		return true
	var difference := BodySize.compare(other.get_size_name(), mover.get_size_name())
	var is_nimble := mover.sheet != null and mover.sheet.race.is_nimble
	return absi(difference) >= 2 or (is_nimble and difference >= 1)


## A ajuda dura até o próximo turno de quem ajudou.
func _forget_help_from(actor: Combatant) -> void:
	for target_id: String in help.keys():
		if help[target_id] == actor.id:
			help.erase(target_id)


func _check_end() -> void:
	if phase in [Phase.PREPARING, Phase.ENDED]:
		return
	var heroes := get_all().filter(func(one: Combatant) -> bool: return one.is_hero())
	if not heroes.any(func(hero: Combatant) -> bool: return hero.is_standing()):
		var has_escaped := heroes.any(func(hero: Combatant) -> bool: return hero.has_left)
		_end(RETREAT if has_escaped else DEFEAT)
		return
	var must_fall := get_all().filter(func(one: Combatant) -> bool:
		return not one.is_hero() and (target_group.is_empty() or one.group == target_group)
	)
	if not must_fall.any(func(enemy: Combatant) -> bool: return enemy.is_present()):
		_end(VICTORY)


func _end(result: String) -> void:
	phase = Phase.ENDED
	outcome = result
	tell("battle_ended", {
		"outcome": outcome, "rounds": round_number, "experience": get_experience()
	})
