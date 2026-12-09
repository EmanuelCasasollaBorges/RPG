class_name BattlePortrait
extends PanelContainer
## Rosto de um participante da luta em uma moldura.

const _CHARACTER_SCENE := preload("res://src/characters/character_visual.tscn")
## Meio da cabeça de um herói em relação à origem do desenho.
const _HEAD_CENTER := Vector2(0.0, -32.0)
## Do alto da cabeça ao meio do rosto de uma criatura.
const _FACE_DEPTH := 12.0
const _FALLEN_COLOR := Color(0.55, 0.5, 0.6, 0.75)

var _stage := Control.new()
var _visual: BodyVisual
var _center := _HEAD_CENTER


func _init() -> void:
	theme_type_variation = &"SmallAlcovePanel"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.clip_contents = true
	_stage.resized.connect(_place)
	add_child(_stage)


func display(combatant: Combatant, zoom := 2.0) -> void:
	if _visual != null:
		_visual.queue_free()
	if combatant.sheet != null:
		_visual = _CHARACTER_SCENE.instantiate()
		_center = _HEAD_CENTER + Vector2(0.0, combatant.sheet.race.height_reduction)
		_visual.ready.connect(_visual.display.bind(combatant.sheet), CONNECT_ONE_SHOT)
	else:
		_visual = CreatureVisual.new()
		var art: Dictionary = combatant.creature.art
		_center = Vector2(0.0, _FACE_DEPTH - art.height)
		if not art.portrait.is_empty():
			_center = Vector2(art.portrait[0] - art.frame[0] / 2.0, art.portrait[1] - art.feet)
			_visual.face_toward(Vector2.LEFT)
		_visual.ready.connect(
			_visual.display.bind(combatant.creature, false), CONNECT_ONE_SHOT
		)
		# Uma criatura desenhada maior mostra o rosto do mesmo tamanho na moldura.
		var creature_scale := combatant.creature.get_scale()
		_center *= creature_scale
		zoom /= creature_scale
	_visual.scale = Vector2.ONE * zoom
	_stage.add_child(_visual)
	_place()


func show_fallen(is_fallen: bool) -> void:
	modulate = _FALLEN_COLOR if is_fallen else Color.WHITE


func _place() -> void:
	if _visual != null:
		_visual.position = (_stage.size / 2.0 - _center * _visual.scale).round()
