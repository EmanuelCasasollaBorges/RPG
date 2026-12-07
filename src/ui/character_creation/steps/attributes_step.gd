class_name AttributesStep
extends RowStep
## Etapa dos atributos: esquerda e direita gastam e devolvem pontos.

const _VALUE_WIDTH := 24.0

var _points_label: Label
var _detail_label: Label


func _ready() -> void:
	_create_heading()
	for attribute in Attributes.ALL:
		_add_row(Attributes.NAMES[attribute])
	_detail_label = _add_label(&"InkLabel")
	_select(0)


func get_title() -> String:
	return "Atributos"


func get_problem() -> String:
	return sheet.get_attributes_problem()


func _on_selected(_index: int) -> void:
	_refresh()


func _adjust(index: int, step: int) -> void:
	var attribute := Attributes.ALL[index]
	if step > 0:
		sheet.raise_attribute(attribute)
	else:
		sheet.lower_attribute(attribute)
	_refresh()
	changed.emit()


func _create_heading() -> void:
	var heading := HBoxContainer.new()
	add_child(heading)
	_points_label = Label.new()
	_points_label.theme_type_variation = &"InkStrongLabel"
	_points_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.add_child(_points_label)
	var total_label := Label.new()
	total_label.theme_type_variation = &"InkLabel"
	total_label.text = "com a raça"
	heading.add_child(total_label)


func _refresh() -> void:
	_points_label.text = "Pontos: %d" % sheet.get_points_left()
	_detail_label.text = _get_detail(Attributes.ALL[_cursor])
	for index in _rows.size():
		var attribute := Attributes.ALL[index]
		_rows[index].set_value(str(sheet.get_base_attribute(attribute)), _VALUE_WIDTH)
		_rows[index].set_total(str(sheet.get_attribute(attribute)))


func _get_detail(attribute: String) -> String:
	var description := Attributes.DESCRIPTIONS[attribute]
	var value := sheet.get_base_attribute(attribute)
	if value >= Attributes.MAX_VALUE:
		return "%s\nEstá no máximo." % description
	var cost := Attributes.get_raise_cost(value)
	return description if cost == 1 else "%s\nSubir custa %d pontos." % [description, cost]
