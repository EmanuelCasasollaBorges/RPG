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

## Gramas que se carrega para cada ponto de Força: 15 libras (SRD, p. 79).
const LOAD_PER_STRENGTH := 15 * 500

## Exaustão de quem voltou da morte porque o grupo preferiu seguir.
const _DEATH_EXHAUSTION := 1
const _ARCANE_RECOVERY := "arcane_recovery"

var sheet: CharacterSheet
var vitality: Vitality
## O que carrega, além do que está em `sheet.equipment`.
var pack := Inventory.new()
## Dados de vida já gastos em descansos curtos.
var spent_hit_dice := 0
var magic: Spellcasting
var talent_uses: TalentUses
## Luz forte que carrega, ou vazio: `source` é a magia ou o item, `radius`, o raio em pés, e
## `duration`, até quando dura.
var light: Dictionary = {}

## Último nível cujos ganhos já recebeu. Com 0, ainda não escolheu nem os do primeiro.
var _grown_level := 0


func _init(hero_sheet: CharacterSheet) -> void:
	sheet = hero_sheet
	vitality = Vitality.for_sheet(sheet)
	magic = Spellcasting.new(sheet)
	if not sheet.continuation.is_empty():
		magic.load_dict(sheet.continuation.magic)
		_grown_level = sheet.level
	talent_uses = TalentUses.new(sheet)
	for item_id in sheet.character_class.starting_items:
		pack.add(item_id, sheet.character_class.starting_items[item_id])
	_refresh_gear()


## Ficha para outra campanha. Recursos e tesouros pertencem à aventura concluída.
func create_continuation() -> CharacterSheet:
	var copy := sheet.create_copy()
	copy.id = ""
	copy.hit_points = copy.get_max_hit_points()
	var known_magic := magic.to_dict()
	known_magic.spent = []
	known_magic.concentration = {}
	known_magic.can_change = true
	copy.continuation = {"growth": copy.growth.to_dict(), "magic": known_magic}
	return copy


## Nível cujos ganhos esperam por ele, ou 0 se não houver. Os do primeiro vêm no começo da aventura.
func get_next_level() -> int:
	var next := _grown_level + 1
	if next <= sheet.level:
		return next
	var limit := mini(Progression.get_level_for(sheet.experience), TalentSchema.READY_LEVELS)
	return next if next <= limit else 0


## Plano do próximo nível, com as sugestões escolhidas, ou `null` se não houver nenhum.
func plan_level() -> LevelPlan:
	var next := get_next_level()
	return null if next == 0 else LevelPlan.new(self, next)


## Recebe o que o plano traz. Retorna o que falta escolher, ou vazio se ele foi aplicado.
func grow(plan: LevelPlan) -> String:
	if plan == null or plan.level != get_next_level():
		return "Esse nível não está esperando."
	var problem := plan.find_problem()
	if not problem.is_empty():
		return problem
	sheet.level = maxi(sheet.level, plan.level)
	_grown_level = plan.level
	for talent in plan.talents:
		sheet.growth.talents.append(talent.id)
		sheet.growth.armor_proficiencies.append_array(talent.armor)
	for choice in plan.choices:
		_apply_choice(choice)
	magic.prepare_suggested()
	vitality.grow(sheet.get_max_hit_points())
	return ""


## Recebe todos os níveis que esperam, com as sugestões.
func grow_alone() -> void:
	while get_next_level() > 0:
		grow(plan_level())


func _apply_choice(choice: Dictionary) -> void:
	match choice.kind:
		TalentSchema.STYLE:
			sheet.growth.style = choice.picks[0]
		TalentSchema.EXPERTISE:
			sheet.growth.expertise.append_array(choice.picks)
		TalentSchema.ATTRIBUTE:
			for attribute: String in choice.picks:
				var increases := sheet.growth.increases
				increases[attribute] = increases.get(attribute, 0) + 1
		TalentSchema.CANTRIPS:
			magic.cantrips.append_array(choice.picks)
		TalentSchema.BOOK:
			magic.book.append_array(choice.picks)
		TalentSchema.RACE_CANTRIP:
			magic.race_cantrip = choice.picks[0]


func get_armor_class() -> int:
	return sheet.get_armor_class() + vitality.boons.get_armor_bonus(sheet.is_unarmored())


## Peso do que carrega e veste, em gramas.
func get_load() -> int:
	return pack.get_weight() + sheet.equipment.get_weight()


func get_capacity() -> int:
	return sheet.get_attribute(Attributes.STRENGTH) * LOAD_PER_STRENGTH


## Quantos tem do item, contando o que está em uso.
func count_item(item_id: String) -> int:
	return pack.count(item_id) + sheet.equipment.get_items().filter(
		func(item: Item) -> bool: return item.id == item_id
	).size()


## Verdadeiro se leva uma das ferramentas de `D20Test`.
func has_tool(tool: String) -> bool:
	return pack.find_tool(tool) >= 0


func find_class_problem(item: Item) -> String:
	if item.classes.is_empty() or sheet.character_class.id in item.classes:
		return ""
	return "%s não sabe usar isso." % sheet.character_class.display_name


