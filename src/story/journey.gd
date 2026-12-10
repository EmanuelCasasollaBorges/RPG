class_name Journey
## "Nossa Jornada": o que o grupo já viveu, contado só com o progresso real da partida.
##
## Cada parte é um texto da campanha, com voz própria; nada que ainda não aconteceu entra. A ajuda do
## mestre diz o objetivo e o lugar, nunca a solução.

## Missões concluídas do capítulo atual lembradas na recapitulação, e decisões.
const MAX_RECENT_QUESTS := 4
const MAX_RECENT_DECISIONS := 3


## Partes da recapitulação: os capítulos já vividos, as últimas missões, as escolhas e o que vem agora.
static func list_recap_parts(story: Story) -> Array[String]:
	var texts: Dictionary = story.campaign.recaps.texts
	var parts: Array[String] = []
	var chapters: Array = story.campaign.chapters
	var current := chapters.find(story.get_chapter())
	var done := list_done_quests(story)
	var decisions := list_decision_texts(story)
	if done.is_empty() and decisions.is_empty():
		_add(parts, texts.get("start", ""))
	else:
		_add(parts, texts.get("intro", ""))
		for index in current:
			_add(parts, chapters[index].recap)
		var recent: Array[String] = []
		for quest_id in done:
			if quest_id in chapters[current].quests:
				recent.append(story.campaign.find_quest(quest_id).recap)
		for text in recent.slice(-MAX_RECENT_QUESTS):
			_add(parts, text)
		if not decisions.is_empty():
			_add(parts, texts.get("choices", ""))
			for text in decisions.slice(-MAX_RECENT_DECISIONS):
				_add(parts, text)
	var quest_id := story.guide.get_tracked_quest()
	if quest_id.is_empty():
		_add(parts, texts.get("idle", ""))
	else:
		_add(parts, texts.get("now", ""))
		_add(parts, story.campaign.find_quest(quest_id).description)
	return parts


## Partes da ajuda do mestre: o objetivo, onde ele fica e por onde seguir.
static func list_help_parts(story: Story) -> Array[String]:
	var texts: Dictionary = story.campaign.recaps.texts
	var parts: Array[String] = []
	var objectives := story.guide.list_objectives()
	if objectives.is_empty():
		_add(parts, texts.get("idle", ""))
		return parts
	var objective: Dictionary = objectives[0]
	_add(parts, objective.text)
	var map_id := story.guide.find_map(objective)
	if map_id == story.current_map:
		var is_visible := not story.guide.find_mark(objective).is_empty()
		_add(parts, texts.get("here" if is_visible else "investigate", ""))
	elif not map_id.is_empty():
		_add(parts, QuestGuide.speak_map(story.campaign, map_id))
		var door := story.guide.find_exit(map_id)
		if not door.is_empty():
			_add(parts, QuestGuide.speak_exit(story.guide.get_entity_name(door)))
	return parts


## Missões concluídas, na ordem em que começaram.
static func list_done_quests(story: Story) -> Array[String]:
	return story.get_started_quests().filter(func(quest_id: String) -> bool:
		return story.get_quest_state(quest_id) == QuestLog.COMPLETED
	)


## O que cada decisão tomada mudou, na ordem em que foram tomadas.
static func list_decision_texts(story: Story) -> Array[String]:
	var texts: Array[String] = []
	var recaps: Dictionary = story.campaign.recaps.decisions
	var decisions := story.get_decisions()
	for decision: String in decisions:
		var text: String = recaps.get(decision, {}).get(decisions[decision], "")
		_add(texts, text)
	return texts


## Linhas da aba "Nossa Jornada", como pares de texto e estilo.
static func list_lines(story: Story) -> Array[Array]:
	var lines: Array[Array] = []
	var chapter := story.get_chapter()
	lines.append(["Onde estamos", &"InkTitleLabel"])
	lines.append(["%s. %s" % [chapter.name, chapter.description], &"InkLabel"])
	var quest_id := story.guide.get_tracked_quest()
	lines.append(["Próximo objetivo", &"InkTitleLabel"])
	if quest_id.is_empty():
		lines.append([story.campaign.recaps.texts.get("idle", "Nenhuma missão em andamento."), &"InkLabel"])
	else:
		lines.append([story.campaign.find_quest(quest_id).name, &"InkStrongLabel"])
		for objective in story.guide.list_objectives().slice(0, 2):
			lines.append(["• %s" % QuestTexts.get_objective(objective), &"InkLabel"])
			var way := story.guide.describe_way(objective)
			if not way.is_empty():
				lines.append([way, &"InkLabel"])
	var lived: Array[String] = []
	for done_id in list_done_quests(story):
		var recap := story.campaign.find_quest(done_id).recap
		if not recap.is_empty():
			lived.push_front(recap)
	if not lived.is_empty():
		lines.append(["O que vivemos", &"InkTitleLabel"])
		for text in lived:
			lines.append([text, &"InkLabel"])
	var decisions := list_decision_texts(story)
	if not decisions.is_empty():
		lines.append(["Nossas escolhas", &"InkTitleLabel"])
		for text in decisions:
			lines.append([text, &"InkLabel"])
	var names: Array[String] = []
	for npc_id in story.get_met_npcs():
		names.append(story.campaign.npcs[npc_id].name)
	if not names.is_empty():
		lines.append(["Quem conhecemos", &"InkTitleLabel"])
		lines.append([", ".join(names) + ".", &"InkLabel"])
	var found: Array[String] = []
	for object_id in story.get_discoveries():
		found.append(story.campaign.find_object(object_id).get("name", object_id))
	if not found.is_empty():
		lines.append(["Descobertas", &"InkTitleLabel"])
		lines.append([", ".join(found) + ".", &"InkLabel"])
	return lines


static func _add(parts: Array[String], text: String) -> void:
	if not text.is_empty():
		parts.append(text)
