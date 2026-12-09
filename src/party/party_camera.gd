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

## Parte da tela que sobra entre os painéis de uma luta, em pixels da interface. Sem área, é a tela
## inteira.
var free_area := Rect2()
## Zoom mais afastado que `min_zoom`, para quando um assunto, como uma luta, precisa caber inteiro.
var far_zoom := 0.0

## Quem é enquadrado: o grupo ou uma luta. Precisa de `get_area`.
var _subject: Node
var _map_bounds: Rect2
## Centro do grupo, seguido com atraso. Perto da borda do mapa, a câmera mostra outro ponto.
var _focus := Vector2.ZERO
## Posição do zoom atual entre os de `_list_zooms`.
var _level := 0


## Passa a seguir o grupo, já enquadrado, dentro dos limites do mapa. Um mapa menor do que a tela
## fica no centro dela. Como em `turn_to`, o assunto pode ser outro e ficar em uma parte da tela.
func follow(subject: Node, map_bounds: Rect2, area_left := Rect2()) -> void:
	_subject = subject
	_map_bounds = map_bounds
	free_area = area_left
	_level = 0
	_approach(1.0)
	reset_physics_interpolation()


## Passa a enquadrar outro assunto do mesmo mapa, aos poucos. `area_left` é a parte da tela em que
## ele deve ficar.
func turn_to(subject: Node, area_left := Rect2(), farthest := 0.0) -> void:
	_subject = subject
	free_area = area_left
	far_zoom = farthest
	_level = 0


## Maior área que o grupo pode ocupar e ainda caber na tela.
func get_max_spread() -> Vector2:
	return _get_room(min_zoom)


func _physics_process(delta: float) -> void:
	if is_instance_valid(_subject):
		_approach(1.0 - exp(-follow_speed * delta))


func _approach(weight: float) -> void:
	var area: Rect2 = _subject.get_area()
	_focus = _focus.lerp(area.get_center(), weight)
	zoom = zoom.lerp(Vector2.ONE * _choose_zoom(area.size), weight)
	var shift := Vector2.ZERO
	if free_area.has_area():
		shift = (get_viewport_rect().get_center() - free_area.get_center()) / zoom
	global_position = _keep_inside_map(_focus + shift)


## Com painéis na tela, a borda do mapa pode ir até eles, para nada ficar escondido.
func _keep_inside_map(center: Vector2) -> Vector2:
	var view := get_viewport_rect()
	var free := free_area if free_area.has_area() else view
	var lowest := _map_bounds.position + (view.get_center() - free.position) / zoom
	var highest := _map_bounds.end + (view.get_center() - free.end) / zoom
	for axis: int in [Vector2.AXIS_X, Vector2.AXIS_Y]:
		if lowest[axis] > highest[axis]:
			center[axis] = (lowest[axis] + highest[axis]) / 2.0
		else:
			center[axis] = clampf(center[axis], lowest[axis], highest[axis])
	return center


## O mais próximo em que a área cabe. Para voltar a se aproximar, é preciso folga.
func _choose_zoom(area_size: Vector2) -> float:
	var zooms := _list_zooms()
	for index in zooms.size():
		var room := _get_room(zooms[index])
		if index < _level:
			room -= Vector2.ONE * return_slack
		if index == zooms.size() - 1 or _fits(area_size, room, zooms[index]):
			_level = index
			break
	return zooms[_level]


## Onde o mapa inteiro cabe na tela, ninguém sai dela.
func _fits(area_size: Vector2, room: Vector2, at_zoom: float) -> bool:
	var view := get_viewport_rect().size / at_zoom
	for axis: int in [Vector2.AXIS_X, Vector2.AXIS_Y]:
		if area_size[axis] > room[axis] and _map_bounds.size[axis] > view[axis]:
			return false
	return true


## Do mais próximo ao mais afastado. Uma luta, com menos espaço na tela, tem um a mais no meio.
func _list_zooms() -> Array[float]:
	var close_zoom := _get_close_zoom()
	var zooms: Array[float] = [close_zoom, min_zoom]
	if free_area.has_area():
		zooms.insert(1, (close_zoom + min_zoom) / 2.0)
	if far_zoom > 0.0 and far_zoom < min_zoom:
		zooms.append(far_zoom)
	return zooms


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
	if free_area.has_area():
		return free_area.size / at_zoom
	return get_viewport_rect().size / at_zoom - Vector2.ONE * margin * 2.0
