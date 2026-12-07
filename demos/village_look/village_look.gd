extends Node2D
## Demonstração visual de uma região da vila. A cena traz o terreno e os objetos;
## este script só aplica a luz da hora escolhida em `time_of_day`.

enum TimeOfDay { DAY, DUSK, NIGHT }

const _AMBIENT_COLORS: Dictionary[TimeOfDay, Color] = {
	TimeOfDay.DAY: Color(1.0, 0.98, 0.94),
	TimeOfDay.DUSK: Color(1.0, 0.79, 0.68),
	TimeOfDay.NIGHT: Color(0.34, 0.4, 0.68),
}
const _SHADOW_COLORS: Dictionary[TimeOfDay, Color] = {
	TimeOfDay.DAY: Color(0.1, 0.12, 0.3, 0.38),
	TimeOfDay.DUSK: Color(0.2, 0.08, 0.28, 0.36),
	TimeOfDay.NIGHT: Color(0.04, 0.05, 0.16, 0.25),
}
## Comprimento das sombras em relação à altura de cada objeto.
const _SHADOW_LENGTHS: Dictionary[TimeOfDay, float] = {
	TimeOfDay.DAY: 0.5,
	TimeOfDay.DUSK: 0.8,
	TimeOfDay.NIGHT: 0.4,
}
## Força das luzes da vila, gravadas na cena com a intensidade da noite.
const _LAMP_LEVELS: Dictionary[TimeOfDay, float] = {
	TimeOfDay.DAY: 0.0,
	TimeOfDay.DUSK: 0.55,
	TimeOfDay.NIGHT: 1.0,
}

@export var time_of_day := TimeOfDay.DAY:
	set(value):
		time_of_day = value
		if is_node_ready():
			_apply_light()

var _night_energies: Dictionary[PointLight2D, float] = {}

@onready var _ambient: CanvasModulate = $Ambient
@onready var _cast_shadows: CanvasGroup = $CastShadows
@onready var _lamps: Node2D = $Lamps
@onready var _glows: Node2D = $Glows
@onready var _clouds: ColorRect = $Clouds
@onready var _fireflies: CPUParticles2D = $Fireflies


func _ready() -> void:
	for lamp: PointLight2D in _lamps.get_children():
		_night_energies[lamp] = lamp.energy
	_apply_light()


func _apply_light() -> void:
	_ambient.color = _AMBIENT_COLORS[time_of_day]
	_cast_shadows.self_modulate = _SHADOW_COLORS[time_of_day]
	for shadow: Sprite2D in _cast_shadows.get_children():
		shadow.scale.y = _SHADOW_LENGTHS[time_of_day]
	var lamp_level := _LAMP_LEVELS[time_of_day]
	for lamp in _night_energies:
		lamp.energy = _night_energies[lamp] * lamp_level
		lamp.enabled = lamp_level > 0.0
	_glows.modulate.a = lamp_level
	_clouds.visible = time_of_day == TimeOfDay.DAY
	_fireflies.emitting = time_of_day == TimeOfDay.NIGHT
