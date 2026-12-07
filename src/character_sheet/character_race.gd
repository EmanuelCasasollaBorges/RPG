class_name CharacterRace
extends Resource
## Raça jogável. Os textos e bônus ficam em arquivos `.tres`.

## Identificador gravado nas fichas. Não deve mudar depois de publicado.
@export var id: String
@export var display_name: String
@export_multiline var description: String
## Características marcantes, em uma frase curta.
@export_multiline var traits: String
## Valor somado a cada atributo.
@export var attribute_bonuses: Dictionary[String, int]

@export_group("Aparência")
## Bloco da raça na imagem de cabeças.
@export var sprite_row: int
## Quantos pixels o personagem é mais baixo que um humano.
@export var height_reduction: int


func get_bonus(attribute: String) -> int:
	return attribute_bonuses.get(attribute, 0)


## Bônus em texto, como "Destreza +2, Carisma +1".
func get_bonus_text() -> String:
	if Attributes.ALL.all(func(attribute: String) -> bool: return get_bonus(attribute) == 1):
		return "Todos os atributos +1"
	var parts := PackedStringArray()
	for attribute in Attributes.ALL:
		if get_bonus(attribute) != 0:
			parts.append("%s %+d" % [Attributes.NAMES[attribute], get_bonus(attribute)])
	return ", ".join(parts)
