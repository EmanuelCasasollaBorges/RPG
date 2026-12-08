class_name QuestLog
extends RefCounted
## Andamento das missões: o estado de cada uma e os objetivos concluídos.
##
## Guarda só identificadores e estados. Cada alteração retorna `false`, sem mudar nada, se
## não for possível naquele momento. Se uma missão que não começou está bloqueada ou disponível,
## quem sabe é a `Story`, que avalia as condições.

# Os mesmos nomes usados pelas campanhas, em `CampaignSchema.QUEST_STATES`.
const INACTIVE := "inactive"
const LOCKED := "locked"
const AVAILABLE := "available"
const ACTIVE := "active"
const COMPLETED := "completed"
const FAILED := "failed"

## Estado das missões que já começaram.
var _states: Dictionary[String, String] = {}
## Objetivos concluídos, como `missão/objetivo`.
var _done_objectives: Dictionary[String, bool] = {}
## Objetivos ocultos já revelados, do mesmo jeito.
var _revealed_objectives: Dictionary[String, bool] = {}


func get_state(quest_id: String) -> String:
	return _states.get(quest_id, INACTIVE)


func get_active_ids() -> Array[String]:
	return _states.keys().filter(func(id: String) -> bool: return _states[id] == ACTIVE)


func get_started_ids() -> Array[String]:
	return _states.keys()


func start(quest_id: String) -> bool:
	if get_state(quest_id) != INACTIVE:
		return false
	_states[quest_id] = ACTIVE
	return true


func fail(quest_id: String) -> bool:
	if get_state(quest_id) != ACTIVE:
		return false
	_states[quest_id] = FAILED
	return true


## Conclui a missão se não faltar nenhum objetivo obrigatório.
func complete(quest: Quest) -> bool:
	if get_state(quest.id) != ACTIVE:
		return false
	for objective: Dictionary in quest.objectives:
		if not objective.optional and not is_objective_done(quest.id, objective.id):
			return false
	_states[quest.id] = COMPLETED
	return true


func is_objective_done(quest_id: String, objective_id: String) -> bool:
	return _done_objectives.has(_get_key(quest_id, objective_id))


## Objetivos que podem ser concluídos agora: a missão está ativa, os anteriores, prontos, e ele não
## está oculto.
func get_open_objectives(quest: Quest) -> Array[Dictionary]:
	var open: Array[Dictionary] = []
	if get_state(quest.id) != ACTIVE:
		return open
	for objective: Dictionary in quest.objectives:
		var is_unlocked: bool = objective.after.all(
			func(previous: String) -> bool: return is_objective_done(quest.id, previous)
		)
		if not is_unlocked or is_objective_done(quest.id, objective.id):
			continue
		if not objective.hidden or _revealed_objectives.has(_get_key(quest.id, objective.id)):
			open.append(objective)
	return open


func reveal_objective(quest_id: String, objective_id: String) -> bool:
	var key := _get_key(quest_id, objective_id)
	if _revealed_objectives.has(key) or get_state(quest_id) in [COMPLETED, FAILED]:
		return false
	_revealed_objectives[key] = true
	return true


func complete_objective(quest: Quest, objective_id: String) -> bool:
	var is_open := get_open_objectives(quest).any(
		func(objective: Dictionary) -> bool: return objective.id == objective_id
	)
	if is_open:
		_done_objectives[_get_key(quest.id, objective_id)] = true
	return is_open


func to_dict() -> Dictionary:
	return {
		"states": _states.duplicate(),
		"done": _done_objectives.duplicate(),
		"revealed": _revealed_objectives.duplicate(),
	}


func load_dict(data: Dictionary) -> void:
	_states.assign(data.states)
	_done_objectives.assign(data.done)
	_revealed_objectives.assign(data.revealed)


func _get_key(quest_id: String, objective_id: String) -> String:
	return "%s/%s" % [quest_id, objective_id]
