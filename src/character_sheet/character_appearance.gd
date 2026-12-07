class_name CharacterAppearance
extends RefCounted
## Escolhas visuais de um personagem.
##
## Cada opção guarda a posição da escolha na lista. Novas escolhas devem entrar no fim
## das listas, para não mudar a aparência de personagens já salvos.

const SKIN := "skin"
const HAIR_STYLE := "hair_style"
const HAIR_COLOR := "hair_color"
const BEARD := "beard"
const OUTFIT_COLOR := "outfit_color"

## Todas as opções, na ordem em que são exibidas.
const ALL: Array[String] = [SKIN, HAIR_STYLE, HAIR_COLOR, BEARD, OUTFIT_COLOR]

const LABELS: Dictionary[String, String] = {
	SKIN: "Pele",
	HAIR_STYLE: "Penteado",
	HAIR_COLOR: "Cabelo",
	BEARD: "Barba",
	OUTFIT_COLOR: "Roupa",
}

const _CHOICE_NAMES: Dictionary[String, Array] = {
	SKIN: ["Clara", "Rosada", "Dourada", "Morena", "Negra", "Retinta"],
	HAIR_STYLE: ["Curto", "Longo", "Moicano", "Careca"],
	HAIR_COLOR: ["Castanho", "Preto", "Loiro", "Ruivo", "Grisalho", "Branco"],
	BEARD: ["Nenhuma", "Curta", "Longa"],
	OUTFIT_COLOR: [
		"Vermelha", "Azul", "Verde", "Amarela", "Roxa", "Laranja", "Cinza", "Branca"
	],
}

## Tom médio das opções que têm cor, na mesma ordem dos nomes. Os demais tons ficam em
## `assets/characters/palette.png`, uma linha por cor.
const _CHOICE_COLORS: Dictionary[String, Array] = {
	SKIN: [
		Color("f8d3ae"), Color("f0b49a"), Color("d69a58"),
		Color("b87548"), Color("8a5238"), Color("643c32"),
	],
	HAIR_COLOR: [
		Color("96603c"), Color("383a54"), Color("e4b450"),
		Color("d8602c"), Color("8a8ba0"), Color("f0f2f0"),
	],
	OUTFIT_COLOR: [
		Color("c8443e"), Color("3f80c4"), Color("4c9448"), Color("e0ac40"),
		Color("9058ac"), Color("dc762e"), Color("80869a"), Color("f0e4c4"),
	],
}

var _choices: Dictionary[String, int] = {}


func _init() -> void:
	for option in ALL:
		_choices[option] = 0


func get_choice(option: String) -> int:
	return _choices[option]


## Retorna `false`, sem alterar nada, se a escolha não existir.
func set_choice(option: String, choice: int) -> bool:
	if choice < 0 or choice >= _CHOICE_NAMES[option].size():
		return false
	_choices[option] = choice
	return true


## Avança ou volta na lista da opção, dando a volta nas pontas.
func cycle(option: String, step: int) -> void:
	_choices[option] = wrapi(_choices[option] + step, 0, _CHOICE_NAMES[option].size())


func get_choice_name(option: String) -> String:
	return _CHOICE_NAMES[option][_choices[option]]


func has_color(option: String) -> bool:
	return _CHOICE_COLORS.has(option)


func get_color(option: String) -> Color:
	return _CHOICE_COLORS[option][_choices[option]]
