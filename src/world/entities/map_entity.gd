class_name MapEntity
extends Node2D
## Base do que uma campanha coloca em um mapa.
##
## Quando usada, avisa a história ou publica um pedido; não executa a ação por conta própria.

const _FADE_DURATION := 0.5

## Verdadeiro desde que começou a sumir.
var is_leaving := false


## Prepara a entidade com sua definição na campanha. Chamado antes de entrar na cena.
func setup(_definition: Dictionary, _story: Story) -> void:
	pass


## Surge aos poucos, quando a história a traz com o grupo já no mapa.
func appear() -> void:
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, _FADE_DURATION)


## Some aos poucos e sai de cena. Ninguém mais consegue usá-la nesse tempo.
func leave() -> void:
	is_leaving = true
	for area: Area2D in find_children("*", "Area2D"):
		if area is Interactable:
			area.is_enabled = false
		else:
			area.set_deferred(&"monitoring", false)
	var tween := create_tween()
	tween.tween_property(self, "modulate:a", 0.0, _FADE_DURATION)
	tween.tween_callback(queue_free)
