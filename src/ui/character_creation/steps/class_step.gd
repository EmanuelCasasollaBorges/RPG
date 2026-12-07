class_name ClassStep
extends RowStep
## Etapa da classe. A classe em destaque já é aplicada, para aparecer na prévia.

var _description_label: Label
var _traits_label: Label
var _attributes_label: Label


func _ready() -> void:
	for character_class in CharacterCatalog.CLASSES:
		_add_row(character_class.display_name)
	_description_label = _add_label(&"InkLabel")
	_traits_label = _add_label(&"InkLabel")
	_attributes_label = _add_label(&"InkStrongLabel")
	_select(CharacterCatalog.CLASSES.find(sheet.character_class))


func get_title() -> String:
	return "Classe"


func _on_selected(index: int) -> void:
	sheet.character_class = CharacterCatalog.CLASSES[index]
	_description_label.text = sheet.character_class.description
	_traits_label.text = sheet.character_class.traits
	_attributes_label.text = "Valoriza %s" % sheet.character_class.get_key_attributes_text()
