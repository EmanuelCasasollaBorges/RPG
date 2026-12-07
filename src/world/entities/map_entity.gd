class_name MapEntity
extends Node2D
## Base do que uma campanha coloca em um mapa.
##
## Cada tipo publica um pedido quando é usado; não executa a ação por conta própria.


## Prepara a entidade com sua definição na campanha. Chamado antes de entrar na cena.
func setup(_definition: Dictionary, _campaign: Campaign) -> void:
	pass
