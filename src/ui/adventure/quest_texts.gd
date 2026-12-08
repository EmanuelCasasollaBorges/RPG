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
		var name := ItemCatalog.find(item.id).name
		parts.append(name if item.count == 1 else "%s (%d)" % [name, item.count])
	return ", ".join(parts)


static func get_rest_name(kind: String) -> String:
	return "Descanso longo" if kind == Hero.LONG_REST else "Descanso curto"


## Quem recuperou o quê, como "Bia +6, Caio +3 de vida".
static func get_rest(rest: Dictionary) -> String:
	var parts: Array[String] = []
	for healed: Dictionary in rest.healed:
		if healed.amount > 0:
			parts.append("%s +%d" % [healed.name, healed.amount])
	if rest.healed.is_empty():
		return "Ninguém precisa dele agora. Fica para depois."
	var food := _count_food(rest)
	var has_power: bool = rest.healed.any(
		func(healed: Dictionary) -> bool: return healed.has_power
	)
	if parts.is_empty():
		if has_power:
			return "Magias e talentos voltaram%s" % food
		return "Todos já estavam inteiros, e o cansaço passou%s" % food
	var power := ". Magias e talentos voltaram" if has_power else ""
	return "%s de vida%s%s" % [", ".join(parts), power, food]


## O que o grupo comeu do que levava, como ". Comeram 2 refeições".
static func _count_food(rest: Dictionary) -> String:
	var meals: int = rest.healed.filter(
		func(healed: Dictionary) -> bool: return not healed.food.is_empty()
	).size()
	if meals == 0:
		return ""
	return ". Gastaram %s" % ("1 refeição" if meals == 1 else "%d refeições" % meals)
