class_name Story
extends Node
## Estado narrativo da partida: marcas, missões e diário do grupo.
##
## Nasce e termina com a aventura. Só muda por `apply` ou por eventos que concluem
## objetivos, e publica cada mudança. O conteúdo vem sempre da campanha.

var campaign: Campaign

var _flags: Dictionary[String, bool] = {}
var _quests := QuestLog.new()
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


## Verdadeiro se todas as condições forem verdade. `sheet` é o personagem de quem age; sem
## ninguém agindo, condições sobre raça, classe ou atributo são falsas.
func is_met(conditions: Array, sheet: CharacterSheet = null) -> bool:
	return conditions.all(_is_true.bind(sheet))


## Executa os efeitos, em ordem.
func apply(effects: Array) -> void:
	for effect: Dictionary in effects:
		_apply_effect(effect)


func _is_true(condition: Dictionary, sheet: CharacterSheet) -> bool:
	if condition.has("flag"):
		return has_flag(condition.flag) == condition["is"]
	if condition.has("quest"):
		return get_quest_state(condition.quest) == condition["is"]
	if condition.has("objective"):
		return is_objective_done(condition.of, condition.objective) == condition["is"]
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
