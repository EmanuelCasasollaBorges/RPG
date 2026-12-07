class_name CharacterVisual
extends Node2D
## Desenho de um personagem, montado a partir da ficha, com caminhada e repouso.
##
## A origem fica entre os pés. As camadas são reunidas uma única vez em uma folha, fora da
## tela, e o personagem é um só sprite que percorre os quadros dela.

## Linhas da folha, na ordem em que aparecem nela.
enum Facing { UP, LEFT, DOWN, RIGHT }

## Meio do desenho em relação à origem, para centralizar em uma janela. De frente, ele vai de
## 50 pixels acima da origem, com moicano, a 4 abaixo.
const CENTER := Vector2(0.0, -23.0)

const _SHEET_SIZE := Vector2(704.0, 256.0)
## Colunas da folha: parado, 8 passos e 2 de repouso.
const _FIRST_STEP := 1
const _STEP_COUNT := 8
const _FIRST_BREATH := 9
const _BREATH_COUNT := 2
const _STEPS_PER_SECOND := 14.0
const _BREATHS_PER_SECOND := 1.6
## Linha da paleta em que começam as cores de cada opção.
const _PALETTE_ROWS: Dictionary[String, int] = {
	CharacterAppearance.SKIN: 0,
	CharacterAppearance.HAIR_COLOR: 6,
	CharacterAppearance.OUTFIT_COLOR: 12,
}
const _PALETTE := preload("res://assets/characters/palette.png")
const _LAYER_SHADER := preload("res://src/characters/character_layer.gdshader")

## Projeta sombra no chão. Nas janelas da interface, não.
@export var casts_shadow := false

## Ritmo da caminhada, de 0, parado, a 1, na velocidade máxima.
var pace := 0.0:
	set(value):
		if (pace == 0.0) != (value == 0.0):
			_time = 0.0
		pace = value

var _facing := Facing.DOWN
var _time := 0.0

@onready var _sheet: SubViewport = $Sheet
@onready var _sprite: Sprite2D = $Sprite
@onready var _shadow: Sprite2D = $Shadow


func _ready() -> void:
	for layer: Sprite2D in _sheet.get_children():
		var layer_material := ShaderMaterial.new()
		layer_material.shader = _LAYER_SHADER
		layer_material.set_shader_parameter("palette", _PALETTE)
		layer.material = layer_material
	_sprite.texture = _sheet.get_texture()
	_shadow.texture = _sheet.get_texture()
	_shadow.visible = casts_shadow
	_show_frame()


func _process(delta: float) -> void:
	_time += delta * (_STEPS_PER_SECOND * pace if pace > 0.0 else _BREATHS_PER_SECOND)
	_show_frame()


func display(sheet: CharacterSheet) -> void:
	var appearance := sheet.appearance
	var class_row := sheet.character_class.sprite_row
	var hair_style := appearance.get_choice(CharacterAppearance.HAIR_STYLE)
	# A primeira barba é "nenhuma" e não tem desenho; o último penteado, "careca", também não.
	var beard := appearance.get_choice(CharacterAppearance.BEARD) - 1

	for layer: Sprite2D in _sheet.get_children():
		# Raças baixas têm o corpo mais perto do chão; as pernas ficam no lugar.
		var drop := 0 if layer.name == &"Legs" else sheet.race.height_reduction
		layer.material.set_shader_parameter("drop", float(drop))
	for layer: StringName in [&"OutfitBack", &"OutfitMiddle", &"OutfitFront"]:
		_set_layer(layer, class_row, CharacterAppearance.OUTFIT_COLOR, appearance)
	for layer: StringName in [&"GearBack", &"Legs", &"GearMiddle", &"GearFront"]:
		_set_layer(layer, class_row)
	_set_layer(&"Body", 0, CharacterAppearance.SKIN, appearance)
	_set_layer(&"Head", sheet.race.sprite_row, CharacterAppearance.SKIN, appearance)
	_set_layer(&"Beard", beard, CharacterAppearance.HAIR_COLOR, appearance)
	_set_layer(&"Hair", hair_style, CharacterAppearance.HAIR_COLOR, appearance)
	_sheet.render_target_update_mode = SubViewport.UPDATE_ONCE


## Vira para a direção mais próxima. Sem direção, mantém a atual.
func face_toward(direction: Vector2) -> void:
	if direction == Vector2.ZERO:
		return
	if absf(direction.x) > absf(direction.y):
		_facing = Facing.RIGHT if direction.x > 0.0 else Facing.LEFT
	else:
		_facing = Facing.DOWN if direction.y > 0.0 else Facing.UP
	_show_frame()


## Escolhe o bloco de uma camada e, se ela for tingida, a cor da opção. Um bloco que não
## existe na imagem esconde a camada.
func _set_layer(
	layer_name: StringName, block: int, color_option := "", appearance: CharacterAppearance = null
) -> void:
	var layer: Sprite2D = _sheet.get_node(NodePath(layer_name))
	layer.region_rect = Rect2(Vector2(0.0, block * _SHEET_SIZE.y), _SHEET_SIZE)
	layer.visible = block >= 0 and layer.region_rect.end.y <= layer.texture.get_height()
	if appearance != null:
		var palette_row := _PALETTE_ROWS[color_option] + appearance.get_choice(color_option)
		layer.material.set_shader_parameter("palette_row", palette_row)


func _show_frame() -> void:
	var column := _FIRST_BREATH + int(_time) % _BREATH_COUNT
	if pace > 0.0:
		column = _FIRST_STEP + int(_time) % _STEP_COUNT
	_sprite.frame_coords = Vector2i(column, _facing)
	_shadow.frame_coords = _sprite.frame_coords
