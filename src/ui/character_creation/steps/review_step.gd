class_name ReviewStep
extends CreationStep
## Resumo da ficha, usado para conferir antes de salvar e enquanto o jogador espera.


func _ready() -> void:
	_add_label(&"InkLabel").text = (
		"Seu herói está pronto para a aventura." if slot.sheet != null
		else "Confira seu herói antes de salvar."
	)

	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("v_separation", 0)
	add_child(grid)
	for attribute in Attributes.ALL:
		var name_label := Label.new()
		name_label.theme_type_variation = &"InkStrongLabel"
		name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_label.text = Attributes.NAMES[attribute]
		grid.add_child(name_label)
		var value_label := Label.new()
		value_label.theme_type_variation = &"InkTitleLabel"
		value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		value_label.text = str(sheet.get_attribute(attribute))
		grid.add_child(value_label)


func get_title() -> String:
	return "Pronto!" if slot.sheet != null else "Resumo"


func get_advance_text() -> String:
	return "Salvar"
