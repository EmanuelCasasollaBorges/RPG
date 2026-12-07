class_name Interactable
extends Area2D
## Torna algo utilizável pelos personagens que chegarem perto.
##
## Não sabe o que acontece depois: quem o possui reage a `interacted`.

## Um jogador usou isto. `from` é a posição global do personagem dele.
signal interacted(slot: PlayerSlot, from: Vector2)
## Passou a ser, ou deixou de ser, o alvo de alguém.
signal targeted_changed(is_targeted: bool)

## O que se faz, como em "Falar com Ana".
var action: String

var _interactors: Array[Interactor] = []


func interact(slot: PlayerSlot, from: Vector2) -> void:
	interacted.emit(slot, from)


## Chamado pelo `Interactor` que o escolheu como alvo.
func add_interactor(interactor: Interactor) -> void:
	_interactors.append(interactor)
	if _interactors.size() == 1:
		targeted_changed.emit(true)


## Chamado pelo `Interactor` que escolheu outro alvo.
func remove_interactor(interactor: Interactor) -> void:
	_interactors.erase(interactor)
	if _interactors.is_empty():
		targeted_changed.emit(false)
