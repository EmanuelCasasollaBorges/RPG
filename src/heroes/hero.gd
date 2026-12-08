class_name Hero
extends RefCounted
## Um personagem durante a partida: a ficha e o que muda nela enquanto se joga.
##
## Começa como a ficha gravada e termina com a aventura. Nada aqui volta para o arquivo do
## personagem.

## Descansos, com as regras do SRD, p. 87. Quem os autoriza é a campanha.
const SHORT_REST := "short"
const LONG_REST := "long"
const RESTS: Array[String] = [SHORT_REST, LONG_REST]

## Exaustão de quem voltou da morte porque o grupo preferiu seguir.
const _DEATH_EXHAUSTION := 1

var sheet: CharacterSheet
var vitality: Vitality
## O que carrega, além do que está em `sheet.equipment`.
var pack := Inventory.new()
## Dados de vida já gastos em descansos curtos.
var spent_hit_dice := 0


func _init(hero_sheet: CharacterSheet) -> void:
	sheet = hero_sheet
	vitality = Vitality.for_sheet(sheet)
	for item_id in sheet.character_class.starting_items:
		pack.add(item_id, sheet.character_class.starting_items[item_id])


## Fim de uma luta. Até existir o descanso, quem caiu acorda com 1 ponto, e quem morreu volta com
## mais um nível de exaustão.
func leave_battle() -> void:
	if vitality.is_dead:
		vitality.revive()
		vitality.conditions.exhaustion += _DEATH_EXHAUSTION
	else:
		vitality.settle()


func get_hit_dice_left() -> int:
	return maxi(sheet.level - spent_hit_dice, 0)


## Verdadeiro se o descanso recuperaria algo.
func needs_rest(kind: String) -> bool:
	if vitality.is_dead:
		return false
	if kind == SHORT_REST:
		return _is_hit_die_worth()
	return (
		vitality.hit_points < vitality.max_hit_points or spent_hit_dice > 0
		or vitality.conditions.exhaustion > 0
	)


## Gasta dados de vida enquanto eles não forem desperdiçados. `roll_id` identifica o descanso.
## Retorna os pontos recuperados.
func take_short_rest(roller: DiceRoller, roll_id: String, player: int) -> int:
	var healed := 0
	var bonus := sheet.get_modifier(Attributes.CONSTITUTION)
	while _is_hit_die_worth():
		var dice := DiceExpression.new(1, sheet.character_class.hit_die, bonus)
		var request := DiceRequest.new(
			"%s/%d/%d" % [roll_id, player, spent_hit_dice], dice, sheet.character_name, player
		)
		request.purpose = "Dado de vida"
		healed += vitality.heal(maxi(roller.roll(request).total, 0))
		spent_hit_dice += 1
	return healed


## Recupera a vida inteira, metade dos dados de vida e um nível de exaustão.
func take_long_rest() -> int:
	var healed := 0
	if not vitality.is_dead:
		vitality.conditions.exhaustion = maxi(vitality.conditions.exhaustion - 1, 0)
		healed = vitality.heal(vitality.max_hit_points)
	@warning_ignore("integer_division")
	spent_hit_dice = maxi(spent_hit_dice - maxi(sheet.level / 2, 1), 0)
	return healed


## Perto do máximo, o dado rende mais na próxima vez.
func _is_hit_die_worth() -> bool:
	if vitality.is_dead or get_hit_dice_left() == 0:
		return false
	var bonus := sheet.get_modifier(Attributes.CONSTITUTION)
	var average := maxi(sheet.character_class.get_hit_points_per_level() + bonus, 1)
	var missing := vitality.max_hit_points - vitality.hit_points
	return missing > 0 and (missing >= average or vitality.hit_points <= missing * 2)


## O que muda durante a partida, só com dados simples.
func to_dict() -> Dictionary:
	return {
		"vitality": vitality.to_dict(), "spent_hit_dice": spent_hit_dice,
		"equipment": sheet.equipment.to_dict(), "pack": pack.to_dict(),
	}


func load_dict(data: Dictionary) -> void:
	sheet.equipment.load_dict(data.equipment)
	pack.load_dict(data.pack)
	vitality.load_dict(data.vitality)
	spent_hit_dice = data.spent_hit_dice
