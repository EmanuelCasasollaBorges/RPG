class_name MapObject
extends MapEntity
## Objeto da campanha: porta, baú, placa, livro, alavanca, pista, fogueira ou saída.
##
## Mostra o estado guardado na história e avisa a ela quando alguém o usa. O que acontece
## depois não é decidido aqui. A aparência é uma cena de `looks`, escolhida pela campanha.

## O que se faz com cada tipo, quando a campanha não diz.
const _ACTIONS: Dictionary[String, String] = {
	"door": "Abrir %s",
	"chest": "Abrir %s",
	"sign": "Ler %s",
	"book": "Ler %s",
	"lever": "Acionar %s",
	"clue": "Examinar %s",
	"campfire": "Acender %s",
	"exit": "Seguir para %s",
}
const _TARGETED_COLOR := Color(1.25, 1.22, 1.12)

var _definition: Dictionary
var _story: Story
var _look: ObjectLook

@onready var _interactable: Interactable = $Interactable
@onready var _reach: CollisionShape2D = $Interactable/CollisionShape2D
@onready var _threshold: Area2D = $Threshold
@onready var _threshold_shape: CollisionShape2D = $Threshold/CollisionShape2D
@onready var _padlock: Sprite2D = $Padlock


func setup(definition: Dictionary, story: Story) -> void:
	_definition = definition
	_story = story


func _ready() -> void:
	_look = (load(Campaign.get_look_path(_definition)) as PackedScene).instantiate()
	add_child(_look)
	_look.show_state(_story.get_object_state(_definition.id), false)
	_interactable.position = _look.reach_center
	_reach.shape = CircleShape2D.new()
	_reach.shape.radius = _look.reach
	_threshold.position = _look.reach_center
	_threshold_shape.shape = _reach.shape
	_threshold.monitoring = _look.is_walk_in
	_threshold.body_entered.connect(_on_threshold_entered)
	_padlock.position.y = -_look.height - 12.0
	_interactable.interacted.connect(_on_interacted)
	_interactable.targeted_changed.connect(_on_targeted_changed)
	GameEvents.published.connect(_on_event_published)
	_refresh()


func get_id() -> String:
	return _definition.id


func get_title() -> String:
	return _definition.name


## Onde fica quem o usa.
func get_reach_point() -> Vector2:
	return _interactable.global_position


## Atualiza o que depende da história: se dá para usar, para quê e se está trancado.
func _refresh() -> void:
	if is_leaving:
		return
	_interactable.is_enabled = not _look.is_walk_in and _story.can_use_object(_definition.id)
	_interactable.action = _get_action()
	_padlock.visible = _interactable.is_targeted() and _story.is_object_locked(_definition.id)


func _get_action() -> String:
	match [_definition.kind, _story.get_object_state(_definition.id)]:
		["chest", "open"]:
			return "Olhar %s" % _definition.name
		["campfire", "lit"]:
			return "Descansar"
	if _definition.action.is_empty():
		return _ACTIONS[_definition.kind] % _definition.name
	return _definition.action


func _on_threshold_entered(body: Node2D) -> void:
	var character := body as PlayerCharacter
	# Quem só acompanha o grupo não decide sair.
	if character != null and not character.is_frozen and not character.slot.is_absent:
		_use(character.slot)


func _on_interacted(slot: PlayerSlot, _from: Vector2) -> void:
	_use(slot)


func _use(slot: PlayerSlot) -> void:
	# Durante o movimento, um segundo jogador desfaria o que o primeiro acabou de fazer.
	if _look.is_moving():
		return
	if _story.is_object_locked(_definition.id, _story.heroes[slot.index]):
		_look.shake()
		_play("refused")
	_story.use_object(_definition.id, slot.index, _story.heroes[slot.index])


func _on_targeted_changed(is_targeted: bool) -> void:
	_look.modulate = _TARGETED_COLOR if is_targeted else Color.WHITE
	_refresh()


func _on_event_published(event: GameEvent) -> void:
	# Pedidos não mudam a história.
	if event.is_request():
		return
	if event.type == GameEvent.OBJECT_STATE_CHANGED and event.data.object == _definition.id:
		_look.show_state(event.data.state, true)
		# Sem uma condição para abrir, quem abre é um mecanismo, e não uma chave.
		if _definition.locked != null and not _definition.locked["if"].is_empty():
			_play("unlocked" if event.data.state == "open" else "")
		_play(event.data.state)
	_refresh()


func _play(moment: String) -> void:
	AudioManager.play_from(WorldSounds.get_object_set(_definition), moment, global_position)
