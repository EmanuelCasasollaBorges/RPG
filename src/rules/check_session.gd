class_name CheckSession
extends RefCounted
## Um teste em andamento: quem rola, quem ajuda e o que saiu.
##
## O resultado nasce aqui, dos testes montados com as fichas e dos dados. Não há como informá-lo de
## fora nem rolar de novo.

const NOBODY := DiceRequest.NO_PLAYER

## Verdadeiro se todos rolam, e o grupo passa com metade.
var is_group := false
## Verdadeiro se outro personagem pode ajudar quem rola.
var allows_help := false
var difficulty: int
## Vaga de quem rola, ou `NOBODY` enquanto ninguém se oferece. Em um teste em grupo, sempre
## `NOBODY`.
var leader := NOBODY
## Vaga de quem ajuda, ou `NOBODY`.
var helper := NOBODY

var _id: String
var _roller: DiceRoller
## Teste de cada um que conseguiria tentar, pela vaga.
var _tests: Dictionary[int, D20Test]
## Vagas de quem ainda pode rolar.
var _candidates: Array[int] = []
var _results: Dictionary[int, D20Result] = {}


## `id` identifica a tentativa. `candidates` são as vagas, entre as de `tests`, de quem ainda pode
## rolar: quem já gastou a sua chance só pode ajudar.
func _init(
	id: String, roller: DiceRoller, tests: Dictionary[int, D20Test], candidates: Array[int],
	target: int
) -> void:
	_id = id
	_roller = roller
	_tests = tests
	_candidates = candidates
	difficulty = target


## Vagas de quem pode rolar, em ordem.
func get_candidates() -> Array[int]:
	return _candidates.duplicate()


## Teste do jogador, já com a ajuda, ou `null` se ele não conseguiria tentar.
func get_test(player: int) -> D20Test:
	return _tests.get(player)


func can_lead(player: int) -> bool:
	return not is_group and leader == NOBODY and player in _candidates


## O jogador assume o teste. Retorna `false` se ele não puder ou se outro já o assumiu.
func lead(player: int) -> bool:
	if not can_lead(player):
		return false
	leader = player
	return true


## Só ajuda quem também conseguiria tentar sozinho.
func can_help(player: int) -> bool:
	return (
		allows_help and not is_group and leader != NOBODY and helper == NOBODY
		and player != leader and _tests.has(player) and _results.is_empty()
	)


## O jogador ajuda, e quem rola ganha vantagem. Retorna `false` se ele não puder.
func help(player: int) -> bool:
	if not can_help(player):
		return false
	helper = player
	_tests[leader].add_advantage("Ajuda de %s" % _tests[player].character)
	return true


## Verdadeiro se falta a rolagem do jogador.
func can_roll(player: int) -> bool:
	if _results.has(player):
		return false
	return player in _candidates if is_group else player != NOBODY and player == leader


## Rola pelo jogador e fixa o resultado. Retorna `null` se não for a vez dele ou se ele já rolou.
func roll(player: int) -> D20Result:
	if not can_roll(player):
		return null
	_results[player] = _tests[player].roll(
		_roller, "%s/%d" % [_id, player], player, difficulty
	)
	return _results[player]


## Resultado do jogador, ou `null` se ele não rolou.
func get_result(player: int) -> D20Result:
	return _results.get(player)


## Resultados até agora, na ordem em que saíram.
func get_results() -> Array[D20Result]:
	var results: Array[D20Result] = []
	results.assign(_results.values())
	return results


## Verdadeiro se todos que deviam rolar já rolaram.
func is_resolved() -> bool:
	return _results.size() == (_candidates.size() if is_group else 1)


func is_success() -> bool:
	return is_resolved() and Checks.is_group_success(get_results())
