class_name ShotPicture
extends Control
## Imagem de uma tomada. A câmera passeia sobre ela, sem nunca mostrar as bordas.

## Uma arte de pixels grandes fica nítida. As outras são suavizadas, para o movimento não tremer.
const _SHARP_SCALE := 2.0

## Entre 0 e 1, do primeiro enquadramento ao último.
var progress := 0.0:
	set(value):
		progress = value
		queue_redraw()

var _texture: Texture2D
var _from: Dictionary = {}
var _to: Dictionary = {}


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	clip_contents = true


## Mostra a imagem, ou nada com `null`. Os enquadramentos são os da campanha.
func display(texture: Texture2D, from: Dictionary, to: Variant) -> void:
	_texture = texture
	_from = from
	_to = from if to == null else to
	progress = 0.0
	if texture != null:
		var is_sharp := _get_scale() >= _SHARP_SCALE
		texture_filter = TEXTURE_FILTER_NEAREST if is_sharp else TEXTURE_FILTER_LINEAR


## Fica com a imagem de outra, no ponto em que ela está.
func copy(other: ShotPicture) -> void:
	texture_filter = other.texture_filter
	_texture = other._texture
	_from = other._from
	_to = other._to
	progress = other.progress


## Lugar da imagem inteira, em relação à tela.
func get_shown_area() -> Rect2:
	var weight := lerpf(progress, smoothstep(0.0, 1.0, progress), 0.5)
	var shown := _texture.get_size() * _get_scale() * lerpf(_from.zoom, _to.zoom, weight) / 100.0
	var center := shown * Vector2(
		lerpf(_from.x, _to.x, weight), lerpf(_from.y, _to.y, weight)
	) / 100.0
	var origin := (center - size / 2.0).clamp(Vector2.ZERO, (shown - size).max(Vector2.ZERO))
	return Rect2(-origin, shown)


func _draw() -> void:
	if _texture != null:
		draw_texture_rect(_texture, get_shown_area(), false)


## Escala em que a imagem cobre a tela.
func _get_scale() -> float:
	return maxf(size.x / _texture.get_width(), size.y / _texture.get_height())
