class_name GroupVote
extends RefCounted
## Decisão de todos os que estão jogando. Quem está sem controle não vota nem é esperado.

## Vagas que já votaram.
var _votes: Dictionary[int, bool] = {}


func clear() -> void:
	_votes.clear()


func add(slot: PlayerSlot) -> void:
	_votes[slot.index] = true


func is_empty() -> bool:
	return _votes.is_empty()


func is_complete() -> bool:
	return not list_voters().is_empty() and _list_missing().is_empty()


## Quem falta votar, como "Faltam J2 e J3".
func describe_missing() -> String:
	var labels := PackedStringArray(
		_list_missing().map(func(slot: PlayerSlot) -> String: return slot.get_label())
	)
	if labels.size() < 2:
		return "Falta %s" % "".join(labels)
	return "Faltam %s e %s" % [", ".join(labels.slice(0, -1)), labels[-1]]


static func list_voters() -> Array[PlayerSlot]:
	return PlayerRoster.get_present_slots().filter(
		func(slot: PlayerSlot) -> bool: return not slot.is_missing_controller()
	)


func _list_missing() -> Array[PlayerSlot]:
	return list_voters().filter(
		func(slot: PlayerSlot) -> bool: return not _votes.has(slot.index)
	)
