class_name PlayerCharacter
extends CharacterBody2D
## Presença de um jogador no mapa, movida conforme a sua vaga.

const _ABSENT_ALPHA := 0.35

## Velocidade máxima, em pixels por segundo.
@export var speed := 140.0

var slot: PlayerSlot
## Ajuste opcional do deslocamento, definido por quem criou o personagem.
## Recebe `(personagem, deslocamento)` e retorna o deslocamento permitido.
var motion_limiter: Callable
## Conduz o personagem enquanto o jogador dele não vem. Recebe `(personagem, tempo)` e retorna a direção.
var guide: Callable
## Parado por uma janela aberta, por exemplo: não anda nem interage.
var is_frozen := false:
	set(value):
		is_frozen = value
		interactor.is_active = not value

## Em uma luta: quem o move é o combate, e a barra de vida toma o lugar do nome.
var is_in_battle := false:
	set(value):
		is_in_battle = value
		set_physics_process(not value)
		_name_label.visible = not value
		visual.pace = 0.0

@onready var interactor: Interactor = $Interactor
@onready var visual: CharacterVisual = $CharacterVisual

@onready var _ring: Sprite2D = $Ring
@onready var _name_label: Label = $NameLabel


func _ready() -> void:
	visual.display(slot.sheet)
	_ring.modulate = slot.get_color()
	_name_label.text = slot.sheet.character_name
	_name_label.modulate = slot.get_color()
	interactor.slot = slot
	interactor.target_used.connect(_face_target)
	PlayerRoster.slots_changed.connect(_refresh_ring)
	_refresh_ring()


func _physics_process(delta: float) -> void:
	var direction := _get_direction(delta)
	visual.face_toward(direction)
	visual.pace = minf(direction.length(), 1.0)
	if direction != Vector2.ZERO:
		interactor.direction = direction.normalized()

	var motion := direction * speed * delta
	if motion_limiter.is_valid() and not slot.is_absent:
		motion = motion_limiter.call(self, motion)
	velocity = motion / delta
	move_and_slide()


func _get_direction(delta: float) -> Vector2:
	if is_frozen:
		return Vector2.ZERO
	if slot.is_absent:
		return guide.call(self, delta) if guide.is_valid() else Vector2.ZERO
	return slot.get_move_vector()


## O anel mais apagado mostra quem só acompanha o grupo.
func _refresh_ring() -> void:
	_ring.modulate.a = _ABSENT_ALPHA if slot.is_absent else 1.0


func _face_target() -> void:
	visual.face_toward(interactor.target.global_position - global_position)
