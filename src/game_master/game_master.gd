class_name GameMaster
extends Node
## Contrato do mestre: quem conduz a aventura, seja por regras, seja por inteligência artificial.
##
## O mestre observa tudo o que acontece e age só pela `desk`, que confere cada pedido e o entrega
## ao módulo responsável. Trocar de mestre é trocar o script do nó `GameMaster` na cena `World`.

## A única porta do mestre para o jogo.
var desk: MasterDesk


func setup(master_desk: MasterDesk) -> void:
	desk = master_desk


## Chamado para cada evento, depois que a história já o levou em conta. Um mestre que precise de
## tempo para pensar pode responder mais tarde: a mesa confere os pedidos na hora em que chegam.
func observe(_event: GameEvent) -> void:
	pass
