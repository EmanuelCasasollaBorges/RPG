extends Node
## Autoload `GameEvents`: central por onde os módulos se comunicam sem se conhecerem.
##
## Quem quer saber dos eventos conecta-se a `published` e observa `event.type`.

## Emitido para cada evento, sempre na ordem em que foram publicados.
signal published(event: GameEvent)

var _queue: Array[GameEvent] = []
var _is_dispatching := false


## Entrega um evento a todos os observadores. Um evento inválido é recusado com um erro.
##
## Se um observador publicar outro evento, ele espera o atual chegar a todos. Nesse caso,
## ainda não terá sido entregue quando esta função retornar.
func publish(type: String, data: Dictionary = {}) -> void:
	var problem := GameEvent.find_problem(type, data)
	if not problem.is_empty():
		push_error("Evento '%s' recusado: %s." % [type, problem])
		return

	_queue.append(GameEvent.new(type, data))
	if _is_dispatching:
		return
	_is_dispatching = true
	while not _queue.is_empty():
		published.emit(_queue.pop_front())
	_is_dispatching = false
