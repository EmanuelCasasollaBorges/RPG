class_name ReviewStep
extends CreationStep
## Resumo da ficha, usado para conferir antes de salvar e enquanto o jogador espera.

## Um passo no mapa do SRD, em pés, e o mesmo em metros, como nas mesas brasileiras.
const _FEET_PER_STEP := 5.0
const _METERS_PER_STEP := 1.5


func _ready() -> void:
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("v_separation", 0)
	add_child(grid)
	for attribute in Attributes.ALL:
		var label := Label.new()
		label.theme_type_variation = &"InkStrongLabel"
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		label.text = "%s %+d" % [
			Attributes.SHORT_NAMES[attribute], sheet.get_modifier(attribute)
		]
		grid.add_child(label)

	_add_label(&"InkStrongLabel").text = "Vida %d/%d   Armadura %d" % [
		sheet.hit_points, sheet.get_max_hit_points(), sheet.get_armor_class()
	]
	_add_label(&"InkLabel").text = (
		"Nível %d   Proficiência %+d\nDeslocamento %s m\nPercepção passiva %d" % [
			sheet.level, sheet.get_proficiency_bonus(), _get_speed_text(),
			D20Test.for_skill(sheet, Skills.PERCEPTION).get_passive_score(),
		]
	)
	_add_label(&"InkLabel").text = "Resiste com %s." % " e ".join(
		sheet.character_class.saving_throws.map(
			func(attribute: String) -> String: return Attributes.SHORT_NAMES[attribute]
		)
	)
	_add_label(&"InkLabel").text = "Perícias: %s.\nLeva %s." % [
		Skills.join_names(sheet.get_skills()),
		", ".join(sheet.equipment.get_items().map(
			func(item: Item) -> String: return item.name.to_lower()
		)),
	]


func get_title() -> String:
	return "Pronto!" if slot.sheet != null else "Resumo"


func get_advance_text() -> String:
	return "Salvar"


func _get_speed_text() -> String:
	var meters := sheet.get_speed() / _FEET_PER_STEP * _METERS_PER_STEP
	return String.num(meters, 1).replace(".", ",").trim_suffix(",0")
