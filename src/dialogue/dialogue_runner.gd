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
var needs_vote: bool:
	get:
		return _node.get("group_vote", false) and _options.size() > 1
var is_finished := false
## Verdadeiro enquanto a conversa espera o fim do teste que a resposta pediu.
var is_waiting: bool:
	get:
		return not _awaited_check.is_empty()

var _story: Story
var _dialogue: Dialogue
var _npc_id: String
var _player: int
var _sheet: CharacterSheet
var _node: Dictionary
var _options: Array[Dictionary] = []
## Teste em andamento, como na resposta escolhida. Vazio, se não houver.
var _awaited_check: Dictionary = {}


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
	_story.apply(option.effects, _player)
	if option.check == null:
		_enter(option.next)
		return
	_awaited_check = option.check
	if not _story.request_check(option.check.id, _player):
		resume()


## Retoma a conversa depois do teste, na fala do resultado.
func resume() -> void:
	var check := _awaited_check
	_awaited_check = {}
	var has_passed := _story.get_check_state(check.id) == CheckLog.PASSED
	_enter(check.success if has_passed else check.failure)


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
	_story.apply(_node.effects, _player)
	_options.assign(_node.options.filter(_is_available))


## Uma resposta que pede um teste só aparece enquanto ele puder ser tentado.
func _is_available(option: Dictionary) -> bool:
	if not _story.is_met(option["if"], _sheet):
		return false
	return option.check == null or _story.can_attempt(option.check.id, _player)


func _publish(type: String, extra: Dictionary) -> void:
	GameEvents.publish(type, {"dialogue": _dialogue.id, "player": _player}.merged(extra))
