class_name Soundscape
extends RefCounted
## O que a aventura quer que se ouça: o lugar, a hora e o clima, mais o que a campanha ou o mestre
## pediram. Só anuncia. Quem escolhe as faixas e toca é o áudio.

var _story: Story
## Pedidos que valem até o grupo mudar de mapa, por tipo.
var _requests: Dictionary[String, String] = {}
## O que já foi anunciado.
var _scene: Dictionary = {}


func _init(story: Story) -> void:
	_story = story


## Pede uma música ou um ambiente no lugar dos da cena. `CampaignSchema.SCENE_SOUND` volta aos dela.
func request(kind: String, id: String, transition: String) -> void:
	if id == CampaignSchema.SCENE_SOUND:
		_requests.erase(kind)
	else:
		_requests[kind] = id
	refresh(transition)


## Os pedidos eram do mapa que ficou para trás.
func clear_requests() -> void:
	_requests.clear()


## Anuncia a cena, se algo mudou desde a última vez.
func refresh(transition := "smooth") -> void:
	var scene := describe()
	if scene.is_empty() or scene == _scene:
		return
	_scene = scene
	GameEvents.publish(
		GameEvent.SOUNDSCAPE_CHANGED, scene.merged({"transition": transition})
	)


## Cena de agora. `music` e `ambience` são vazios quando a campanha não escolheu nada. Antes da
## primeira chegada, retorna vazio.
func describe() -> Dictionary:
	if _story.setting.is_empty():
		return {}
	var map: Dictionary = _story.campaign.maps[_story.current_map]
	var scene := {
		"setting": _story.setting, "place": _story.setting, "mood": _story.mood,
		"period": _story.clock.get_period(),
	}
	if _story.setting == CampaignSchema.CAMP_SETTING:
		for kind in CampaignSchema.SOUND_KINDS:
			scene[kind] = _find_written(_story.resting.get_place().get("sounds", []), kind)
		return scene
	for kind in CampaignSchema.SOUND_KINDS:
		scene[kind] = _requests.get(kind, _find_written(map.sounds, kind))
	if _story.setting == CampaignSchema.BATTLE_SETTING:
		# Durante a luta o lugar continua o mesmo.
		scene.place = map.setting
		scene.music = ""
		var encounter_id := _story.get_current_encounter()
		if not encounter_id.is_empty():
			scene.music = _story.campaign.encounters[encounter_id].music
	return scene


func to_dict() -> Dictionary:
	return _requests.duplicate()


func load_dict(data: Dictionary) -> void:
	_requests.assign(data)


## O da primeira opção que vale agora e fala desse tipo.
func _find_written(options: Array, kind: String) -> String:
	for option: Dictionary in options:
		if not option[kind].is_empty() and _story.is_met(option["if"]):
			return option[kind]
	return ""
