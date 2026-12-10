class_name TipTriggers
## Que dicas cada acontecimento pede. Só lê: quem decide quem as vê é o `Tutorial`.
##
## Cada dica é pedida na primeira vez em que a mecânica dela aparece, e de novo nas seguintes, até
## aparecer na tela. A tela é uma só: quem estiver jogando vê a dica, seja qual for a vez.


## As dicas, na ordem em que devem aparecer.
static func list(event: GameEvent, story: Story) -> Array[String]:
	var data := event.data
	match event.type:
		GameEvent.ADVENTURE_STARTED:
			return ["controls", "your_hero"]
		GameEvent.ADVENTURE_RESUMED:
			return ["controls"]
		GameEvent.DIALOGUE_STARTED:
			var dialogue := story.campaign.find_dialogue(data.npc)
			return _list_dialogue(dialogue.list_nodes() if dialogue != null else [])
		GameEvent.QUEST_STARTED:
			return ["journal", "quest_guide"]
		GameEvent.QUEST_COMPLETED:
			return ["journey"]
		GameEvent.REWARD_GRANTED:
			return ["inventory"]
		GameEvent.REST_ADVISED:
			return ["rests"]
		GameEvent.EXIT_REQUESTED:
			return ["region_map"]
		GameEvent.CHECK_REQUESTED:
			return _list_check(story.campaign.checks.get(data.check, {}))
		GameEvent.CHECK_RESOLVED:
			return _list_check_result(data, story)
		GameEvent.BATTLE_STARTED:
			return ["battle_controls", "initiative"]
		GameEvent.BATTLE_TURN_STARTED:
			if data.player >= 0:
				return ["turn"]
		GameEvent.BATTLE_MOMENT:
			return _list_battle(data)
		GameEvent.SPELL_CAST:
			return _list_spell(data.spell)
		GameEvent.INVENTORY_REQUESTED:
			return ["inventory"]
		GameEvent.EQUIPMENT_CHANGED:
			return ["equipment"]
		GameEvent.ITEM_GIVEN:
			return ["trade"]
		GameEvent.ITEM_USED:
			if _is_potion(data.item):
				return ["potions"]
		GameEvent.REST_STARTED, GameEvent.CAMP_STARTED:
			return ["rests"]
		GameEvent.LEVEL_GAINED:
			return ["leveling"]
		GameEvent.JOURNAL_REQUESTED:
			return ["journal"]
		GameEvent.REGION_MAP_REQUESTED:
			return ["region_map"]
		GameEvent.QUEST_COMPLETED:
			return ["saving"]
	return []


## A conversa explica, antes de pedir, os testes e a votação que ela mesma vai trazer.
static func _list_dialogue(nodes: Array[Dictionary]) -> Array[String]:
	var tips: Array[String] = ["dialogue"]
	for node in nodes:
		if node.get("group_vote", false) and "group_vote" not in tips:
			tips.append("group_vote")
		for option: Dictionary in node.get("options", []):
			if option.get("check") != null and "ability_checks" not in tips:
				tips.append("ability_checks")
	return tips


static func _list_check(check: Dictionary) -> Array[String]:
	var tips: Array[String] = ["ability_checks"]
	if check.get("kind", "") == "save":
		tips.append("saving_throws")
	elif not check.get("skill", "").is_empty():
		tips.append_array(["skills", "proficiency"])
	if check.get("who", "") == "group":
		tips.append("group_checks")
	return tips


## A dificuldade só é explicada quando aparece.
static func _list_check_result(data: Dictionary, story: Story) -> Array[String]:
	var tips: Array[String] = ["reading_rolls"]
	if story.campaign.shows_difficulty(data.check):
		tips.append("difficulty")
	for result: Dictionary in data.results:
		if result.get("stance", D20Test.Stance.NORMAL) != D20Test.Stance.NORMAL:
			tips.append("advantage")
			break
	return tips


static func _list_battle(data: Dictionary) -> Array[String]:
	var is_hero: bool = data.player >= 0
	match data.what:
		"attacked":
			var tips: Array[String] = []
			if is_hero:
				tips.append("attack_roll")
			if data.target_player >= 0:
				tips.append("armor_class")
			if data.detail == "critical":
				tips.append("critical")
			elif data.detail == "cover":
				tips.append("cover")
			return tips
		"damaged" when is_hero:
			return ["hit_points"]
		"fell" when is_hero:
			return ["death_saves"]
		"reaction_offered":
			return ["reactions"]
		"acted" when is_hero and data.detail == "hide":
			return ["stealth"]
		"cast" when is_hero:
			return _list_spell(data.detail)
		"item_used" when is_hero and _is_potion(data.detail):
			return ["potions"]
	return []


static func _list_spell(spell_id: String) -> Array[String]:
	var spell := SpellCatalog.find(spell_id)
	if spell != null and spell.needs_concentration:
		return ["spells", "concentration"]
	return ["spells"]


static func _is_potion(item_id: String) -> bool:
	var item := ItemCatalog.find(item_id)
	return item != null and item.category == "potion"
