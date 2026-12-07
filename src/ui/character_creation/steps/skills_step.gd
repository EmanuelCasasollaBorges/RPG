class_name SkillsStep
extends RowStep
## Etapa das perícias: marca, entre as da classe, aquelas em que o herói é treinado.

const _MARK := "◆ %s"
const _EMPTY_MARK := "◇ %s"

var _skills: Array[String] = []
var _heading_label: Label
var _detail_label: Label


func _ready() -> void:
	_skills = sheet.get_skill_choices()
	_heading_label = _add_label(&"InkStrongLabel")
	var list := _add_scrolling_list()
	for index in _skills.size():
		_add_row("", list).clicked.connect(_toggle.bind(index))
	_detail_label = _add_label(&"InkLabel")
	_detail_label.custom_minimum_size.y = 44.0
	_select(0)


func get_title() -> String:
	return "Perícias"


func get_problem() -> String:
	return sheet.get_skills_problem()


func get_advance_text() -> String:
	if sheet.get_skills_left() == 0:
		return "Continuar"
	return "Desmarcar" if sheet.has_skill(_skills[_cursor]) else "Marcar"


## Enquanto faltar alguma, confirmar marca ou desmarca a perícia em destaque. Depois, avança.
func press() -> bool:
	if sheet.get_skills_left() == 0:
		return false
	_toggle(_cursor)
	return true


func _on_selected(_index: int) -> void:
	_refresh()


func _adjust(index: int, step: int) -> void:
	if step > 0:
		sheet.choose_skill(_skills[index])
	else:
		sheet.drop_skill(_skills[index])
	_refresh()
	changed.emit()


func _toggle(index: int) -> void:
	_adjust(index, -1 if sheet.has_skill(_skills[index]) else 1)


func _refresh() -> void:
	var left := sheet.get_skills_left()
	if left == 0:
		_heading_label.text = "Prontas. Esquerda desmarca."
	else:
		_heading_label.text = "Escolha %d" % left
	if left > 0 and not sheet.race.skill_proficiencies.is_empty():
		_heading_label.text += " (e já tem %s)" % Skills.join_names(sheet.race.skill_proficiencies)
	for index in _rows.size():
		var mark := _MARK if sheet.has_skill(_skills[index]) else _EMPTY_MARK
		_rows[index].set_title(mark % Skills.NAMES[_skills[index]])
	var skill := _skills[_cursor]
	_detail_label.text = "%s. %s" % [
		Attributes.NAMES[Skills.get_attribute(skill)], Skills.DESCRIPTIONS[skill]
	]
