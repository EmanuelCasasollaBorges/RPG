class_name CharacterVisual
extends BodyVisual
## Desenho de um personagem, montado a partir da ficha e do que ele tem nas mãos.
##
## As camadas são reunidas uma única vez em uma folha, fora da tela, e o personagem é um só sprite que
## percorre os quadros dela. A folha dos movimentos de combate só é montada quando necessária.

## Meio do desenho em relação à origem, para centralizar em uma janela. De frente, ele vai de
## 50 pixels acima da origem, com moicano, a 4 abaixo.
const CENTER := Vector2(0.0, -23.0)

## Arma desenhada em cada classe enquanto ninguém disser outra.
const _CLASS_WEAPONS: Dictionary[String, String] = {
	"warrior": "sword", "mage": "staff", "rogue": "dagger", "cleric": "mace"
}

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

@onready var _sprite: Sprite2D = $Sprite
@onready var _shadow: Sprite2D = $Shadow
@onready var _weapon_back: Sprite2D = $WeaponBack
@onready var _weapon_front: Sprite2D = $WeaponFront


func _ready() -> void:
	_walk_layers = CharacterLayers.new("res://assets/characters", _WALK_COLUMNS)
	add_child(_walk_layers)
	_shadow.visible = casts_shadow
	_show_frame()


## Mostra o personagem com a arma da classe.
func display(sheet: CharacterSheet) -> void:
	var class_id := sheet.character_class.id
	display_with(sheet, _CLASS_WEAPONS[class_id], class_id == "warrior")


## Mostra o personagem com uma das `CharacterLayers.WEAPONS`, ou nenhuma, e com ou sem escudo.
func display_with(sheet: CharacterSheet, weapon: String, has_shield: bool) -> void:
	_character = sheet
	_weapon = weapon
	_has_shield = has_shield
	_walk_layers.display(sheet, weapon, has_shield)
	if _combat_layers != null:
		_combat_layers.display(sheet, weapon, has_shield)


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
	_striking = weapon
	var action: String = _WEAPON_ACTIONS.get(weapon, _WEAPON_ACTIONS[""])
	if not weapon.is_empty():
		var sheet: Texture2D = load(_WEAPONS_FOLDER.path_join(weapon + ".png"))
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
	var action := "fall" if _is_down else _action
	var is_fighting := not action.is_empty()
	var column := _FIRST_BREATH + int(_time) % _BREATH_COUNT
	if is_fighting:
		column = _ACTIONS[action][0] + _get_action_frame(_ACTIONS[action][1])
	elif pace > 0.0:
		column = _FIRST_STEP + int(_time) % _STEP_COUNT
	var layers := _combat_layers if is_fighting else _walk_layers
	for sprite: Sprite2D in [_sprite, _shadow]:
		sprite.frame = 0
		sprite.texture = layers.get_texture()
		sprite.hframes = _COMBAT_COLUMNS if is_fighting else _WALK_COLUMNS
		sprite.frame_coords = Vector2i(column, _facing)

	var shows_weapon := is_fighting and not _is_down and not _striking.is_empty()
	_weapon_back.visible = shows_weapon
	_weapon_front.visible = shows_weapon
	if shows_weapon:
		var frame := _get_action_frame(_weapon_back.hframes)
		_weapon_back.frame_coords = Vector2i(frame, _facing)
		_weapon_front.frame_coords = Vector2i(frame, _facing + CharacterLayers.ROWS)
