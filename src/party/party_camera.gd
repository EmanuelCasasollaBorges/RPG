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
var _is_close := true


## Passa a seguir o grupo, já enquadrado, dentro dos limites do mapa.
func follow(party: Party, map_bounds: Rect2) -> void:
	_party = party
	limit_left = floori(map_bounds.position.x)
	limit_top = floori(map_bounds.position.y)
	limit_right = ceili(map_bounds.end.x)
	limit_bottom = ceili(map_bounds.end.y)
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
	global_position = global_position.lerp(area.get_center(), weight)
	zoom = zoom.lerp(Vector2.ONE * _choose_zoom(area.size), weight)


func _choose_zoom(area_size: Vector2) -> float:
	var close_zoom := _get_close_zoom()
	var room := _get_room(close_zoom)
	if not _is_close:
		room -= Vector2.ONE * return_slack
	_is_close = area_size.x <= room.x and area_size.y <= room.y
	return close_zoom if _is_close else min_zoom


## Zoom de perto: sempre um degrau inteiro acima do zoom mais afastado. O limite só vale em
## janelas minúsculas, em que um pixel inteiro já seria grande demais.
func _get_close_zoom() -> float:
	var window_scale := get_window().get_final_transform().get_scale().x
	var pixel_size := maxi(roundi(max_zoom * window_scale), floori(min_zoom * window_scale) + 1)
	return minf(pixel_size / window_scale, min_zoom * 2.0)


## Área da tela que sobra para o grupo com um certo zoom.
func _get_room(at_zoom: float) -> Vector2:
	return get_viewport_rect().size / at_zoom - Vector2.ONE * margin * 2.0
