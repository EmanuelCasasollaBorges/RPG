class_name RestSession
extends RefCounted
## Um descanso em andamento: quem já aceitou, o que cada um recupera e quem já terminou.
##
## Cada jogador só mexe no próprio herói. Nada acontece antes de todos os presentes aceitarem, e quem
## abriu a sessão confere as regras do lugar em `begin` e encerra a hora em `finish`.

signal changed

enum Step {
	## Todos veem o que vão recuperar e aceitam ou desistem.
	CONFIRM,
	## No descanso curto, cada um gasta os dados de vida e escolhe os espaços.
	RECOVER,
	## Algo aconteceu durante a noite.
	NIGHT,
	## Acabou. `results` conta o que cada um recuperou.
	DONE,
}

## Um dos `Hero.RESTS`.
var kind: String
var step := Step.CONFIRM
## O que aconteceu durante a noite, com `title`, `text` e `interrupts`, ou vazio.
var night: Dictionary = {}
## O que cada um recuperou, como em `HEROES_RESTED`.
var results: Array = []

var _id: String
var _roller: DiceRoller
var _party: Dictionary[int, Hero]
## Vagas de quem veio jogar. Pelos outros, valem as sugestões.
var _present: Array[int]
## Retorna o que impede o descanso, ou vazio se ele começou.
var _begin: Callable
var _finish: Callable
var _accepted: Dictionary[int, bool] = {}
var _finished: Dictionary[int, bool] = {}
var _healed: Dictionary[int, int] = {}
## Espaços escolhidos para a Recuperação Arcana.
var _picks: Dictionary[int, Array] = {}
## Quem tinha talentos ou espaços a recuperar quando o descanso começou.
var _drained: Dictionary[int, bool] = {}


## `id` identifica o descanso nas rolagens.
func _init(
	rest_kind: String, id: String, party: Dictionary[int, Hero], present: Array[int],
	roller: DiceRoller, begin: Callable, finish: Callable
) -> void:
	kind = rest_kind
	_id = id
	_party = party
	_present = present
	_roller = roller
	_begin = begin
	_finish = finish


func has_accepted(player: int) -> bool:
	return _accepted.has(player)


## O jogador aceita ou volta atrás. Quando todos aceitam, o descanso começa. Retorna o que o impediu,
## ou vazio.
func toggle(player: int) -> String:
	if step != Step.CONFIRM or player not in _present:
		return ""
	if not _accepted.erase(player):
		_accepted[player] = true
	var problem := ""
	if _present.all(has_accepted):
		problem = _begin.call(self)
		if not problem.is_empty():
			_accepted.clear()
	changed.emit()
	return problem


## Começa a hora do descanso curto. Quem não veio segue as sugestões.
func start_recovery() -> void:
	step = Step.RECOVER
	for player in _party:
		_healed[player] = 0
		_drained[player] = _party[player].is_drained(kind)
		_party[player].begin_short_rest()
		_picks[player] = _suggest_slots(player)
		if player not in _present:
			_take_suggestions(player)


func is_finished(player: int) -> bool:
	return _finished.has(player)


## Pontos de vida que o herói já recuperou neste descanso.
func get_healed(player: int) -> int:
	return _healed.get(player, 0)


## Explica por que o jogador não pode rolar mais um dado de vida, ou retorna vazio.
func find_roll_problem(player: int) -> String:
	if step != Step.RECOVER or is_finished(player):
		return "O descanso já acabou."
	return _party[player].find_hit_die_problem()


## Gasta um dado de vida do herói. Retorna `natural`, o número do dado, e `amount`, os pontos que ele
## curou. Vazio, se não pôde.
func roll(player: int) -> Dictionary:
	if not find_roll_problem(player).is_empty():
		return {}
	var result := _party[player].spend_hit_die(_roller, _id, player)
	_healed[player] += result.amount
	changed.emit()
	return result


## Soma dos níveis que ainda cabem na Recuperação Arcana do herói.
func get_budget_left(player: int) -> int:
	var used := 0
	for level: int in get_picks(player):
		used += level
	return _party[player].get_recovery_budget() - used if step == Step.RECOVER else 0


## Níveis dos espaços que o herói vai recuperar, do maior para o menor.
func get_picks(player: int) -> Array:
	return _picks.get(player, [])


func count_picks(player: int, level: int) -> int:
	return get_picks(player).count(level)


## Acrescenta ou tira um espaço do nível. Retorna o que impediu, ou vazio.
func change_pick(player: int, level: int, step_by: int) -> String:
	if step != Step.RECOVER or is_finished(player):
		return "O descanso já acabou."
	var picks := get_picks(player)
	if step_by < 0:
		picks.erase(level)
	elif count_picks(player, level) >= _party[player].magic.get_spent_slots(level):
		return "Não há mais espaços gastos desse nível."
	elif get_budget_left(player) < level:
		return "Não cabe. Tire outro espaço antes."
	else:
		picks.append(level)
		picks.sort()
		picks.reverse()
	changed.emit()
	return ""


## O herói está pronto para seguir. O descanso acaba quando todos estiverem.
func finish(player: int) -> void:
	if step != Step.RECOVER or is_finished(player):
		return
	var picks: Array[int] = []
	picks.assign(get_picks(player))
	_party[player].recover_slots(picks)
	_finished[player] = true
	if _party.keys().all(is_finished):
		for hero_player in _party:
			add_result(hero_player, get_healed(hero_player), "", _drained[hero_player])
		step = Step.DONE
		_finish.call(self)
	changed.emit()


## A noite passou, com ou sem algo no meio dela.
func end_night(happening: Dictionary) -> void:
	night = happening
	step = Step.DONE if night.is_empty() else Step.NIGHT


## Segue do que aconteceu durante a noite para o amanhecer. Uma noite interrompida acaba aí.
func wake_up() -> void:
	if step == Step.NIGHT:
		step = Step.DONE
		changed.emit()


func is_interrupted() -> bool:
	return night.get("interrupts", false)


## Termina pelo jogador que ficou sem controle, com as sugestões.
func finish_alone(player: int) -> void:
	if step == Step.RECOVER and not is_finished(player):
		_take_suggestions(player)


## Anota o que um herói recuperou.
func add_result(player: int, amount: int, food: String, has_power: bool) -> void:
	results.append({
		"name": _party[player].sheet.character_name, "player": player, "amount": amount,
		"food": food, "has_power": has_power,
	})


func _take_suggestions(player: int) -> void:
	while _party[player].is_hit_die_worth():
		_healed[player] += _party[player].spend_hit_die(_roller, _id, player).amount
	finish(player)


func _suggest_slots(player: int) -> Array:
	var hero := _party[player]
	return Array(hero.magic.suggest_recovery(hero.get_recovery_budget()))
