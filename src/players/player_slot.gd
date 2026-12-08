class_name PlayerSlot
extends RefCounted
## Vaga de um jogador: qual dispositivo a comanda e qual personagem ela usa.

const COLORS: Array[Color] = [
	Color("e0625c"),
	Color("5c9ce6"),
	Color("66c266"),
	Color("ecc04a"),
]

## Posição da vaga, começando em 0.
var index: int
## Verdadeiro se há um herói na vaga, mesmo que o controle tenha caído ou que o dono não tenha vindo.
var is_occupied := false
## Verdadeiro se quem joga com o herói não veio hoje. O grupo o leva junto.
var is_absent := false
## Verdadeiro se o teclado e o mouse também comandam esta vaga.
var has_keyboard := false
var device_id := InputDevice.NONE
## Personagem escolhido, ou `null` enquanto o jogador não estiver pronto.
var sheet: CharacterSheet


func _init(slot_index: int) -> void:
	index = slot_index
	has_keyboard = index == 0


func get_color() -> Color:
	return COLORS[index]


## Nome curto exibido ao jogador, como "J1".
func get_label() -> String:
	return "J%d" % (index + 1)


func has_controller() -> bool:
	return device_id != InputDevice.NONE


## Verdadeiro se o jogador está na partida, mas o controle dele desconectou.
func is_missing_controller() -> bool:
	return is_occupied and not has_controller()


## Teclado e mouse são de uma só vaga, mesmo que ela também tenha um controle. Em uma aventura nova,
## é a do jogador 1.
func accepts_keyboard() -> bool:
	return has_keyboard


func get_move_vector() -> Vector2:
	var move := Gamepad.get_move_vector(device_id)
	if move == Vector2.ZERO and accepts_keyboard():
		return Keyboard.get_move_vector()
	return move
