class_name Dialogue
extends RefCounted
## Definição de uma conversa: falas ligadas por respostas. Somente leitura.

var id: String:
	get:
		return _definition.id
## Começos possíveis, em ordem. Vale o primeiro cujas condições forem verdade.
var starts: Array:
	get:
		return _definition.starts

var _definition: Dictionary
var _nodes: Dictionary[String, Dictionary] = {}


func _init(definition: Dictionary) -> void:
	_definition = definition
	for node: Dictionary in definition.nodes:
		_nodes[node.id] = node


## Fala com o identificador, ou um dicionário vazio se não existir.
func find_node(node_id: String) -> Dictionary:
	return _nodes.get(node_id, {})


## Todas as falas, na ordem do arquivo.
func list_nodes() -> Array[Dictionary]:
	return _nodes.values()
