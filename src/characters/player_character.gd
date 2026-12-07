class_name PlayerCharacter
extends CharacterBody2D
## Presença de um jogador no mapa, movida conforme a sua vaga.

## Velocidade máxima, em pixels por segundo.
@export var speed := 140.0

var slot: PlayerSlot
## Ajuste opcional do deslocamento, definido por quem criou o personagem.
## Recebe `(personagem, deslocamento)` e retorna o deslocamento permitido.
var motion_limiter: Callable
## Parado por uma janela aberta, por exemplo: não anda nem interage.
var is_frozen := false:
	set(value):
		is_frozen = value
		interactor.is_active = not value

@onready var interactor: Interactor = $Interactor

@onready var _visual: CharacterVisual = $CharacterVisual
@onready var _ring: Sprite2D = $Ring
@onready var _name_label: Label = $NameLabel


func _ready() -> void:
	_visual.display(slot.sheet)
	_ring.modulate = slot.get_color()
	_name_label.text = slot.sheet.character_name
	_name_label.modulate = slot.get_color()
	interactor.slot = slot
	interactor.target_used.connect(_face_target)


func _physics_process(delta: float) -> void:
	var direction := Vector2.ZERO if is_frozen else slot.get_move_vector()
	_visual.face_toward(direction)
	_visual.pace = direction.length()
	if direction != Vector2.ZERO:
		interactor.direction = direction.normalized()

	var motion := direction * speed * delta
	if motion_limiter.is_valid():
		motion = motion_limiter.call(self, motion)
	velocity = motion / delta
	move_and_slide()


func _face_target() -> void:
	_visual.face_toward(interactor.target.global_position - global_position)
