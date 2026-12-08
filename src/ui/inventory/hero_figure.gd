class_name HeroFigure
extends PanelContainer
## Personagem de corpo inteiro em uma moldura, com o que está vestindo.

const _CHARACTER_SCENE := preload("res://src/characters/character_visual.tscn")
const _ZOOM := 2.0

var _stage := Control.new()
var _visual: CharacterVisual


func _init() -> void:
	theme_type_variation = &"SmallAlcovePanel"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.clip_contents = true
	_stage.resized.connect(_place)
	add_child(_stage)


func display(sheet: CharacterSheet) -> void:
	if _visual == null:
		_visual = _CHARACTER_SCENE.instantiate()
		_visual.scale = Vector2.ONE * _ZOOM
		_stage.add_child(_visual)
	if is_node_ready():
		_visual.display(sheet)
	else:
		ready.connect(_visual.display.bind(sheet), CONNECT_ONE_SHOT)
	_place()


func _place() -> void:
	if _visual != null:
		_visual.position = (_stage.size / 2.0 - CharacterVisual.CENTER * _ZOOM).round()
