class_name DialogueRunner
extends RefCounted
## Andamento de uma conversa entre um jogador e um NPC.
##
## Escolhe o começo e as respostas conforme a história e a ficha de quem conversa, aplica os
## efeitos e publica cada passo. Quem a exibe só lê a fala atual e informa a escolha.

## Fala atual.
var text: String:
	get:
		return _node.text
## Respostas permitidas agora. Vazia se a fala só puder ser seguida com `advance`.
var options: Array[String]:
	get:
		var texts: Array[String] = []
		texts.assign(_options.map(func(option: Dictionary) -> String: return option.text))
		return texts
## Verdadeiro se ainda há outra fala depois de uma sem respostas.
var has_next: bool:
	get:
		return not _node.next.is_empty()
var is_finished := false

var _story: Story
var _dialogue: Dialogue
var _npc_id: String
var _player: int
var _sheet: CharacterSheet
var _node: Dictionary
var _options: Array[Dictionary] = []


## `player` é a posição da vaga de quem conversa, e `sheet`, a ficha dela.
func _init(
	story: Story, dialogue: Dialogue, npc_id: String, player: int, sheet: CharacterSheet
) -> void:
	_story = story
	_dialogue = dialogue
	_npc_id = npc_id
	_player = player
	_sheet = sheet


func start() -> void:
	_publish(GameEvent.DIALOGUE_STARTED, {"npc": _npc_id})
	for beginning: Dictionary in _dialogue.starts:
		if _story.is_met(beginning["if"], _sheet):
			_enter(beginning.node)
			return


## Responde com uma das `options`.
func choose(index: int) -> void:
	var option := _options[index]
	_publish(GameEvent.DIALOGUE_OPTION_CHOSEN, {"text": option.text})
	_story.apply(option.effects)
	_enter(option.next)


## Segue adiante em uma fala sem respostas.
func advance() -> void:
	_enter(_node.next)


## Sem identificador, encerra a conversa.
func _enter(node_id: String) -> void:
	if node_id.is_empty():
		is_finished = true
		_publish(GameEvent.DIALOGUE_ENDED, {"npc": _npc_id})
		return
	_node = _dialogue.find_node(node_id)
	_story.apply(_node.effects)
	_options.assign(_node.options.filter(
		func(option: Dictionary) -> bool: return _story.is_met(option["if"], _sheet)
	))


func _publish(type: String, extra: Dictionary) -> void:
	GameEvents.publish(type, {"dialogue": _dialogue.id, "player": _player}.merged(extra))
