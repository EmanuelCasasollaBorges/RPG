class_name Hero
extends RefCounted
## Um personagem durante a partida: a ficha e o que muda nela enquanto se joga.
##
## Começa como a ficha gravada e termina com a aventura. Nada aqui volta para o arquivo do
## personagem.

## Exaustão de quem voltou da morte porque o grupo preferiu seguir.
const _DEATH_EXHAUSTION := 1

var sheet: CharacterSheet
var vitality: Vitality


func _init(hero_sheet: CharacterSheet) -> void:
	sheet = hero_sheet
	vitality = Vitality.for_sheet(sheet)


## Fim de uma luta. Até existir o descanso, quem caiu acorda com 1 ponto, e quem morreu volta com
## mais um nível de exaustão.
func leave_battle() -> void:
	if vitality.is_dead:
		vitality.revive()
		vitality.conditions.exhaustion += _DEATH_EXHAUSTION
	else:
		vitality.settle()


## O que muda durante a partida, só com dados simples.
func to_dict() -> Dictionary:
	return {"vitality": vitality.to_dict()}


func load_dict(data: Dictionary) -> void:
	vitality.load_dict(data.vitality)
