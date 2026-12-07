class_name Lamp
extends PointLight2D
## Luz de uma janela, porta ou fogueira. A cena guarda a intensidade que ela tem à noite.

@onready var _night_energy := energy
@onready var _glow: Sprite2D = $Glow


## Ajusta a luz, de 0, apagada, a 1, como à noite.
func set_level(level: float) -> void:
	energy = _night_energy * level
	enabled = level > 0.0
	_glow.modulate.a = level
