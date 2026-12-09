class_name SaveChecker
extends RefCounted
## Compara uma aventura gravada com a campanha instalada.
##
## A campanha pode ter mudado depois do salvamento. Se tudo o que foi gravado ainda existir, a aventura
## continua. Se algo sumiu, ela não abre, e o arquivo fica como está.

var _campaign: Campaign
var _problems: Array[String] = []


## O que impede a aventura de continuar nesta campanha, ou uma lista vazia.
static func find_problems(adventure: SavedAdventure, campaign: Campaign) -> Array[String]:
	if adventure.campaign_id != campaign.id or adventure.state.story.campaign != campaign.id:
		return ["A aventura é da campanha \"%s\"." % adventure.campaign_name]
	var checker := SaveChecker.new()
	checker._campaign = campaign
	checker._check(adventure.state)
	return checker._problems


func _check(state: Dictionary) -> void:
	var story: Dictionary = state.story
	_check_place(story.map, state.party.entry)
	_check_quests(story)
	for object_id: String in (
		story.objects.states.keys() + story.objects.used.keys() + story.objects.unlocked.keys()
	):
		_require(not _campaign.find_object(object_id).is_empty(), "o objeto", object_id)
	for object_id: String in story.objects.states:
		var object := _campaign.find_object(object_id)
		if not object.is_empty():
			var known: Array = CampaignSchema.OBJECT_STATES[object.kind]
			var state_name: String = story.objects.states[object_id]
			_require(state_name in known, "o estado de '%s'" % object_id, state_name)
	for encounter_id: String in story.encounters:
		_require(_campaign.encounters.has(encounter_id), "o encontro", encounter_id)
	for check_id: String in story.checks.states.keys() + story.checks.attempts.keys():
		_require(_campaign.checks.has(check_id), "o teste", check_id)
	for entry: Dictionary in story.checks.history:
		_require(_campaign.checks.has(entry.check), "o teste", entry.check)
	for narration_id: String in story.told:
		_require(_campaign.narrations.has(narration_id), "a narração", narration_id)
	if not story.ending.is_empty():
		_require(_campaign.narrations.has(story.ending), "o fim", story.ending)
	for shop_id: String in story.market:
		_require(_campaign.shops.has(shop_id), "a loja", shop_id)
		for item_id: String in story.market[shop_id].counts:
			_check_item(item_id)
	for stack: Dictionary in story.goods.stash.stacks:
		_check_item(stack.item)
	for player: String in story.heroes:
		_check_hero(story.heroes[player])


func _check_place(map: String, entry: String) -> void:
	_require(_campaign.maps.has(map), "o mapa", map)
	if _campaign.maps.has(map) and not entry.is_empty():
		var nodes := Campaign.list_scene_nodes(_campaign.maps[map].scene)
		_require(nodes.has("./Entries/%s" % entry), "a entrada de '%s'" % map, entry)


func _check_quests(story: Dictionary) -> void:
	for quest_id: String in story.quests.states.keys() + story.announced_quests.keys():
		_require(_campaign.find_quest(quest_id) != null, "a missão", quest_id)
	for key: String in story.quests.done.keys() + story.quests.revealed.keys():
		var parts := key.split("/")
		var quest := _campaign.find_quest(parts[0])
		var is_known := parts.size() == 2 and quest != null and quest.objectives.any(
			func(objective: Dictionary) -> bool: return objective.id == parts[1]
		)
		_require(is_known, "o objetivo", key)


func _check_hero(hero: Dictionary) -> void:
	for stack: Dictionary in hero.equipment.values() + hero.pack.stacks:
		_check_item(stack.item)
	var magic: Dictionary = hero.magic
	var spells: Array = magic.cantrips + magic.book + magic.prepared
	for spell_id: String in [magic.race_cantrip, magic.concentration.get("spell", "")]:
		if not spell_id.is_empty():
			spells.append(spell_id)
	for spell_id: String in spells:
		_require(SpellCatalog.find(spell_id) != null, "a magia", spell_id)
	for talent_id: String in hero.growth.talents + hero.talent_uses.keys():
		_require(
			TalentCatalog.find(hero.sheet["class"], talent_id) != null, "o talento", talent_id
		)


## Um item pode ser do jogo ou da campanha.
func _check_item(item_id: String) -> void:
	var is_known := _campaign.items.has(item_id) or ItemCatalog.find_common(item_id) != null
	_require(is_known, "o item", item_id)


func _require(is_known: bool, what: String, id: String) -> void:
	var problem := "Não existe mais %s '%s'." % [what, id]
	if not is_known and problem not in _problems:
		_problems.append(problem)
