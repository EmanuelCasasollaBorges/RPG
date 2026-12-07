class_name Story
extends Node
## Estado narrativo da partida: marcas, missões, objetos dos mapas e diário do grupo.
##
## Nasce e termina com a aventura. Só muda por `apply`, por `use_object` ou por eventos que
## concluem objetivos, e publica cada mudança. O conteúdo vem sempre da campanha.

var campaign: Campaign

var _flags: Dictionary[String, bool] = {}
var _quests := QuestLog.new()
var _objects := ObjectLog.new()
## Tudo o que o grupo já recebeu, à espera do inventário e dos níveis.
var _rewards: Array[Dictionary] = []
var _journal: Array[String] = []


func _ready() -> void:
	GameEvents.published.connect(_on_event_published)


func has_flag(flag: String) -> bool:
	return _flags.has(flag)


## Estado da missão, como uma das constantes de `QuestLog`.
func get_quest_state(quest_id: String) -> String:
	return _quests.get_state(quest_id)


func is_objective_done(quest_id: String, objective_id: String) -> bool:
	return _quests.is_objective_done(quest_id, objective_id)


## Anotações do diário, da mais antiga para a mais nova.
func get_journal() -> Array[String]:
	return _journal.duplicate()


## Recompensas recebidas, da mais antiga para a mais nova, como no evento `reward_granted`.
func get_rewards() -> Array[Dictionary]:
	return _rewards.duplicate()


## Um dos estados do tipo do objeto, em `CampaignSchema.OBJECT_STATES`.
func get_object_state(object_id: String) -> String:
	return _objects.get_state(campaign.find_object(object_id))


## Verdadeiro se a tranca impede o uso. `sheet` é o personagem de quem tenta: uma campanha pode
## deixar só um ladino abrir um baú. Um objeto já aberto não volta a trancar, a menos que leve
## a outro mapa: a passagem pode ser fechada pela história.
func is_object_locked(object_id: String, sheet: CharacterSheet = null) -> bool:
	var object := campaign.find_object(object_id)
	if object.locked == null or not is_met(object.locked["if"], sheet):
		return false
	var is_open: bool = get_object_state(object_id) == CampaignSchema.OBJECT_STATES[object.kind][1]
	return not is_open or _leads_away(object)


## Verdadeiro se usar o objeto ainda faz alguma coisa.
func can_use_object(object_id: String) -> bool:
	var object := campaign.find_object(object_id)
	match object.kind:
		"door" when object.to == null:
			return get_object_state(object_id) != "open"
		"lever":
			return _objects.get_next_state(object) != get_object_state(object_id)
	return true


## Verdadeiro se todas as condições forem verdade. `sheet` é o personagem de quem age; sem
## ninguém agindo, condições sobre raça, classe ou atributo são falsas.
func is_met(conditions: Array, sheet: CharacterSheet = null) -> bool:
	return conditions.all(_is_true.bind(sheet))


## Executa os efeitos, em ordem.
func apply(effects: Array) -> void:
	for effect: Dictionary in effects:
		_apply_effect(effect)


## Um jogador usa um objeto. `player` é a posição da vaga dele, e `sheet`, a ficha.
##
## O conteúdo só é entregue no primeiro uso: se dois jogadores abrirem um baú juntos, o segundo
## já o encontra vazio.
func use_object(object_id: String, player: int, sheet: CharacterSheet) -> void:
	if not can_use_object(object_id):
		return
	var object := campaign.find_object(object_id)
	var use := {
		"object": object_id,
		"kind": object.kind,
		"map": campaign.get_object_map(object_id),
		"player": player,
	}
	if is_object_locked(object_id, sheet):
		GameEvents.publish(GameEvent.OBJECT_REFUSED, use)
		_request_reading(object, [object.locked.text], player)
		return

	var is_new := _objects.mark_used(object_id)
	var has_changed := _change_object(object, _objects.get_next_state(object))
	GameEvents.publish(GameEvent.OBJECT_USED, use)
	# O texto vem antes dos efeitos, que podem pedir narrações sobre o que foi lido.
	_request_reading(object, _get_pages(object, is_new, has_changed), player)
	if object.kind == "campfire" and not has_changed:
		GameEvents.publish(GameEvent.REST_REQUESTED, {"object": object_id, "player": player})
	_apply_use(object, is_new and (has_changed or object.kind != "chest"))
	if _leads_away(object):
		GameEvents.publish(GameEvent.EXIT_REQUESTED, {"object": object_id, "player": player})


