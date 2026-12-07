class_name ObjectLook
extends Node2D
## Aparência de um objeto da campanha, com a origem na base.
##
## A cena pode ter, com estes nomes: `Sprite`, com uma animação para cada estado e, para a
## passagem, uma chamada `to_` mais o estado; `Body`, que bloqueia o caminho; `Lamp`, que
## ilumina; e `Glint`, que chama a atenção para o que ainda não foi usado.

const _SHADOW_SHADER := preload("res://src/characters/cast_shadow.gdshader")
const _SHADOW_COLOR := Color(0.1, 0.12, 0.3, 0.38)
const _SHADOW_SKEW := 0.95
const _SHADOW_LENGTH := 0.5
const _SHAKE_STEP := 0.04

## Distância em que se pode usar o objeto, somada ao alcance do personagem.
@export var reach := 16.0
## Ponto a partir do qual a distância é medida.
@export var reach_center := Vector2.ZERO
## Usado por quem pisa nele, em vez de por um botão.
@export var is_walk_in := false
## Altura do desenho, para o cadeado ficar acima dele.
@export var height := 32.0
@export var casts_shadow := true
## Estados em que dá para passar por cima ou através.
@export var passable_in: Array[String] = []
## Estados em que a luz fica acesa.
@export var lit_in: Array[String] = []
## Estados em que o brilho aparece.
@export var glints_in: Array[String] = []

var _shadow: AnimatedSprite2D
var _shake: Tween

@onready var _sprite := get_node_or_null("Sprite") as AnimatedSprite2D


func _ready() -> void:
	if _sprite == null:
		return
	_sprite.animation_finished.connect(_on_animation_finished)
	if casts_shadow:
		_create_shadow()


## Muda o desenho para o de um estado, com ou sem o movimento da passagem.
func show_state(state: String, is_animated: bool) -> void:
	if _sprite != null:
		var passage := "to_" + state
		var can_move := is_animated and _sprite.sprite_frames.has_animation(passage)
		_play(passage if can_move else state)
	if has_node("Body"):
		for shape in $Body.get_children():
			shape.set_deferred("disabled", state in passable_in)
	if has_node("Lamp"):
		($Lamp as Lamp).visible = state in lit_in
	if has_node("Glint"):
		($Glint as CPUParticles2D).emitting = state in glints_in


## Verdadeiro durante a passagem de um estado a outro.
func is_moving() -> bool:
	return _sprite != null and _sprite.is_playing() and _sprite.animation.begins_with("to_")


## Treme, como algo que alguém tentou abrir e não conseguiu.
func shake() -> void:
	if _shake != null:
		_shake.kill()
	_shake = create_tween()
	for offset: float in [2.0, -2.0, 1.0, 0.0]:
		_shake.tween_property(self, "position:x", offset, _SHAKE_STEP)


func _play(animation: String) -> void:
	for sprite in [_sprite, _shadow]:
		if sprite != null:
			sprite.play(animation)


func _create_shadow() -> void:
	_shadow = _sprite.duplicate()
	_shadow.name = "Shadow"
	_shadow.z_index = -1
	_shadow.self_modulate = _SHADOW_COLOR
	_shadow.skew = _SHADOW_SKEW
	_shadow.scale.y = _SHADOW_LENGTH
	_shadow.material = ShaderMaterial.new()
	_shadow.material.shader = _SHADOW_SHADER
	add_child(_shadow)


func _on_animation_finished() -> void:
	if _sprite.animation.begins_with("to_"):
		_play(_sprite.animation.trim_prefix("to_"))
