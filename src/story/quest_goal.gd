class_name QuestGoal
## Regras das metas, que concluem objetivos sem a campanha precisar conhecer os eventos.
##
## Metas de conversa esperam uma conversa nova. As outras olham como a história está: se o baú já
## foi aberto quando o objetivo aparece, ele é concluído na hora.

const _TALKING_GOALS: Array[String] = ["talk", "return"]


## Verdadeiro se a meta do objetivo já foi alcançada.
static func is_reached(objective: Dictionary, story: Story) -> bool:
	if objective.goal.is_empty():
		return false
	var kind: String = objective.goal.keys()[0]
	var target: String = objective.goal[kind]
	match kind:
		"visit":
			return story.current_map == target
		"reach":
			return story.has_reached(target)
		"find":
			return story.has_received(target)
		"decide":
			return not story.get_decision(target).is_empty()
		"overcome":
			return story.is_encounter(target, "over")
		"investigate", "open", "activate":
			var object := story.campaign.find_object(target)
			return story.get_object_state(target) == CampaignSchema.OBJECT_STATES[object.kind][1]
	return false


## Verdadeiro se o objetivo pede uma conversa com o NPC.
static func is_about_talking(objective: Dictionary, npc_id: String) -> bool:
	return _TALKING_GOALS.any(
		func(kind: String) -> bool: return objective.goal.get(kind) == npc_id
	)