func _is_true(condition: Dictionary, sheet: CharacterSheet) -> bool:
	if condition.has("flag"):
		return has_flag(condition.flag) == condition["is"]
	if condition.has("quest"):
		return get_quest_state(condition.quest) == condition["is"]
	if condition.has("objective"):
		return is_objective_done(condition.of, condition.objective) == condition["is"]
	if condition.has("object"):
		return get_object_state(condition.object) == condition["is"]
	if condition.has("any"):
		return condition.any.any(_is_true.bind(sheet))
	if condition.has("not"):
		return not _is_true(condition["not"], sheet)
	if sheet == null:
		return false
	if condition.has("race"):
		return sheet.race.id == condition.race
	if condition.has("class"):
		return sheet.character_class.id == condition["class"]
	return sheet.get_attribute(condition.attribute) >= condition.min


func _apply_effect(effect: Dictionary) -> void:
	if effect.has("set_flag"):
		_change_flag(effect.set_flag, true)
	elif effect.has("clear_flag"):
		_change_flag(effect.clear_flag, false)
	elif effect.has("start_quest"):
		if _quests.start(effect.start_quest):
			GameEvents.publish(GameEvent.QUEST_STARTED, {"quest": effect.start_quest})
	elif effect.has("fail_quest"):
		if _quests.fail(effect.fail_quest):
			GameEvents.publish(GameEvent.QUEST_FAILED, {"quest": effect.fail_quest})
	elif effect.has("complete_objective"):
		_complete_objective(campaign.find_quest(effect.of), effect.complete_objective)
	elif effect.has("set_object"):
		_change_object(campaign.find_object(effect.set_object), effect.to)
	elif effect.has("journal"):
		_journal.append(effect.journal)
		GameEvents.publish(GameEvent.JOURNAL_ENTRY_ADDED, {"text": effect.journal})
	elif effect.has("narrate"):
		GameEvents.publish(GameEvent.NARRATION_REQUESTED, {
			"title": effect.title, "text": effect.narrate, "wait": effect.wait
		})
	elif effect.has("travel"):
		GameEvents.publish(GameEvent.TRAVEL_REQUESTED, effect.travel)


func _change_flag(flag: String, value: bool) -> void:
	if has_flag(flag) == value:
		return
	if value:
		_flags[flag] = true
	else:
		_flags.erase(flag)
	GameEvents.publish(GameEvent.FLAG_CHANGED, {"flag": flag, "value": value})


func _leads_away(object: Dictionary) -> bool:
	return object.get("to") != null


## Retorna `false` se o objeto já estava no estado.
func _change_object(object: Dictionary, state: String) -> bool:
	if not _objects.set_state(object, state):
		return false
	GameEvents.publish(GameEvent.OBJECT_STATE_CHANGED, {
		"object": object.id, "state": state, "map": campaign.get_object_map(object.id)
	})
	return true


## O que se lê ao usar um objeto.
func _get_pages(object: Dictionary, is_new: bool, has_changed: bool) -> Array:
	match object.kind:
		"chest":
			return object.pages if is_new and has_changed else [object.empty_text]
		"campfire":
			return object.pages if has_changed else [object.rest_text]
		"door", "exit", "lever":
			return object.pages if has_changed else []
	return object.pages


func _request_reading(object: Dictionary, pages: Array, player: int) -> void:
	if not pages.is_empty():
		GameEvents.publish(GameEvent.READING_REQUESTED, {
			"title": object.name, "pages": pages, "kind": object.kind, "player": player
		})


## Efeitos do uso, só na primeira vez. Uma alavanca que volta atrás age a cada movimento.
func _apply_use(object: Dictionary, is_first: bool) -> void:
	if object.kind == "lever" and not object.effects_off.is_empty():
		apply(object.effects if get_object_state(object.id) == "on" else object.effects_off)
	elif is_first:
		if object.kind == "chest" and object.loot != null:
			_grant(object.id, object.loot)
		apply(object.effects)


func _grant(source: String, reward: Dictionary) -> void:
	var granted := reward.merged({"source": source})
	_rewards.append(granted)
	GameEvents.publish(GameEvent.REWARD_GRANTED, granted)


func _complete_objective(quest: Quest, objective_id: String) -> void:
	if not _quests.complete_objective(quest, objective_id):
		return
	GameEvents.publish(GameEvent.OBJECTIVE_COMPLETED, {
		"quest": quest.id, "objective": objective_id
	})
	apply(quest.find_objective(objective_id).effects)
	if _quests.complete(quest):
		GameEvents.publish(GameEvent.QUEST_COMPLETED, {"quest": quest.id})
		apply(quest.on_complete)


## Conclui os objetivos que esperavam pelo evento.
func _on_event_published(event: GameEvent) -> void:
	for quest_id in _quests.get_active_ids():
		var quest := campaign.find_quest(quest_id)
		# A lista é feita antes, para um só evento não concluir também o objetivo seguinte.
		for objective in _quests.get_open_objectives(quest):
			if event.matches(objective.done_when):
				_complete_objective(quest, objective.id)
