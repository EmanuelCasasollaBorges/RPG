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

@export_group("Regras")
## Um dos tamanhos de `BodySize`.
@export var size := "medium"
## Deslocamento por rodada, em pés.
@export var speed := 30
@export var skill_proficiencies: Array[String]
@export var weapon_proficiencies: Array[String]
## Vida a mais por nível.
@export var extra_hit_points: int
## Contra o que resiste com vantagem: `poison`, `charm` ou `fear`.
@export var saving_throw_advantages: Array[String]
## Tipos de dano recebidos pela metade.
@export var damage_resistances: Array[String]
## Rola de novo um 1 natural em testes, resistências e ataques.
@export var is_lucky: bool
## Magia nenhuma o faz dormir.
@export var is_sleepless: bool
## Classe de quem sabe um truque, e o atributo com que o usa. Vazio, se não souber nenhum.
@export var cantrip_class: String
@export var cantrip_attribute: String
## A armadura pesada não atrasa.
@export var is_sturdy: bool
## Passa pelo espaço de uma criatura maior.
@export var is_nimble: bool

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
