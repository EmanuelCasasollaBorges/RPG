class_name ScreenFade
extends CanvasLayer
## Escurece e revela a tela em uma troca de mapa.

const _DURATION := 0.35

var _tween: Tween

@onready var _curtain: ColorRect = $Curtain


## Termina com a tela toda escura.
func cover() -> void:
	await _fade_to(1.0)


## Parte da tela escura e termina com ela visível.
func reveal() -> void:
	_curtain.modulate.a = 1.0
	await _fade_to(0.0)


func _fade_to(alpha: float) -> void:
	# Uma viagem pode começar enquanto a tela ainda clareia.
	if _tween != null:
		_tween.kill()
	_curtain.show()
	_tween = create_tween()
	_tween.tween_property(_curtain, "modulate:a", alpha, _DURATION)
	await _tween.finished
	_curtain.visible = alpha > 0.0
