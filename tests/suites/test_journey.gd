extends TestSuite
## Orientação das missões, "Nossa Jornada", recapitulação, confirmação compartilhada e vozes de
## A Mina Perdida.

const _PACK := "res://campaigns/original_mine"

var _story: Story


func test_guide_points_to_the_place_and_the_exit() -> void:
	_open()
	_story.apply([{"start_quest": "q01"}])
	check(_story.guide.get_tracked_quest() == "q01", "acompanha a principal")
	var objective: Dictionary = _story.guide.list_objectives()[0]
	check(_story.guide.find_map(objective) == "m01", "a marca fica na praça")
	_story.current_map = "m03"
	var door := _story.guide.find_exit("m01")
	check(not door.is_empty(), "há uma saída para a praça")
	var way := _story.guide.describe_way(objective)
	check(way.begins_with("Onde: Vilar das Eiras") and way.contains("saída"), way)
	check(_story.guide.find_mark(objective).is_empty(), "nada a marcar longe do objetivo")
	_story.current_map = "m01"
	check(_story.guide.find_mark(objective).get("id", "") == "o01", "marca o objeto do objetivo")
	check(_story.guide.describe_way(objective).begins_with("Aqui"), "já chegaram")
	var help := Journey.list_help_parts(_story)
	check(help[0] == objective.text, "o mestre lembra o objetivo")
	check(help[1] == _story.campaign.recaps.texts.here, "e diz que é aqui")
	_close()


func test_recap_tells_only_what_happened() -> void:
	_open()
	var texts: Dictionary = _story.campaign.recaps.texts
	_story.apply([{"start_quest": "q01"}])
	var parts := Journey.list_recap_parts(_story)
	check(parts[0] == texts.start, "a jornada mal começou")
	check(parts.has(_story.campaign.find_quest("q01").description), "o que vem agora")
	_finish_q01()
	check(_story.get_quest_state("q01") == QuestLog.COMPLETED, "q01 concluída")
	_story.apply([{"decide": "d03", "as": "b"}])
	parts = Journey.list_recap_parts(_story)
	check(parts[0] == texts.intro, "começa pelo começo")
	check(parts.has(_story.campaign.chapters[0].recap), "o capítulo vivido")
	check(not parts.has(_story.campaign.find_quest("q02").recap), "nada do que não aconteceu")
	check(parts.has(_story.campaign.recaps.decisions.d03.b), "lembra a escolha")
	check(not parts.has(_story.campaign.recaps.decisions.d03.a), "só a escolha feita")
	var lines := Journey.list_lines(_story)
	var text := "\n".join(lines.map(func(line: Array) -> String: return line[0]))
	check(text.contains("O que vivemos") and text.contains("Próximo objetivo"), "seções")
	check(text.contains(_story.campaign.find_quest("q01").recap), "a missão concluída no diário")
	check(not text.contains(_story.campaign.find_quest("s34").recap), "sem futuro")
	_close()


func test_tracked_quest_and_people_met_are_saved() -> void:
	_open()
	_story.apply([{"start_quest": "q01"}, {"start_quest": "s01"}])
	_story.track_quest("s01")
	check(_story.guide.get_tracked_quest() == "s01", "o grupo escolhe a missão")
	GameEvents.publish(GameEvent.DIALOGUE_STARTED, {"dialogue": "n08", "npc": "n08", "player": 0})
	GameEvents.publish(GameEvent.DIALOGUE_ENDED, {"dialogue": "n08", "npc": "n08", "player": 0})
	var saved := _story.save()
	var other := Story.new()
	other.campaign = _story.campaign
	other.heroes = _story.heroes
	add_child(other)
	other.restore(saved)
	check(other.tracked_quest == "s01", "continua acompanhada")
	check(other.get_met_npcs() == ["n08"], "lembra quem conheceu")
	saved.erase("met")
	saved.erase("tracked")
	other.restore(saved)
	check(other.tracked_quest.is_empty(), "salvamento antigo: volta à principal")
	check(other.guide.get_tracked_quest() == "q01", "a principal mais recente")
	other.free()
	_close()


func test_every_new_text_has_a_voice() -> void:
	var campaign := CampaignLoader.new().load_from(_PACK)
	var index: Dictionary = JSON.parse_string(
		FileAccess.get_file_as_string(_PACK.path_join("voice/pt_BR/index.json"))
	)
	var texts: Array[String] = []
	for npc_id: String in campaign.npcs:
		for node: Dictionary in campaign.find_dialogue(campaign.npcs[npc_id].dialogue).list_nodes():
			texts.append(node.text)
	for quest_id in campaign.get_quest_ids():
		var quest := campaign.find_quest(quest_id)
		texts.append_array([quest.description, quest.recap])
		for objective: Dictionary in quest.objectives:
			texts.append(objective.text)
	for chapter: Dictionary in campaign.chapters:
		texts.append(chapter.recap)
	for choices: Dictionary in campaign.recaps.decisions.values():
		texts.append_array(choices.values())
	texts.append_array(campaign.recaps.texts.values())
	for map_id: String in campaign.maps:
		texts.append(QuestGuide.speak_map(campaign, map_id))
	var missing: Array[String] = []
	for text in texts:
		if not text.is_empty() and not index.lines.has(VoiceBook.get_key(text)):
			missing.append(text.left(40))
	check(missing.is_empty(), "sem voz: %s" % ", ".join(missing.slice(0, 5)))
	var book := VoiceBook.new(_PACK, NarrationSchema.DEFAULT_LANGUAGE)
	for text in texts.slice(0, 12):
		var speech := book.open(text)
		check(speech != null and speech.has_voice(), "toca: %s" % text.left(40))


func test_important_conversation_waits_for_everyone() -> void:
	var long_text := " ".join(range(30).map(func(number: int) -> String: return "palavra%d." % number))
	var world := await open_fixture([InputDevice.KEYBOARD, 1], func(files: Dictionary) -> void:
		files["dialogues/ana.json"].nodes[0].text = long_text
	)
	DialogueBox.shares_pages = true
	var npc: Npc = world.get_node("Entities").get_child(0)
	get_characters(world)[0].global_position = npc.global_position + Vector2.DOWN * 28.0
	await wait_physics(4)
	await confirm(InputDevice.KEYBOARD)
	var box: DialogueBox = world.get_node("AdventureUi/DialogueBox")
	check(box.visible, "a conversa abriu")
	await wait_frames(30)
	var page_label: Label = box.get_node("%PageLabel")
	check(page_label.text.begins_with("Página 1"), "primeira página")
	await confirm(InputDevice.KEYBOARD)
	await wait_frames(2)
	check(page_label.text.begins_with("Página 1"), "espera quem ainda lê")
	check(box.get_node("%HintLabel").text.contains("J2"), box.get_node("%HintLabel").text)
	await confirm(1)
	await wait_frames(2)
	check(page_label.text.begins_with("Página 2"), "todos leram: vira")
	DialogueBox.shares_pages = false


func _finish_q01() -> void:
	for object_id: String in ["o01", "o02", "o03"]:
		var object := _story.campaign.find_object(object_id)
		_story.apply([{"set_object": object_id, "to": CampaignSchema.OBJECT_STATES[object.kind][1]}])
		GameEvents.publish(GameEvent.FLAG_CHANGED, {"flag": "test_step", "value": true})


func _open() -> void:
	_story = Story.new()
	_story.campaign = CampaignLoader.new().load_from(_PACK)
	var sheet := create_sheet("Teste")
	sheet.id = "0"
	_story.heroes[0] = sheet
	add_child(_story)


func _close() -> void:
	_story.free()
