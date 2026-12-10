class_name Quest
extends RefCounted
## Definição de uma missão e seus objetivos. Somente leitura, sem o andamento.

var id: String:
	get:
		return _definition.id
var name: String:
	get:
		return _definition.name
var description: String:
	get:
		return _definition.description
## O que o grupo viveu nela, para a recapitulação. Pode ser vazio.
var recap: String:
	get:
		return _definition.recap
## Verdadeiro se faz parte da história principal.
var is_main: bool:
	get:
		return _definition.kind == "main"
## Condições para a missão deixar de estar bloqueada.
var requires: Array:
	get:
		return _definition.requires
## Objetivos, na ordem em que são exibidos.
var objectives: Array:
	get:
		return _definition.objectives
## O que o grupo recebe ao concluí-la, ou `null`.
var reward: Variant:
	get:
		return _definition.reward
## Efeitos de concluir a missão.
var on_complete: Array:
	get:
		return _definition.on_complete
## Efeitos de fracassar.
var on_fail: Array:
	get:
		return _definition.on_fail

var _definition: Dictionary


func _init(definition: Dictionary) -> void:
	_definition = definition


## Objetivo com o identificador, ou um dicionário vazio se não existir.
func find_objective(objective_id: String) -> Dictionary:
	for objective: Dictionary in objectives:
		if objective.id == objective_id:
			return objective
	return {}
