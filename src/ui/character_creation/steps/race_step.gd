class_name RaceStep
extends RowStep
## Etapa da raça. A raça em destaque já é aplicada, para aparecer na prévia.

var _description_label: Label
var _traits_label: Label
var _bonus_label: Label


func _ready() -> void:
	for race in CharacterCatalog.RACES:
		_add_row(race.display_name)
	_description_label = _add_label(&"InkLabel")
	_traits_label = _add_label(&"InkLabel")
	_bonus_label = _add_label(&"InkStrongLabel")
	_select(CharacterCatalog.RACES.find(sheet.race))


func get_title() -> String:
	return "Raça"


func _on_selected(index: int) -> void:
	sheet.race = CharacterCatalog.RACES[index]
	_description_label.text = sheet.race.description
	_traits_label.text = sheet.race.traits
	_bonus_label.text = sheet.race.get_bonus_text()
