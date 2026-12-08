class_name ScriptedGameMaster
extends GameMaster
## Mestre que segue as regras escritas na campanha, sem depender de nada fora do jogo.
##
## A cada evento, conta as narrações e pede os testes e os encontros que esperavam por ele. Uma
## narração que chega antes das que devem precedê-la espera a vez. Também lembra o grupo cansado de
## descansar, uma vez por dia em cada mapa, escolhe o que acontece em cada noite e pede para guardar
## a aventura quando o tempo passa sem que nada mais aconteça.

## Momentos em que vale a pena lembrar o descanso.
const _TIRING: Array[String] = [GameEvent.ENCOUNTER_RESOLVED, GameEvent.PERIOD_CHANGED]
## Momentos que o salvamento automático não conhece e que vale a pena guardar.
const _WORTH_SAVING: Array[String] = [GameEvent.CAMP_STARTED, GameEvent.PERIOD_CHANGED]

## Narrações já provocadas, à espera das anteriores.
var _waiting: Array[String] = []
## Dia e mapa em que o grupo foi lembrado de descansar, como `2/forest`.
var _advised := ""


func observe(event: GameEvent) -> void:
	for narration_id: String in desk.campaign.narrations:
		if event.matches(desk.campaign.narrations[narration_id].when):
			_react(narration_id)
	_tell_waiting()
	for check_id: String in desk.campaign.checks:
		if event.matches(desk.campaign.checks[check_id].when):
			desk.request_check(check_id)
	for encounter_id: String in desk.campaign.encounters:
		if event.matches(desk.campaign.encounters[encounter_id].when):
			desk.request_encounter(encounter_id)
	if event.type in _TIRING:
		_advise_rest()
	if event.type in _WORTH_SAVING:
		desk.request_save()
	if event.type == GameEvent.REST_STARTED and event.data.kind == Hero.LONG_REST:
		_choose_night()


func _advise_rest() -> void:
	var snapshot := desk.get_snapshot()
	var moment := "%d/%s" % [snapshot.time.day, snapshot.map]
	if moment != _advised and desk.advise_rest():
		_advised = moment


## Na ordem em que a campanha escreveu. Cada noite só acontece uma vez.
func _choose_night() -> void:
	var nights := desk.list_nights()
	if not nights.is_empty():
		desk.request_night(nights[0])


func save_state() -> Dictionary:
	return {"waiting": _waiting.duplicate(), "advised": _advised}


func load_state(state: Dictionary) -> void:
	_waiting.clear()
	_advised = str(state.get("advised", ""))
	if state.get("waiting") is Array:
		for narration_id: Variant in state.waiting:
			if desk.campaign.narrations.has(narration_id):
				_waiting.append(narration_id)


func _react(narration_id: String) -> void:
	var narration: Dictionary = desk.campaign.narrations[narration_id]
	if narration.after.all(desk.has_told):
		desk.tell(narration_id)
	elif desk.is_met(narration["if"]) and narration_id not in _waiting:
		_waiting.append(narration_id)


## Contar uma pode liberar outra, então repete até nenhuma avançar.
func _tell_waiting() -> void:
	var has_advanced := true
	while has_advanced:
		has_advanced = false
		for narration_id in _waiting.duplicate():
			if desk.campaign.narrations[narration_id].after.all(desk.has_told):
				_waiting.erase(narration_id)
				has_advanced = desk.tell(narration_id) or has_advanced
