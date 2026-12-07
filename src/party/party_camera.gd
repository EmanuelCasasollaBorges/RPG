class_name PartyCamera
extends Camera2D
## Câmera compartilhada: enquadra todo o grupo sem sair do mapa.
##
## Com o grupo reunido, cada pixel da arte ocupa um número inteiro de pixels da tela. Quando
## alguém se afasta, a câmera recua até caberem todos.

## Zoom com o grupo mais afastado.
@export var min_zoom := 1.0
## Zoom aproximado com o grupo reunido. O usado é o mais próximo que mantém os pixels inteiros.
@export var max_zoom := 1.4
## Espaço livre, em pixels do mapa, entre os personagens e a borda da tela.
@export var margin := 96.0
## Quanto o grupo precisa se reunir, em pixels do mapa, para a câmera voltar a se aproximar.
## Evita que ela vá e volte com alguém andando no limite.
@export var return_slack := 64.0
## Rapidez com que a câmera alcança o grupo.
@export var follow_speed := 6.0

var _party: Party
var _map_bounds: Rect2
## Centro do grupo, seguido com atraso. Perto da borda do mapa, a câmera mostra outro ponto.
var _focus := Vector2.ZERO
var _is_close := true


## Passa a seguir o grupo, já enquadrado, dentro dos limites do mapa. Um mapa menor do que a tela
## fica no centro dela.
func follow(party: Party, map_bounds: Rect2) -> void:
	_party = party
	_map_bounds = map_bounds
	_is_close = true
	_approach_party(1.0)
	reset_physics_interpolation()


## Maior área que o grupo pode ocupar e ainda caber na tela.
func get_max_spread() -> Vector2:
	return _get_room(min_zoom)


func _physics_process(delta: float) -> void:
	if _party != null:
		_approach_party(1.0 - exp(-follow_speed * delta))


func _approach_party(weight: float) -> void:
	var area := _party.get_area()
	_focus = _focus.lerp(area.get_center(), weight)
	zoom = zoom.lerp(Vector2.ONE * _choose_zoom(area.size), weight)
	global_position = _keep_inside_map(_focus)


func _keep_inside_map(center: Vector2) -> Vector2:
	var half_view := get_viewport_rect().size / zoom / 2.0
	var lowest := _map_bounds.position + half_view
	var highest := _map_bounds.end - half_view
	for axis: int in [Vector2.AXIS_X, Vector2.AXIS_Y]:
		if lowest[axis] > highest[axis]:
			center[axis] = _map_bounds.get_center()[axis]
		else:
			center[axis] = clampf(center[axis], lowest[axis], highest[axis])
	return center


func _choose_zoom(area_size: Vector2) -> float:
	var close_zoom := _get_close_zoom()
	var room := _get_room(close_zoom)
	if not _is_close:
		room -= Vector2.ONE * return_slack
	# Onde o mapa inteiro cabe na tela, ninguém sai dela.
	var view := get_viewport_rect().size / close_zoom
	_is_close = true
	for axis: int in [Vector2.AXIS_X, Vector2.AXIS_Y]:
		_is_close = _is_close and (
			area_size[axis] <= room[axis] or _map_bounds.size[axis] <= view[axis]
		)
	return close_zoom if _is_close else min_zoom


## Zoom de perto: sempre um degrau inteiro acima do zoom mais afastado, ou mais, enquanto o mapa
## inteiro couber na tela. O limite evita exagero em janelas minúsculas, em que um pixel inteiro
## já seria grande demais.
func _get_close_zoom() -> float:
	var window_scale := get_window().get_final_transform().get_scale().x
	var pixel_size := maxi(roundi(max_zoom * window_scale), floori(min_zoom * window_scale) + 1)
	var screen := get_viewport_rect().size * window_scale
	if _map_bounds.has_area():
		var fit := screen / _map_bounds.size
		pixel_size = maxi(pixel_size, floori(minf(fit.x, fit.y)))
	return minf(pixel_size / window_scale, min_zoom * 2.0)


## Área da tela que sobra para o grupo com um certo zoom.
func _get_room(at_zoom: float) -> Vector2:
	return get_viewport_rect().size / at_zoom - Vector2.ONE * margin * 2.0