## Explica por que o item não pode ser equipado, ou retorna vazio. Quem não domina a armadura ou a
## arma pode usá-la, mas luta pior. Sem `slot`, vale o melhor lugar.
func find_equip_problem(item: Item, slot := "") -> String:
	if not item.is_equipment():
		return "Não é de equipar."
	var problem := find_class_problem(item)
	if not problem.is_empty():
		return problem
	return sheet.equipment.find_problem(item, _choose_slot(item, slot))


## Equipa o item do espaço da mochila, já conferido. O que sair do lugar volta para ela.
func equip(index: int, slot := "") -> void:
	var item := pack.get_item(index)
	var chosen := _choose_slot(item, slot)
	for removed in sheet.equipment.put(chosen, pack.take(index)):
		pack.add_stack(removed)
	_refresh_gear()
	if not sheet.is_unarmored():
		_drop_unarmored_boons()


## Ficha de como ficaria com o item equipado, para comparar. Não muda nada.
func preview(item: Item, slot := "") -> CharacterSheet:
	var copy := sheet.create_copy()
	copy.equipment.put(_choose_slot(item, slot), Inventory.create_stack(item.id))
	return copy


func unequip(slot: String) -> void:
	pack.add_stack(sheet.equipment.take(slot))
	_refresh_gear()


func _choose_slot(item: Item, slot: String) -> String:
	return sheet.equipment.choose_slot(item) if slot.is_empty() else slot


## Vestir uma armadura encerra a magia que protegia quem não tinha nenhuma.
func _drop_unarmored_boons() -> void:
	var boons := vitality.boons
	for key: String in boons.get_all().keys():
		if boons.get_all()[key].fields.unarmored:
			boons.remove(key)


## Defesas que vêm do que se veste.
func _refresh_gear() -> void:
	vitality.defenses = Defenses.for_sheet(sheet)
	vitality.conditions.immunities = sheet.equipment.list_all("condition_immunities")
	for condition in vitality.conditions.immunities:
		vitality.conditions.remove_all(condition)


## Fim de uma luta. Até existir o descanso, quem caiu acorda com 1 ponto, e quem morreu volta com
## mais um nível de exaustão.
func leave_battle() -> void:
	end_spells(SpellLife.Moment.BATTLE_END)
	if vitality.is_dead:
		vitality.revive()
		vitality.conditions.exhaustion += _DEATH_EXHAUSTION
	else:
		vitality.settle()


## Acende uma luz no lugar da que houver.
func carry_light(source: String, radius: int, duration: String) -> void:
	light = {"source": source, "radius": radius, "duration": duration}


func get_hit_dice_left() -> int:
	return maxi(sheet.level - spent_hit_dice, 0)


## Verdadeiro se o descanso recuperaria algo.
func needs_rest(kind: String) -> bool:
	if vitality.is_dead:
		return false
	if is_drained(kind):
		return true
	if kind == SHORT_REST:
		return is_hit_die_worth()
	return (
		vitality.hit_points < vitality.max_hit_points or spent_hit_dice > 0
		or vitality.conditions.exhaustion > 0
	)


## Verdadeiro se o descanso devolveria espaços de magia ou usos de talentos.
func is_drained(kind: String) -> bool:
	if talent_uses.needs_rest(kind == LONG_REST):
		return true
	return magic.has_spent_slots() if kind == LONG_REST else _can_recover_slots()


## O tempo passa para quem não precisava descansar, mas esperou os outros.
func wait_rest(kind: String) -> void:
	if kind == LONG_REST:
		end_spells(SpellLife.Moment.LONG_REST)
		magic.can_change = true
	else:
		end_spells(SpellLife.Moment.SHORT_REST)


## Começa uma hora de pausa: acabam as magias curtas e voltam os talentos que ela devolve. Os dados de
## vida e a Recuperação Arcana são escolhas, feitas depois.
func begin_short_rest() -> void:
	end_spells(SpellLife.Moment.SHORT_REST)
	vitality.wards.clear()
	# O dia não acabou: a Recuperação Arcana só volta com o descanso longo.
	talent_uses.recover(false)


## Explica por que não dá para gastar um dado de vida, ou retorna vazio.
func find_hit_die_problem() -> String:
	if vitality.is_dead:
		return "Não há o que curar."
	if get_hit_dice_left() == 0:
		return "Os dados de vida acabaram."
	if vitality.hit_points >= vitality.max_hit_points:
		return "A vida já está cheia."
	return ""


## O que um dado de vida cura: o da classe mais a Constituição.
func get_hit_die() -> DiceExpression:
	return DiceExpression.new(
		1, sheet.character_class.hit_die, sheet.get_modifier(Attributes.CONSTITUTION)
	)


