class_name AttributesStep
extends RowStep
## Etapa dos atributos. No conjunto padrão, esquerda e direita trocam valores entre os atributos; na
## compra, gastam e devolvem pontos. As duas formas ficam na primeira linha.

const _VALUE_WIDTH := 24.0
const _MODE_WIDTH := 84.0
## Linha do primeiro atributo.
const _FIRST_ATTRIBUTE := 1

var _is_standard := true
var _detail_label: Label


func _ready() -> void:
	# Uma ficha nova já começa completa, com os maiores valores nos atributos da classe.
	if sheet.get_points_left() == Attributes.TOTAL_POINTS:
		sheet.apply_standard_set()
	_is_standard = sheet.has_standard_set()
	_add_row("Valores")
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
	if index < _FIRST_ATTRIBUTE:
		_change_mode()
	elif _is_standard:
		sheet.swap_attribute(_get_attribute(index), step)
	elif step > 0:
		sheet.raise_attribute(_get_attribute(index))
	else:
		sheet.lower_attribute(_get_attribute(index))
	_refresh()
	changed.emit()


func _change_mode() -> void:
	_is_standard = not _is_standard
	if _is_standard:
		sheet.apply_standard_set()


func _get_attribute(index: int) -> String:
	return Attributes.ALL[index - _FIRST_ATTRIBUTE]


func _refresh() -> void:
	_rows[0].set_value("Padrão" if _is_standard else _get_points_text(), _MODE_WIDTH)
	_detail_label.text = (
		_get_mode_detail() if _cursor == 0 else _get_detail(_get_attribute(_cursor))
	)
	for index in range(_FIRST_ATTRIBUTE, _rows.size()):
		var attribute := _get_attribute(index)
		_rows[index].set_value(str(sheet.get_base_attribute(attribute)), _VALUE_WIDTH)
		_rows[index].set_total("%+d" % sheet.get_modifier(attribute))


func _get_points_text() -> String:
	var left := sheet.get_points_left()
	return "1 ponto" if left == 1 else "%d pontos" % left


func _get_mode_detail() -> String:
	if _is_standard:
		return "Distribua 15, 14, 13, 12, 10 e 8, ou compre valores com pontos."
	return "Compre valores de 8 a 15. Os últimos custam mais."


func _get_detail(attribute: String) -> String:
	var summary := "Com a raça: %d (%+d)." % [
		sheet.get_attribute(attribute), sheet.get_modifier(attribute)
	]
	var value := sheet.get_base_attribute(attribute)
	if not _is_standard and value < Attributes.MAX_VALUE:
		summary += " Custa %d." % Attributes.get_raise_cost(value)
	return "%s\n%s" % [summary, Attributes.DESCRIPTIONS[attribute]]
