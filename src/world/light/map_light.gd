class_name MapLight
extends CanvasModulate
## Luz ambiente de um mapa: a hora do dia, um interior ou uma caverna, conforme a cena.

enum Ambience { DAY, DUSK, NIGHT, INDOORS, CAVE }

const _AMBIENT_COLORS: Dictionary[Ambience, Color] = {
	Ambience.DAY: Color(1.0, 0.98, 0.94),
	Ambience.DUSK: Color(1.0, 0.79, 0.68),
	Ambience.NIGHT: Color(0.34, 0.4, 0.68),
	Ambience.INDOORS: Color(0.74, 0.66, 0.68),
	Ambience.CAVE: Color(0.42, 0.42, 0.58),
}
const _SHADOW_COLORS: Dictionary[Ambience, Color] = {
	Ambience.DAY: Color(0.1, 0.12, 0.3, 0.38),
	Ambience.DUSK: Color(0.2, 0.08, 0.28, 0.36),
	Ambience.NIGHT: Color(0.04, 0.05, 0.16, 0.25),
	Ambience.INDOORS: Color(0.1, 0.05, 0.16, 0.4),
	Ambience.CAVE: Color(0.04, 0.04, 0.12, 0.4),
}
## Comprimento das sombras em relação à altura de cada objeto.
const _SHADOW_LENGTHS: Dictionary[Ambience, float] = {
	Ambience.DAY: 0.5,
	Ambience.DUSK: 0.8,
	Ambience.NIGHT: 0.4,
	Ambience.INDOORS: 0.18,
	Ambience.CAVE: 0.18,
}
const _LAMP_LEVELS: Dictionary[Ambience, float] = {
	Ambience.DAY: 0.0,
	Ambience.DUSK: 0.55,
	Ambience.NIGHT: 1.0,
	Ambience.INDOORS: 0.6,
	Ambience.CAVE: 1.0,
}
const _LAMP_GROUP := &"lamps"

@export var ambience := Ambience.DAY
@export var cast_shadows: CastShadows
## Sombras de nuvens, que só aparecem de dia. Opcional.
@export var clouds: CanvasItem
## Vaga-lumes, que só aparecem à noite. Opcional.
@export var fireflies: CPUParticles2D


func _ready() -> void:
	var map := get_parent()
	color = _AMBIENT_COLORS[ambience]
	cast_shadows.cast(map, _SHADOW_COLORS[ambience], _SHADOW_LENGTHS[ambience])
	light_up(map)
	if clouds != null:
		clouds.visible = ambience == Ambience.DAY
	if fireflies != null:
		fireflies.emitting = ambience == Ambience.NIGHT


## Ajusta ao ambiente todas as luzes dentro de `root`.
func light_up(root: Node) -> void:
	for lamp: Lamp in get_tree().get_nodes_in_group(_LAMP_GROUP):
		if root.is_ancestor_of(lamp):
			lamp.set_level(_LAMP_LEVELS[ambience])


## Verdadeiro se é preciso carregar uma luz para enxergar.
func is_dark() -> bool:
	return ambience in [Ambience.NIGHT, Ambience.CAVE]
