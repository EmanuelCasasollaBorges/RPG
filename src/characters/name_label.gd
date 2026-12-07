class_name NameLabel
extends Label
## Nome acima de um personagem do mapa. Tem sempre o mesmo tamanho na tela, para ser lido de
## longe com a câmera próxima ou afastada.


func _ready() -> void:
	resized.connect(_keep_base_in_place)
	_keep_base_in_place()


func _process(_delta: float) -> void:
	var camera := get_viewport().get_camera_2d()
	if camera != null:
		scale = Vector2.ONE / camera.zoom


## A base do nome fica parada sobre a cabeça enquanto o tamanho muda.
func _keep_base_in_place() -> void:
	pivot_offset = Vector2(size.x / 2.0, size.y)
