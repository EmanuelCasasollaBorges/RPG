class_name DayKeeper
extends Node
## Faz o tempo passar enquanto o grupo explora e leva a hora para a luz do mapa.
##
## Só em campanhas com `clock`. Nas outras, cada mapa fica com a luz da cena.

## Ficou escuro ou clareou.
signal darkness_changed

const _SECONDS_PER_MINUTE := 60.0

var _story: Story
## Retorna se o grupo está livre para andar. O tempo para em janelas, lutas e viagens.
var _is_exploring: Callable
var _map: GameMap
## Parte do próximo minuto que já passou.
var _rest := 0.0


func setup(story: Story, is_exploring: Callable) -> void:
	_story = story
	_is_exploring = is_exploring
	GameEvents.published.connect(_on_event_published)


func open(map: GameMap) -> void:
	_map = map
	if _has_clock():
		_map.follow_time(_story.clock.get_time_of_day())


func _process(delta: float) -> void:
	if _map == null or not _has_clock() or not _is_exploring.call():
		return
	_rest += delta * _story.campaign.clock.pace / _SECONDS_PER_MINUTE
	if _rest >= 1.0:
		var minutes := int(_rest)
		_rest -= minutes
		_story.pass_time(minutes)
		_refresh()


func _refresh() -> void:
	if not is_instance_valid(_map) or not _has_clock():
		return
	var was_dark := _map.is_dark()
	_map.follow_time(_story.clock.get_time_of_day())
	if _map.is_dark() != was_dark:
		darkness_changed.emit()


func _has_clock() -> bool:
	return _story.campaign.clock != null


## Um descanso ou a volta a um momento anterior também mudam a hora.
func _on_event_published(event: GameEvent) -> void:
	if event.type in [
		GameEvent.PERIOD_CHANGED, GameEvent.HEROES_RESTED, GameEvent.CHECKPOINT_RESTORED
	]:
		_refresh()