## Gasta um dado de vida, já conferido. `roll_id` identifica o descanso. Retorna `natural`, o número do
## dado, e `amount`, os pontos recuperados.
func spend_hit_die(roller: DiceRoller, roll_id: String, player: int) -> Dictionary:
	var request := DiceRequest.new(
		"%s/%d/%d" % [roll_id, player, spent_hit_dice], get_hit_die(), sheet.character_name, player
	)
	request.purpose = "Dado de vida"
	spent_hit_dice += 1
	var result := roller.roll(request)
	return {"natural": result.dice[0], "amount": vitality.heal(maxi(result.total, 0))}


## Soma dos níveis dos espaços que a Recuperação Arcana devolve neste descanso, ou 0.
func get_recovery_budget() -> int:
	return ceili(sheet.level / 2.0) if _can_recover_slots() else 0


## Devolve os espaços desses níveis, já conferidos, e gasta a Recuperação Arcana do dia.
func recover_slots(levels: Array[int]) -> void:
	if levels.is_empty():
		return
	talent_uses.spend(_ARCANE_RECOVERY)
	for level in levels:
		magic.recover_slot(level)


## Uma hora de pausa com as sugestões: gasta dados de vida enquanto eles não forem desperdiçados e
## recupera os maiores espaços. Retorna os pontos recuperados.
func take_short_rest(roller: DiceRoller, roll_id: String, player: int) -> int:
	var healed := 0
	begin_short_rest()
	recover_slots(magic.suggest_recovery(get_recovery_budget()))
	while is_hit_die_worth():
		healed += spend_hit_die(roller, roll_id, player).amount
	return healed


## Uma noite de sono: recupera a vida inteira, metade dos dados de vida, os espaços de magia, os
## talentos e, para quem comeu, um nível de exaustão. As magias podem ser preparadas de novo.
func take_long_rest(has_eaten := true) -> int:
	var healed := 0
	end_spells(SpellLife.Moment.LONG_REST)
	vitality.lose_temporary()
	vitality.wards.clear()
	talent_uses.recover(true)
	magic.recover_all()
	magic.can_change = true
	if not vitality.is_dead:
		if has_eaten:
			vitality.conditions.exhaustion = maxi(vitality.conditions.exhaustion - 1, 0)
		healed = vitality.heal(vitality.max_hit_points)
	spent_hit_dice -= count_dice_back()
	return healed


## Dados de vida que uma noite devolve: metade do total, ao menos um.
func count_dice_back() -> int:
	@warning_ignore("integer_division")
	return mini(maxi(sheet.level / 2, 1), spent_hit_dice)


## Encerra as magias que não passam desse momento. Nenhuma concentração passa de uma luta ou de um
## descanso.
func end_spells(moment: SpellLife.Moment) -> void:
	SpellLife.expire(vitality.boons, moment)
	if moment != SpellLife.Moment.MAP_CHANGE or _has_ended(moment):
		magic.concentration = {}
	if not light.is_empty() and SpellLife.ends_at(light.duration, moment):
		light = {}


## Verdadeiro se a magia em que se concentra não passa desse momento.
func _has_ended(moment: SpellLife.Moment) -> bool:
	return not magic.concentration.is_empty() and SpellLife.ends_at(
		SpellCatalog.find(magic.concentration.spell).duration, moment
	)


func _can_recover_slots() -> bool:
	return (
		sheet.growth.has(_ARCANE_RECOVERY) and magic.has_spent_slots()
		and talent_uses.find_problem(_ARCANE_RECOVERY).is_empty()
	)


## Sugestão de gastar mais um dado. Perto do máximo, ele rende mais na próxima vez.
func is_hit_die_worth() -> bool:
	if not find_hit_die_problem().is_empty():
		return false
	var bonus := sheet.get_modifier(Attributes.CONSTITUTION)
	var average := maxi(sheet.character_class.get_hit_points_per_level() + bonus, 1)
	var missing := vitality.max_hit_points - vitality.hit_points
	return missing >= average or vitality.hit_points <= missing * 2


## O herói inteiro, só com dados simples. A ficha vai junto: a aventura não depende do arquivo do
## personagem.
func to_dict() -> Dictionary:
	return {
		"sheet": sheet.to_dict(), "vitality": vitality.to_dict(), "spent_hit_dice": spent_hit_dice,
		"equipment": sheet.equipment.to_dict(), "pack": pack.to_dict(),
		"level": sheet.level, "experience": sheet.experience, "grown_level": _grown_level,
		"growth": sheet.growth.to_dict(), "magic": magic.to_dict(),
		"talent_uses": talent_uses.to_dict(), "light": light.duplicate(),
	}


## Volta ao que era, com a mesma ficha.
func load_dict(data: Dictionary) -> void:
	sheet.equipment.load_dict(data.equipment)
	pack.load_dict(data.pack)
	sheet.level = data.level
	sheet.experience = data.experience
	_grown_level = data.grown_level
	sheet.growth.load_dict(data.growth)
	magic.load_dict(data.magic)
	talent_uses.load_dict(data.talent_uses)
	light = data.light.duplicate()
	_refresh_gear()
	vitality.grow(sheet.get_max_hit_points())
	vitality.load_dict(data.vitality)
	spent_hit_dice = data.spent_hit_dice
