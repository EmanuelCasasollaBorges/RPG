class_name RestTexts
## Textos sobre descansos: o que cada um recupera, o que custa e o que aconteceu.


static func get_title(kind: String) -> String:
	return "Descanso longo" if kind == Hero.LONG_REST else "Descanso curto"


## Quanto dura e quando acaba, como "9 horas, até as 6h do dia 2".
static func get_duration(story: Story, kind: String) -> String:
	var duration := story.resting.get_duration(kind)
	var text := TimeTexts.get_duration(duration)
	if story.campaign.clock == null:
		return text
	var end := Clock.new()
	end.now = story.clock.now + duration
	text += ", até as %s" % TimeTexts.get_hour(end.get_time_of_day())
	return text if end.get_day() == story.clock.get_day() else "%s do dia %d" % [text, end.get_day()]


## O que o descanso custa ao grupo. Vazio, se não custar nada.
static func get_cost(story: Story, kind: String) -> String:
	var place := story.resting.get_place()
	if kind == Hero.SHORT_REST:
		match story.resting.get_short_rests_left():
			0:
				return "É uma parada a mais."
			1:
				return "É o último antes da próxima noite de sono."
		return ""
	if story.resting.is_at_inn():
		return get_price(story)
	if place.get("meal", false):
		return "Há comida para todos."
	return "Cada pessoa come uma refeição. O grupo leva %d." % story.goods.count_food()


## A conta da hospedagem, com os motivos dos descontos.
static func get_price(story: Story) -> String:
	var resting := story.resting
	if resting.is_free():
		return "%s." % resting.get_place().free_text
	if resting.get_cost() == 0:
		return "De graça."
	var price := "%s por pessoa" % Purse.describe(resting.get_price())
	if story.heroes.size() > 1:
		price += ", %s ao todo" % Purse.describe(resting.get_cost())
	for rule: Dictionary in resting.list_price_rules():
		price += " (%s: %+d%%)" % [rule.text, rule.percent]
	return "%s. O grupo tem %s." % [price, Purse.describe(story.goods.purse.copper)]


## O que o descanso devolve a este herói, uma coisa por linha.
static func list_gains(hero: Hero, kind: String) -> Array[String]:
	var gains: Array[String] = []
	var talents := _list_talents(hero, kind)
	if kind == Hero.SHORT_REST:
		if hero.find_hit_die_problem().is_empty():
			gains.append("Até %s de vida" % _count_dice(hero.get_hit_dice_left()))
		if not talents.is_empty():
			gains.append("Volta: %s" % talents)
		if hero.get_recovery_budget() > 0:
			gains.append("Espaços de magia, até %s" % count_levels(hero.get_recovery_budget()))
		return gains
	if hero.vitality.hit_points < hero.vitality.max_hit_points:
		gains.append("Toda a vida")
	if hero.spent_hit_dice > 0:
		gains.append("%s de vida" % _count_dice(hero.count_dice_back()))
	if hero.magic.has_spent_slots():
		gains.append("Todos os espaços de magia")
	if not talents.is_empty():
		gains.append("Volta: %s" % talents)
	if hero.vitality.conditions.exhaustion > 0:
		gains.append("Um nível de exaustão a menos")
	return gains


## O que um herói recuperou, uma coisa por linha.
static func list_results(result: Dictionary) -> Array[String]:
	var lines: Array[String] = []
	if result.amount > 0:
		lines.append("+%d de vida" % result.amount)
	if result.has_power:
		lines.append("Magias e talentos de volta")
	if not result.food.is_empty():
		lines.append("Comeu: %s" % ItemCatalog.find(result.food).name)
	if lines.is_empty():
		lines.append("Nada recuperado")
	return lines


## Talentos gastos que o descanso devolve, como "Surto de Ação, Canalizar Divindade".
static func _list_talents(hero: Hero, kind: String) -> String:
	var names := PackedStringArray()
	for talent in hero.talent_uses.list_spent(kind == Hero.LONG_REST):
		names.append(talent.name)
	return ", ".join(names)


static func _count_dice(count: int) -> String:
	return "1 dado" if count == 1 else "%d dados" % count


## Espaços de magia que cabem em uma recuperação.
static func count_levels(budget: int) -> String:
	return "um de nível 1" if budget == 1 else "somar %d níveis" % budget
