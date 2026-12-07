class_name AppearanceStep
extends RowStep
## Etapa da aparência: esquerda e direita trocam cada opção.

const _VALUE_WIDTH := 82.0


func _ready() -> void:
	for option in CharacterAppearance.ALL:
		_add_row(CharacterAppearance.LABELS[option])
	_refresh()
	_select(0)


func get_title() -> String:
	return "Aparência"


func _adjust(index: int, step: int) -> void:
	sheet.appearance.cycle(CharacterAppearance.ALL[index], step)
	_refresh()
	changed.emit()


func _refresh() -> void:
	for index in _rows.size():
		var option := CharacterAppearance.ALL[index]
		_rows[index].set_value(sheet.appearance.get_choice_name(option), _VALUE_WIDTH)
		if sheet.appearance.has_color(option):
			_rows[index].set_swatch(sheet.appearance.get_color(option))
