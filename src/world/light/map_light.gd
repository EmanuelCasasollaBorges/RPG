class_name MapLight
extends CanvasModulate
## Luz ambiente de um mapa, conforme a hora do dia escolhida na cena.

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
const _LAMP_LEVELS: Dictionary[TimeOfDay, float] = {
	TimeOfDay.DAY: 0.0,
	TimeOfDay.DUSK: 0.55,
	TimeOfDay.NIGHT: 1.0,
}
const _LAMP_GROUP := &"lamps"

@export var time_of_day := TimeOfDay.DAY
@export var cast_shadows: CastShadows
## Sombras de nuvens, que só aparecem de dia.
@export var clouds: CanvasItem
## Vaga-lumes, que só aparecem à noite.
@export var fireflies: CPUParticles2D


func _ready() -> void:
	var map := get_parent()
	color = _AMBIENT_COLORS[time_of_day]
	cast_shadows.cast(map, _SHADOW_COLORS[time_of_day], _SHADOW_LENGTHS[time_of_day])
	light_up(map)
	clouds.visible = time_of_day == TimeOfDay.DAY
	fireflies.emitting = time_of_day == TimeOfDay.NIGHT


## Ajusta à hora do dia todas as luzes dentro de `root`.
func light_up(root: Node) -> void:
	for lamp: Lamp in get_tree().get_nodes_in_group(_LAMP_GROUP):
		if root.is_ancestor_of(lamp):
			lamp.set_level(_LAMP_LEVELS[time_of_day])
