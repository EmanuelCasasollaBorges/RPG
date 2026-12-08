class_name MapRegion
extends MapEntity
## Área invisível do mapa. Avisa quando o grupo chega a ela.

## Enquanto verdadeiro, quem aparece dentro da área já estava nela, e ninguém é avisado.
var is_quiet := false

var _definition: Dictionary
var _map_id: String
## Quantos personagens estão dentro. Só a chegada do primeiro conta.
var _count := 0
## Alguém chegou no meio de uma luta, e ninguém foi avisado ainda.
var _is_waiting := false
var _last_player := 0

@onready var _area: Area2D = $Area
@onready var _shape: CollisionShape2D = $Area/CollisionShape2D


func setup(definition: Dictionary, story: Story) -> void:
	_definition = definition
	_map_id = story.campaign.get_object_map(definition.id)


func _ready() -> void:
	_shape.shape = CircleShape2D.new()
	_shape.shape.radius = _definition.radius
	_area.body_entered.connect(_on_body_entered)
	_area.body_exited.connect(_on_body_exited)


func _on_body_entered(body: Node2D) -> void:
	var character := body as PlayerCharacter
	if character == null:
		return
	_count += 1
	if _count == 1:
		_last_player = character.slot.index
		_is_waiting = character.is_in_battle
		if not _is_waiting and not is_quiet:
			_announce()


## Avisa da chegada que ficou para depois da luta, se alguém continuar aqui.
func announce_late() -> void:
	if _is_waiting and _count > 0:
		_announce()
	_is_waiting = false


func _announce() -> void:
	GameEvents.publish(GameEvent.REGION_ENTERED, {
		"region": _definition.id, "map": _map_id, "player": _last_player
	})


func _on_body_exited(body: Node2D) -> void:
	if body is PlayerCharacter:
		_count -= 1
