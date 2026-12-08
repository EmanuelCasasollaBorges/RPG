class_name CharacterClass
extends Resource
## Classe jogável. Os textos e as proficiências ficam em arquivos `.tres`.

## Identificador gravado nas fichas. Não deve mudar depois de publicado.
@export var id: String
@export var display_name: String
@export_multiline var description: String
## Características marcantes, em uma frase curta.
@export_multiline var traits: String
## Atributos mais importantes para a classe.
@export var key_attributes: Array[String]

@export_group("Regras")
## Faces do dado de vida.
@export var hit_die: int
## Atributos em que a classe soma a proficiência para resistir.
@export var saving_throws: Array[String]
## Quantas perícias o jogador escolhe, e entre quais.
@export var skill_count: int
@export var skill_choices: Array[String]
## Categorias de `Armor`.
@export var armor_proficiencies: Array[String]
## `simple`, `martial` ou uma arma, como `rapier`.
@export var weapon_proficiencies: Array[String]
@export var tool_proficiencies: Array[String]

@export_group("Equipamento inicial")
## Itens que já começam na mão ou no corpo, pelos lugares de `Equipment`.
@export var starting_equipment: Dictionary[String, String]
## O que começa na mochila, com a quantidade de cada um.
@export var starting_items: Dictionary[String, int]

@export_group("Aparência")
## Bloco da classe nas imagens de roupa e de equipamento.
@export var sprite_row: int


## Vida ganha por nível depois do primeiro: a média do dado, arredondada para cima.
func get_hit_points_per_level() -> int:
	return floori(hit_die / 2.0) + 1


## Atributos principais em texto, como "Força e Constituição".
func get_key_attributes_text() -> String:
	var names := PackedStringArray()
	for attribute in key_attributes:
		names.append(Attributes.NAMES[attribute])
	return " e ".join(names)
