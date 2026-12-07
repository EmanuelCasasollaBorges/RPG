class_name CharacterClass
extends Resource
## Classe jogável. Os textos ficam em arquivos `.tres`.

## Identificador gravado nas fichas. Não deve mudar depois de publicado.
@export var id: String
@export var display_name: String
@export_multiline var description: String
## Características marcantes, em uma frase curta.
@export_multiline var traits: String
## Atributos mais importantes para a classe.
@export var key_attributes: Array[String]

@export_group("Aparência")
## Bloco da classe nas imagens de roupa e de equipamento.
@export var sprite_row: int


## Atributos principais em texto, como "Força e Constituição".
func get_key_attributes_text() -> String:
	var names := PackedStringArray()
	for attribute in key_attributes:
		names.append(Attributes.NAMES[attribute])
	return " e ".join(names)
