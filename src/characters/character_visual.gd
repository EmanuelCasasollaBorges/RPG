class_name CharacterVisual
extends BodyVisual
## Desenho de um personagem, montado a partir da ficha e do que ele tem nas mãos.
##
## As camadas são reunidas uma única vez em uma folha, fora da tela, e o personagem é um só sprite
## que percorre os quadros dela. A folha dos movimentos de combate só é montada quando necessária.

## Meio do desenho em relação à origem, para centralizar em uma janela. De frente, ele vai de
## 50 pixels acima da origem, com moicano, a 4 abaixo.
const CENTER := Vector2(0.0, -23.0)

const _WALK_COLUMNS := 11
## Colunas da folha de caminhada: parado, 8 passos e 2 de repouso.
const _FIRST_STEP := 1
const _STEP_COUNT := 8
const _FIRST_BREATH := 9
const _BREATH_COUNT := 2

const _COMBAT_COLUMNS := 40
const _FIRST_LYING_COLUMN := 36
## Colunas da folha de combate: a primeira, quantas são e a do golpe.
const _ACTIONS: Dictionary[String, Array] = {
	"slash": [0, 6, 4], "thrust": [6, 8, 4], "shoot": [14, 13, 9], "cast": [27, 7, 5],
	"fall": [34, 6, 0],
}
## Movimento do corpo com cada arma. Sem arma na mão, vale o primeiro.
const _WEAPON_ACTIONS: Dictionary[String, String] = {
	"": "slash", "staff": "thrust", "crossbow": "thrust", "bow": "shoot"
}
## Poses da folha de quem está sentado: recostado e de pernas cruzadas, no chão, e em um banco.
const _SEATED_COLUMNS := 3
const _WEAPON_FRAME := 192
const _WEAPONS_FOLDER := "res://assets/characters/weapons"

## Projeta sombra no chão. Nas janelas da interface, não.
@export var casts_shadow := false

var _character: CharacterSheet
var _weapon := ""
var _has_shield := false
## Arma do golpe em curso, que pode não ser a que estava na mão.
var _striking := ""
var _walk_layers: CharacterLayers
var _combat_layers: CharacterLayers
var _seated_layers: CharacterLayers
## Pose de quem está sentado. Negativa, se estiver de pé.
var _pose := -1

@onready var _sprite: Sprite2D = $Sprite
@onready var _shadow: Sprite2D = $Shadow
@onready var _weapon_back: Sprite2D = $WeaponBack
@onready var _weapon_front: Sprite2D = $WeaponFront


func _ready() -> void:
	_walk_layers = CharacterLayers.new("res://assets/characters", _WALK_COLUMNS)
	add_child(_walk_layers)
	_shadow.visible = casts_shadow
	_show_frame()


## Mostra o personagem com o que ele tem nas mãos e veste.
func display(sheet: CharacterSheet) -> void:
	var weapon := sheet.equipment.get_item(Equipment.MAIN_HAND)
	display_with(sheet, "" if weapon == null else weapon.weapon.art, sheet.equipment.has_shield())


## Mostra o personagem com uma das `CharacterLayers.WEAPONS`, ou nenhuma, e com ou sem escudo.
func display_with(sheet: CharacterSheet, weapon: String, has_shield: bool) -> void:
	_character = sheet
	_weapon = weapon
	_has_shield = has_shield
	_walk_layers.display(sheet, weapon, has_shield)
	if _combat_layers != null:
		_combat_layers.display(sheet, weapon, has_shield)
	if _seated_layers != null:
		_seated_layers.display(sheet, weapon, has_shield)


## Senta, com as armas de lado, e fica assim. `pose` é uma coluna da folha.
func sit(pose: int) -> void:
	_pose = pose
	if _seated_layers == null:
		# Sentados, os mais baixos têm o mesmo desenho dos outros.
		_seated_layers = CharacterLayers.new("res://assets/characters/rest", _SEATED_COLUMNS, 0)
		add_child(_seated_layers)
		_seated_layers.display(_character, _weapon, _has_shield)
	_show_frame()


## Monta a folha dos movimentos de combate. Chame antes do primeiro golpe.
func prepare_for_battle() -> void:
	if _combat_layers == null:
		_combat_layers = CharacterLayers.new(
			"res://assets/characters/combat", _COMBAT_COLUMNS, _FIRST_LYING_COLUMN
		)
		add_child(_combat_layers)
		_combat_layers.display(_character, _weapon, _has_shield)


## Golpeia ou atira com uma das armas, ou com as mãos vazias. Retorna os segundos até o golpe.
func strike(weapon: String, _is_ranged := false) -> float:
	var path := _WEAPONS_FOLDER.path_join(weapon + ".png")
	# Um NPC pode lutar com o ataque de uma criatura, como uma mordida, que não tem arma desenhada.
	if not ResourceLoader.exists(path):
		weapon = ""
	_striking = weapon
	var action: String = _WEAPON_ACTIONS.get(weapon, _WEAPON_ACTIONS[""])
	if not weapon.is_empty():
		var sheet: Texture2D = load(path)
		for sprite: Sprite2D in [_weapon_back, _weapon_front]:
			sprite.texture = sheet
			sprite.hframes = roundi(sheet.get_width() / float(_WEAPON_FRAME))
			sprite.vframes = 2 * CharacterLayers.ROWS
			sprite.position.y = _character.race.height_reduction
	return _start(action)


## Gesto de conjurar. Retorna os segundos até a magia sair.
func cast() -> float:
	_striking = ""
	return _start("cast")


func fall(is_instant := false) -> void:
	prepare_for_battle()
	super(is_instant)


func _start(action: String) -> float:
	prepare_for_battle()
	return _start_action(action, _ACTIONS[action][1], _ACTIONS[action][2])


func _show_frame() -> void:
	if _sprite == null:
		return
	if _pose >= 0:
		_show_sheet(_seated_layers, _SEATED_COLUMNS, _pose)
		return
	var action := "fall" if _is_down else _action
	var is_fighting := not action.is_empty()
	var column := _FIRST_BREATH + int(_time) % _BREATH_COUNT
	if is_fighting:
		column = _ACTIONS[action][0] + _get_action_frame(_ACTIONS[action][1])
	elif pace > 0.0:
		column = _FIRST_STEP + int(_time) % _STEP_COUNT
	if is_fighting:
		_show_sheet(_combat_layers, _COMBAT_COLUMNS, column)
	else:
		_show_sheet(_walk_layers, _WALK_COLUMNS, column)

	var shows_weapon := is_fighting and not _is_down and not _striking.is_empty()
	_weapon_back.visible = shows_weapon
	_weapon_front.visible = shows_weapon
	if shows_weapon:
		var frame := _get_action_frame(_weapon_back.hframes)
		_weapon_back.frame_coords = Vector2i(frame, _facing)
		_weapon_front.frame_coords = Vector2i(frame, _facing + CharacterLayers.ROWS)


func _show_sheet(layers: CharacterLayers, columns: int, column: int) -> void:
	for sprite: Sprite2D in [_sprite, _shadow]:
		sprite.frame = 0
		sprite.texture = layers.get_texture()
		sprite.hframes = columns
		sprite.frame_coords = Vector2i(column, _facing)
