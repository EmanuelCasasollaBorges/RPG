extends Control
## Passeio pela demonstração visual: move a câmera, troca a hora do dia e mostra as
## amostras da interface. O mundo é desenhado em uma imagem menor, ampliada um número
## inteiro de vezes, para que todos os pixels da arte tenham o mesmo tamanho na tela.

const _VillageLook := preload("res://demos/village_look/village_look.gd")
## Altura do mundo que a tela procura mostrar, em pixels da arte.
const _TARGET_VIEW_HEIGHT := 540.0
const _CAMERA_SPEED := 300.0

var _camera_place := Vector2.ZERO

@onready var _world_viewport: SubViewport = $WorldViewport
@onready var _village: _VillageLook = $WorldViewport/VillageLook
@onready var _camera: Camera2D = $WorldViewport/VillageLook/Camera
@onready var _picture: TextureRect = $Picture
@onready var _samples: Array[Node] = $Interface/Samples.get_children()


func _ready() -> void:
	_camera.zoom = Vector2.ONE
	_camera_place = _camera.position
	_picture.texture = _world_viewport.get_texture()
	get_window().size_changed.connect(_fit_window)
	_fit_window()


func _process(delta: float) -> void:
	var direction := Keyboard.get_move_vector()
	for device in Input.get_connected_joypads():
		direction += Gamepad.get_move_vector(device)
	_camera_place += direction.limit_length() * _CAMERA_SPEED * delta
	_keep_camera_inside()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_accept"):
		_village.time_of_day = wrapi(
			_village.time_of_day + 1, 0, _VillageLook.TimeOfDay.size()
		) as _VillageLook.TimeOfDay
	elif event.is_action_pressed(&"ui_focus_next") or Gamepad.is_button_press(event, JOY_BUTTON_Y):
		_show_next_sample()


## Depois da última amostra, a tela volta a mostrar só o mundo.
func _show_next_sample() -> void:
	var next := 0
	for index in _samples.size():
		if _samples[index].visible:
			_samples[index].visible = false
			next = index + 1
	if next < _samples.size():
		_samples[next].visible = true


func _fit_window() -> void:
	var window_scale := get_window().get_final_transform().get_scale().x
	var screen_pixels := get_viewport_rect().size * window_scale
	var pixel_size := maxi(1, roundi(screen_pixels.y / _TARGET_VIEW_HEIGHT))
	_world_viewport.size = Vector2i((screen_pixels / pixel_size).ceil())
	_picture.size = Vector2(_world_viewport.size * pixel_size) / window_scale
	_keep_camera_inside()


func _keep_camera_inside() -> void:
	var margin := _world_viewport.size / 2.0
	var first := Vector2(_camera.limit_left, _camera.limit_top) + margin
	var last := Vector2(_camera.limit_right, _camera.limit_bottom) - margin
	_camera_place = _camera_place.clamp(first, last.max(first))
	_camera.position = _camera_place.round()
