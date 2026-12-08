class_name ObjectLog
extends RefCounted
## Estado dos objetos dos mapas e quais já foram usados.
##
## Guarda só identificadores e estados, para que tudo continue como ficou quando o grupo volta
## a um mapa. Não sabe o que o uso provoca: isso é da `Story`.

## Estado dos objetos que já mudaram.
var _states: Dictionary[String, String] = {}
var _used: Dictionary[String, bool] = {}


func get_state(object: Dictionary) -> String:
	return _states.get(object.id, _get_first_state(object))


## Retorna `false` se o objeto já estava no estado.
func set_state(object: Dictionary, state: String) -> bool:
	if get_state(object) == state:
		return false
	_states[object.id] = state
	return true


func is_used(object_id: String) -> bool:
	return _used.has(object_id)


## Retorna `true` só na primeira vez, para nada ser entregue em dobro.
func mark_used(object_id: String) -> bool:
	if is_used(object_id):
		return false
	_used[object_id] = true
	return true


## Estado em que o objeto fica ao ser usado agora. Só uma alavanca com `toggles` ou `effects_off`
## volta atrás.
func get_next_state(object: Dictionary) -> String:
	var states := CampaignSchema.OBJECT_STATES[object.kind]
	if object.kind == "lever" and (object.toggles or not object.effects_off.is_empty()):
		return states[0] if get_state(object) == states[1] else states[1]
	return states[1]


func to_dict() -> Dictionary:
	return {"states": _states.duplicate(), "used": _used.duplicate()}


func load_dict(data: Dictionary) -> void:
	_states.assign(data.states)
	_used.assign(data.used)


func _get_first_state(object: Dictionary) -> String:
	if object.state.is_empty():
		return CampaignSchema.OBJECT_STATES[object.kind][0]
	return object.state
