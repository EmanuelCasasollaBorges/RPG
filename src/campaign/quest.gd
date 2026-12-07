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
## Objetivos, na ordem em que são exibidos.
var objectives: Array:
	get:
		return _definition.objectives
## Efeitos de concluir a missão.
var on_complete: Array:
	get:
		return _definition.on_complete

var _definition: Dictionary


func _init(definition: Dictionary) -> void:
	_definition = definition


## Objetivo com o identificador, ou um dicionário vazio se não existir.
func find_objective(objective_id: String) -> Dictionary:
	for objective: Dictionary in objectives:
		if objective.id == objective_id:
			return objective
	return {}
