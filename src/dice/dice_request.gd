class_name DiceRequest
extends RefCounted
## Pedido de uma rolagem: quais dados, para quê e quem é o responsável.

## Quais dados contam no total.
enum Keep { ALL, HIGHEST, LOWEST }

## Jogador de quem não é comandado por um, como um NPC.
const NO_PLAYER := -1

## Identifica o pedido. Rolar duas vezes o mesmo pedido dá o mesmo resultado.
var id: String
var expression: DiceExpression
## Nome do personagem responsável e posição da vaga de quem o comanda.
var character: String
var player: int
## O que está em jogo, como "Percepção".
var purpose := ""
var keep := Keep.ALL
## Um dado que der 1 é rolado de novo, uma só vez no pedido.
var rerolls_one := false
## Cada dado que der até este valor é rolado de novo, uma vez. Com 0, nenhum.
var rerolls_up_to := 0


func _init(
	request_id: String, dice: DiceExpression, character_name: String, player_index := NO_PLAYER
) -> void:
	id = request_id
	expression = dice
	character = character_name
	player = player_index
