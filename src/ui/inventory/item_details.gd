class_name ItemDetails
extends DetailsBox
## Tudo o que se sabe de um item: o tipo, a raridade, o que as regras dizem e o que muda em quem o
## equipar.


## Com `hero`, compara com o que ele já usa e avisa o que ele não sabe usar. `is_short` deixa espaço
## para as ações.
func show_item(item: Item, hero: Hero = null, charges := 0, is_short := false) -> void:
	clear()
	add_title(item.name)
	add_kind(ItemTexts.get_kind(item))
	if not is_short:
		add_text(item.description)
		for line in ItemTexts.describe(item):
			add_fact(line)
	if item.charges > 0:
		add_fact("Usos: %d de %d" % [charges, item.charges])
	if hero != null and item.is_equipment():
		_compare(hero, item, is_short)
	if not is_short:
		add_note(ItemTexts.describe_cost(item))


func _compare(hero: Hero, item: Item, is_short: bool) -> void:
	var changes := ItemTexts.compare(hero, item)
	if not changes.is_empty() and not is_short:
		add_title("Com ele equipado", 20)
	for change in changes:
		var label := _add(change.text, &"InkStrongLabel", TEXT_SIZE)
		if change.change > 0.0:
			label.text += "  melhor"
			label.add_theme_color_override("font_color", ItemTexts.BETTER_COLOR)
		elif change.change < 0.0:
			label.text += "  pior"
			label.add_theme_color_override("font_color", ItemTexts.WORSE_COLOR)
	for warning in ItemTexts.list_warnings(hero, item):
		add_warning(warning)
