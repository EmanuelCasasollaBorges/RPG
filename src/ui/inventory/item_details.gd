class_name ItemDetails
extends VBoxContainer
## Tudo o que se sabe de um item: o tipo, a raridade, o que as regras dizem e o que muda em quem o
## equipar.

const _TEXT_SIZE := 19


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override("separation", 3)


func clear() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()


func show_text(title: String, text := "") -> void:
	clear()
	_add(title, &"InkTitleLabel", 24)
	if not text.is_empty():
		_add(text, &"InkLabel", _TEXT_SIZE)


## Com `hero`, compara com o que ele já usa e avisa o que ele não sabe usar. `is_short` deixa espaço
## para as ações.
func show_item(item: Item, hero: Hero = null, charges := 0, is_short := false) -> void:
	clear()
	_add(item.name, &"InkTitleLabel", 24)
	_add(ItemTexts.get_kind(item), &"InkStrongLabel", 18)
	if not is_short:
		_add(item.description, &"InkLabel", _TEXT_SIZE)
		for line in ItemTexts.describe(item):
			_add("• %s" % line, &"InkStrongLabel", _TEXT_SIZE)
	if item.charges > 0:
		_add("• Usos: %d de %d" % [charges, item.charges], &"InkStrongLabel", _TEXT_SIZE)
	if hero != null and item.is_equipment():
		_compare(hero, item, is_short)
	if not is_short:
		_add(ItemTexts.describe_cost(item), &"InkLabel", 18)


func _compare(hero: Hero, item: Item, is_short: bool) -> void:
	var changes := ItemTexts.compare(hero, item)
	if not changes.is_empty() and not is_short:
		_add("Com ele equipado", &"InkTitleLabel", 20)
	for change in changes:
		var label := _add(change.text, &"InkStrongLabel", _TEXT_SIZE)
		if change.change > 0.0:
			label.text += "  melhor"
			label.add_theme_color_override("font_color", ItemTexts.BETTER_COLOR)
		elif change.change < 0.0:
			label.text += "  pior"
			label.add_theme_color_override("font_color", ItemTexts.WORSE_COLOR)
	for warning in ItemTexts.list_warnings(hero, item):
		_add(warning, &"WarningLabel", 18)


func _add(text: String, style: StringName, font_size: int) -> Label:
	var label := Label.new()
	label.theme_type_variation = style
	label.add_theme_font_size_override("font_size", font_size)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.text = text
	add_child(label)
	return label
