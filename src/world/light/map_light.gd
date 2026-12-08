class_name MapLight
extends CanvasModulate
## Luz ambiente de um mapa: a hora do dia, um interior ou uma caverna, conforme a cena.
##
## Ao ar livre, `follow_time` troca a luz da cena pela da hora, que muda aos poucos.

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
const _HOUR := 60
## Luz do céu em cada hora, em minutos desde a meia-noite. Entre duas, passa de uma à outra.
const _SKY: Array[Array] = [
	[0, Ambience.NIGHT], [5 * _HOUR, Ambience.NIGHT], [6 * _HOUR, Ambience.DUSK],
	[7 * _HOUR + 30, Ambience.DAY], [16 * _HOUR + 30, Ambience.DAY], [17 * _HOUR + 45, Ambience.DUSK],
	[18 * _HOUR + 45, Ambience.DUSK], [20 * _HOUR, Ambience.NIGHT], [24 * _HOUR, Ambience.NIGHT],
]
## A partir desta parte de noite no céu, é preciso uma luz.
const _DARK_SHARE := 0.6

@export var ambience := Ambience.DAY
@export var cast_shadows: CastShadows
## Sombras de nuvens, que só aparecem de dia. Opcional.
@export var clouds: CanvasItem
## Vaga-lumes, que só aparecem à noite. Opcional.
@export var fireflies: CPUParticles2D

## As duas luzes entre as quais o céu está e quanto já passou da primeira para a segunda.
var _from := Ambience.DAY
var _to := Ambience.DAY
var _share := 0.0


func _ready() -> void:
	_from = ambience
	_to = ambience
	cast_shadows.cast(
		get_parent(), _SHADOW_COLORS[ambience], _SHADOW_LENGTHS[ambience]
	)
	_refresh()


## Um interior ou uma caverna têm sempre a mesma luz.
func is_outdoors() -> bool:
	return ambience in [Ambience.DAY, Ambience.DUSK, Ambience.NIGHT]


## Mostra a luz da hora, em minutos desde a meia-noite. Só ao ar livre.
func follow_time(minute: int) -> void:
	if not is_outdoors():
		return
	var next := 1
	while _SKY[next][0] <= minute:
		next += 1
	var start: int = _SKY[next - 1][0]
	var from: Ambience = _SKY[next - 1][1]
	var to: Ambience = _SKY[next][1]
	var end: int = _SKY[next][0]
	var share := 0.0 if from == to else float(minute - start) / (end - start)
	if from != _from or to != _to or share != _share:
		_from = from
		_to = to
		_share = share
		_refresh()


## Ajusta ao ambiente todas as luzes dentro de `root`.
func light_up(root: Node) -> void:
	for lamp: Lamp in get_tree().get_nodes_in_group(_LAMP_GROUP):
		if root.is_ancestor_of(lamp):
			lamp.set_level(_blend(_LAMP_LEVELS))


## Verdadeiro se é preciso carregar uma luz para enxergar.
func is_dark() -> bool:
	return ambience == Ambience.CAVE or _get_share_of(Ambience.NIGHT) >= _DARK_SHARE


func _refresh() -> void:
	color = _AMBIENT_COLORS[_from].lerp(_AMBIENT_COLORS[_to], _share)
	cast_shadows.adjust(
		_SHADOW_COLORS[_from].lerp(_SHADOW_COLORS[_to], _share), _blend(_SHADOW_LENGTHS)
	)
	light_up(get_parent())
	if clouds != null:
		var strength := _get_share_of(Ambience.DAY)
		clouds.visible = strength > 0.0
		(clouds.material as ShaderMaterial).set_shader_parameter(&"strength", strength)
	if fireflies != null:
		fireflies.emitting = is_dark()


func _blend(values: Dictionary[Ambience, float]) -> float:
	return lerpf(values[_from], values[_to], _share)


## Quanto o céu tem dessa luz, de 0 a 1.
func _get_share_of(wanted: Ambience) -> float:
	return (1.0 - _share if _from == wanted else 0.0) + (_share if _to == wanted else 0.0)
