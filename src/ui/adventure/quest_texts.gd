class_name QuestTexts
## Textos das interfaces sobre missões e recompensas. O conteúdo vem sempre da campanha.

const _STATES: Dictionary[String, String] = {
	QuestLog.ACTIVE: "Em andamento",
	QuestLog.COMPLETED: "Concluída",
	QuestLog.FAILED: "Fracassada",
}


static func get_state_name(state: String) -> String:
	return _STATES.get(state, "")


static func get_kind_name(quest: Quest) -> String:
	return "Missão principal" if quest.is_main else "Missão secundária"


static func get_objective(objective: Dictionary) -> String:
	return "%s (opcional)" % objective.text if objective.optional else objective.text


## O que há em uma recompensa, como "A gratidão da vila, 10 de ouro, 2 Maçãs".
static func get_reward(reward: Dictionary) -> String:
	var parts: Array[String] = []
	if not reward.text.is_empty():
		parts.append(reward.text.trim_suffix("."))
	if reward.gold > 0:
		parts.append("%d de ouro" % reward.gold)
	if reward.experience > 0:
		parts.append("%d de experiência" % reward.experience)
	for item: Dictionary in reward.items:
		parts.append(item.name if item.count == 1 else "%s (%d)" % [item.name, item.count])
	return ", ".join(parts)
