class_name Tutorial
extends RefCounted
## As dicas de cada jogador: o nível de ajuda que escolheu e as que já viu. Fica no retrato da partida.
##
## Ninguém vê a mesma dica duas vezes sem pedir: o guia do diário mostra todas de novo. A ajuda nunca
## decide nada por ninguém.

const BEGINNER := "beginner"
const FAMILIAR := "familiar"
const EXPERT := "expert"
const LEVELS: Array[String] = [BEGINNER, FAMILIAR, EXPERT]
const LEVEL_NAMES: Dictionary[String, String] = {
	BEGINNER: "Iniciante", FAMILIAR: "Familiarizado", EXPERT: "Experiente",
}
const LEVEL_DESCRIPTIONS: Dictionary[String, String] = {
	BEGINNER: "Todas as dicas: as regras do RPG e o jeito deste jogo.",
	FAMILIAR: "Só as dicas do jogo, para quem já conhece as regras.",
	EXPERT: "Nenhuma dica sozinha. O guia do diário continua aberto.",
}

var _levels: Dictionary[int, String] = {}
var _seen: Dictionary[int, Dictionary] = {}


func get_level(player: int) -> String:
	return _levels.get(player, BEGINNER)


func set_level(player: int, level: String) -> void:
	assert(level in LEVELS, "Nível de ajuda desconhecido: %s" % level)
	_levels[player] = level


## Passa ao próximo nível, e do último volta ao primeiro. Retorna o novo.
func change_level(player: int) -> String:
	var level := LEVELS[(LEVELS.find(get_level(player)) + 1) % LEVELS.size()]
	set_level(player, level)
	return level


func has_seen(player: int, tip_id: String) -> bool:
	return _seen.get(player, {}).has(tip_id)


## Verdadeiro se a dica deve aparecer para o jogador: ele não a viu e o nível dele a pede.
func wants(player: int, tip_id: String) -> bool:
	var tip := TipCatalog.find(tip_id)
	if tip.is_empty() or has_seen(player, tip_id):
		return false
	match get_level(player):
		BEGINNER:
			return true
		FAMILIAR:
			return tip.level == "game"
	return false


## Quem, entre `players`, deve ver a dica agora.
func list_readers(tip_id: String, players: Array[int]) -> Array[int]:
	var readers: Array[int] = []
	for player in players:
		if wants(player, tip_id) and player not in readers:
			readers.append(player)
	return readers


## A dica apareceu na tela para esses jogadores.
func mark_seen(tip_id: String, players: Array[int]) -> void:
	for player in players:
		_seen.get_or_add(player, {})[tip_id] = true


## Quantas dicas o jogador já viu.
func count_seen(player: int) -> int:
	return _seen.get(player, {}).size()


## Esquece as dicas vistas por um jogador, para elas aparecerem de novo.
func forget(player: int) -> void:
	_seen.erase(player)


func to_dict() -> Dictionary:
	var levels := {}
	for player in _levels:
		levels[str(player)] = _levels[player]
	var seen := {}
	for player in _seen:
		seen[str(player)] = _seen[player].duplicate()
	return {"levels": levels, "seen": seen}


## Dicas que não existem mais, de outra versão do jogo, são esquecidas.
func load_dict(data: Dictionary) -> void:
	_levels.clear()
	_seen.clear()
	for player: String in data.get("levels", {}):
		if data.levels[player] in LEVELS:
			_levels[int(player)] = data.levels[player]
	for player: String in data.get("seen", {}):
		var tips := {}
		for tip_id: String in data.seen[player]:
			if not TipCatalog.find(tip_id).is_empty():
				tips[tip_id] = true
		_seen[int(player)] = tips
