@abstract
class_name BattleAim
extends RefCounted
## Escolha, no mapa, do que falta a um comando: uma casa, alguém ou vários. Não desenha nada e não
## executa nada.

## Casa apontada.
var cursor := Vector2i.ZERO

var _battle: Battle
var _actor: Combatant
## Opção do menu que abriu a escolha, como em `BattleMenu`.
var _option: Dictionary


func _init(battle: Battle, option: Dictionary) -> void:
	_battle = battle
	_actor = battle.get_current()
	_option = option
	cursor = _actor.cell


## A escolha que a opção pede.
static func create(battle: Battle, option: Dictionary) -> BattleAim:
	if option.has("moves"):
		return MoveAim.new(battle, option)
	if option.has("aims"):
		return AreaAim.new(battle, option)
	return TargetAim.new(battle, option)


## Anda uma casa ou passa a outro alvo.
@abstract func step(direction: Vector2i) -> void


## Aponta uma casa com o mouse. Retorna `false` se não houver o que escolher nela.
@abstract func point_at(cell: Vector2i) -> bool


## Comando pronto, ou vazio se ainda faltar algo ou se não for possível.
@abstract func confirm() -> Dictionary


## Desfaz a última escolha. Retorna `false` se não houver nenhuma, para voltar ao menu.
func undo() -> bool:
	return false


## O que mostrar: `title`, `text`, `problem`, `marks`, com um texto curto sobre cada um, e `highlight`,
## como em `BattleHud.highlight_changed`.
@abstract func describe() -> Dictionary


func _step_cursor(direction: Vector2i) -> void:
	var area := _battle.grid.area
	cursor = (cursor + direction).clamp(area.position, area.end - Vector2i.ONE)


static func _get_names(combatants: Array) -> String:
	return BattleTexts.join(
		combatants.map(func(one: Combatant) -> String: return one.name)
	)
