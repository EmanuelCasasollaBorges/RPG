class_name GameMap
extends Node2D
## Base dos mapas: informa os limites e onde os jogadores surgem.
##
## Os marcadores em `Spots` são os pontos em que uma campanha pode colocar algo. O chão e as
## sombras ficam atrás de tudo, em `z_index` negativo; os objetos de `Props` e `Plants` são
## ordenados pela altura na tela junto com os personagens.

const _SURFACE := &"surface"

@onready var _ground: TileMapLayer = $Ground
@onready var _entries: Node2D = $Entries
@onready var _spots: Node2D = $Spots
@onready var _light: MapLight = $Light


## Área do mapa em coordenadas globais, definida pelo chão pintado.
func get_bounds() -> Rect2:
	if has_meta(&"bounds"):
		return global_transform * (get_meta(&"bounds") as Rect2)
	var cells := _ground.get_used_rect()
	var tile_size := _ground.tile_set.tile_size
	return _ground.global_transform * Rect2(cells.position * tile_size, cells.size * tile_size)


## Onde cada jogador surge ao chegar por uma entrada, em coordenadas globais.
func get_entry_positions(entry: String) -> Array[Vector2]:
	var positions: Array[Vector2] = []
	for marker: Marker2D in _entries.get_node(entry).get_children():
		positions.append(marker.global_position)
	return positions


## Posição global de um ponto nomeado.
func get_spot_position(spot: String) -> Vector2:
	return (_spots.get_node(spot) as Marker2D).global_position


## Verdadeiro se há chão pintado naquele ponto, em coordenadas globais. A água não tem chão.
func has_ground(point: Vector2) -> bool:
	var cell := _ground.local_to_map(_ground.to_local(point))
	return _ground.get_cell_source_id(cell) != -1


## De que é feito o chão naquele ponto: `grass`, `earth`, `stone` ou `wood`. Cada camada pisável diz no
## metadado `surface`, e vale a mais alta.
func get_surface(point: Vector2) -> String:
	var layers := _ground.get_children()
	layers.reverse()
	for layer: Node in layers + [_ground]:
		var tiles := layer as TileMapLayer
		if tiles != null and tiles.has_meta(_SURFACE) \
				and tiles.get_cell_source_id(tiles.local_to_map(tiles.to_local(point))) != -1:
			return tiles.get_meta(_SURFACE)
	return ""


## Verdadeiro se é preciso carregar uma luz para enxergar.
func is_dark() -> bool:
	return _light.is_dark()


## Mostra a luz da hora, em minutos desde a meia-noite, se o mapa for ao ar livre.
func follow_time(minute: int) -> void:
	_light.follow_time(minute)


## Ajusta ao ambiente do mapa as luzes de algo colocado nele.
func light_up(root: Node) -> void:
	_light.light_up(root)
