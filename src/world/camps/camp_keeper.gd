class_name CampKeeper
extends Node2D
## Monta e desmonta o cenário do acampamento, com os heróis como estão na história.

var _story: Story
## `null`, se o grupo não estiver acampado.
var _site: CampSite


func setup(story: Story) -> void:
	_story = story
	GameEvents.published.connect(_on_event_published)


func is_open() -> bool:
	return _site != null


func open(camp_id: String) -> CampSite:
	var path := Campaign.get_camp_scene_path(_story.campaign.camps[camp_id].scene)
	_site = (load(path) as PackedScene).instantiate()
	_site.setup(_story.heroes.keys())
	add_child(_site)
	for player in _story.heroes:
		_site.seat(player, _story.heroes[player])
	return _site


func close() -> void:
	remove_child(_site)
	_site.queue_free()
	_site = null


func _on_event_published(event: GameEvent) -> void:
	if event.type == GameEvent.EQUIPMENT_CHANGED and is_open():
		_site.seat(event.data.player, _story.heroes[event.data.player])
