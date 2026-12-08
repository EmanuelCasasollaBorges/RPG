class_name WorldSounds
extends Node
## O que se ouve do mapa: passos, portas, baús, itens e viagens. Também diz ao áudio de onde o grupo
## ouve: o centro da tela, que é de todos.
##
## Só toca o que já aconteceu. Os sons de cada coisa estão nas famílias de `data/audio/sets`.

const _ITEM_MOMENT := "use"
const _WEAR_MOMENT := "wear"

var _story: Story
var _camera: PartyCamera
var _map: GameMap
## Saída que o grupo escolheu, ou vazio.
var _exit: Dictionary = {}


func setup(story: Story, party: Party, camera: PartyCamera, creatures: Node2D) -> void:
	_story = story
	_camera = camera
	for character in party.get_characters():
		character.visual.stepped.connect(_on_stepped.bind(character, ""))
	creatures.child_entered_tree.connect(_on_group_added)
	GameEvents.published.connect(_on_event_published)


func _exit_tree() -> void:
	AudioManager.leave_world()


func _process(_delta: float) -> void:
	if _camera != null:
		AudioManager.listen_from(_camera.get_screen_center_position())


func open(map: GameMap) -> void:
	_map = map


## O grupo deixa o mapa.
func depart() -> void:
	if _is_through_door():
		_play_here(get_object_set(_exit), "open")
	else:
		AudioManager.play("path")


## O grupo chega ao outro lado.
func arrive() -> void:
	if _is_through_door():
		_play_here(get_object_set(_exit), "closed")
	_exit = {}


## Família de sons de um objeto da campanha: a da aparência dele ou, se não houver, a do tipo.
static func get_object_set(definition: Dictionary) -> String:
	var own := "object_%s_%s" % [definition.kind, definition.look]
	return own if AudioLibrary.has_set(own) else "object_%s" % definition.kind


## Família de sons de um item.
static func get_item_set(item: Item) -> String:
	if not item.armor.is_empty():
		return "armor_%s" % item.armor.category
	return "item_%s" % item.category


static func play_item(item_id: String, moment: String) -> void:
	var item := ItemCatalog.find(item_id)
	if item != null:
		AudioManager.play(AudioLibrary.find_in_set(get_item_set(item), moment))


func _is_through_door() -> bool:
	return _exit.get("kind") == "door"


func _play_here(set_id: String, moment: String) -> void:
	AudioManager.play(AudioLibrary.find_in_set(set_id, moment))


func _on_group_added(group: Node) -> void:
	group.child_entered_tree.connect(func(child: Node) -> void:
		var body := child as CreatureBody
		if body != null and not body.visual.stepped.is_connected(_on_stepped):
			body.visual.stepped.connect(_on_stepped.bind(body, body.get_creature().sounds))
	)


## `set_id` é a família de quem tem passos próprios, como os ossos de um esqueleto.
func _on_stepped(body: Node2D, set_id: String) -> void:
	if _map == null:
		return
	var step := AudioLibrary.find_in_set(set_id, "step")
	if step.is_empty():
		step = AudioLibrary.find_in_set(
			"surface_%s" % _map.get_surface(body.global_position), "step"
		)
	AudioManager.play_at(step, body.global_position)


func _on_event_published(event: GameEvent) -> void:
	match event.type:
		GameEvent.EXIT_REQUESTED:
			_exit = _story.campaign.find_object(event.data.object)
		GameEvent.ITEM_USED:
			play_item(event.data.item, _ITEM_MOMENT)
		GameEvent.EQUIPMENT_CHANGED:
			play_item(event.data.item, _WEAR_MOMENT)
		GameEvent.READING_REQUESTED:
			_play_here("object_%s" % event.data.kind, "reading")
		GameEvent.REWARD_GRANTED:
			if event.data.gold > 0:
				AudioManager.play("coins")
			if not event.data.items.is_empty():
				AudioManager.play("item")
