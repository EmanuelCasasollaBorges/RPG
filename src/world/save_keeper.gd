class_name SaveKeeper
extends Node
## Grava a aventura: sozinho, depois do que importa, ou a pedido de um jogador.
##
## Só grava com o grupo em repouso. O que pede um salvamento no meio de uma luta ou de uma conversa
## espera o fim dela, e vários pedidos juntos viram um só.

## Terminou uma gravação. `problem` é vazio se deu certo.
signal finished(problem: String)

## O que vale a pena guardar.
const _MOMENTS: Array[String] = [
	GameEvent.QUEST_COMPLETED, GameEvent.ENCOUNTER_RESOLVED, GameEvent.REWARD_GRANTED,
	GameEvent.MAP_ENTERED, GameEvent.HEROES_RESTED, GameEvent.LEVEL_GAINED, GameEvent.DECISION_MADE,
	GameEvent.CAMPAIGN_ENDED, GameEvent.SAVE_REQUESTED,
	GameEvent.PARTY_DAMAGED,
]
## Espera depois do último acontecimento, em segundos, para um salvamento servir a todos.
const _SETTLE_TIME := 0.6

## Desliga o salvamento automático, para os testes que não tratam dele.
static var is_automatic := true

## Tempo de jogo, em segundos. Não conta a pausa.
var played := 0.0

var _story: Story
var _master: GameMaster
var _find_problem: Callable
var _describe_party: Callable
var _id := ""
var _is_pending := false
var _settling := 0.0
## Hora da última gravação, em milissegundos desde a abertura do jogo, ou -1.
var _last_time := -1


## `find_problem` explica por que não se pode gravar agora, ou retorna vazio. `describe_party` retorna
## onde o grupo está, como em `docs/SAVE_DESIGN.md`.
func setup(
	story: Story, master: GameMaster, find_problem: Callable, describe_party: Callable
) -> void:
	_story = story
	_master = master
	_find_problem = find_problem
	_describe_party = describe_party
	_id = SaveStore.create_id()
	GameEvents.published.connect(_on_event_published)


## Continua a gravar no arquivo da aventura.
func resume(adventure: SavedAdventure) -> void:
	_id = adventure.id
	played = adventure.played
	_last_time = Time.get_ticks_msec()


func _process(delta: float) -> void:
	played += delta
	if not _is_pending:
		return
	_settling -= delta
	if _settling <= 0.0 and find_problem().is_empty():
		save()


func _notification(what: int) -> void:
	# Fechar a janela não perde o que já dava para guardar.
	if what == NOTIFICATION_WM_CLOSE_REQUEST and is_automatic and _story != null:
		if find_problem().is_empty():
			save()


## Explica por que não dá para gravar agora, ou retorna vazio.
func find_problem() -> String:
	return _find_problem.call()


## Grava agora. Retorna o que impediu, ou vazio se deu certo.
func save() -> String:
	var problem := find_problem()
	if problem.is_empty():
		_is_pending = false
		var error := SaveStore.write(_create_adventure())
		if error != OK:
			push_error("Aventura não gravada: %s" % error_string(error))
			problem = "Não foi possível gravar no disco. O salvamento anterior continua valendo."
		else:
			_last_time = Time.get_ticks_msec()
		finished.emit(problem)
	return problem


## Minutos desde a última gravação, ou -1 se ainda não houve nenhuma.
func get_minutes_since() -> int:
	@warning_ignore("integer_division")
	return -1 if _last_time < 0 else (Time.get_ticks_msec() - _last_time) / 60_000


func _create_adventure() -> SavedAdventure:
	var campaign := _story.campaign
	var adventure := SavedAdventure.new()
	adventure.id = _id
	adventure.saved_at = int(Time.get_unix_time_from_system())
	adventure.played = int(played)
	adventure.campaign_id = campaign.id
	adventure.campaign_version = campaign.version
	adventure.campaign_name = campaign.name
	adventure.place = campaign.maps[_story.current_map].name
	adventure.chapter = _story.get_chapter().name
	adventure.state = {
		"story": _story.save_for_later(),
		"party": _describe_party.call(),
		"master": _master.save_state(),
	}
	return adventure


func _on_event_published(event: GameEvent) -> void:
	if event.type in _MOMENTS and is_automatic:
		_is_pending = true
		_settling = _SETTLE_TIME
