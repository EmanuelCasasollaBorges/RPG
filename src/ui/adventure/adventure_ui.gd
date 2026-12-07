class_name AdventureUi
extends CanvasLayer
## Interface da aventura: avisos de interação e janelas, uma de cada vez.
##
## O que chega com uma janela aberta espera a vez, na ordem. A exceção é a conversa, que só faz
## sentido na hora em que o jogador a pede.

## Uma janela abriu e o grupo deve esperar.
signal window_opened
## Não há mais janela aberta.
signal window_closed
## Alguém pediu pausa com uma janela aberta, que recebe os botões no lugar do menu.
signal pause_requested

## Durante uma viagem, nenhuma janela abre. O que for pedido espera.
var is_on_hold := false:
	set(value):
		is_on_hold = value
		if value:
			_prompts.hide()
		else:
			_open_next()
			_prompts.visible = not has_window()

var _story: Story
## Janela aberta, ou `null`.
var _window: AdventureWindow
## Pedidos que esperam a janela atual fechar.
var _waiting: Array[GameEvent] = []

@onready var _prompts: InteractionPrompts = $InteractionPrompts
@onready var _waiting_notice: WaitingNotice = $WaitingNotice
@onready var _place_title: PlaceTitle = $PlaceTitle
@onready var _dialogue_box: DialogueBox = $DialogueBox
@onready var _reading_window: ReadingWindow = $ReadingWindow


func _ready() -> void:
	for window: AdventureWindow in [_dialogue_box, _reading_window]:
		window.closed.connect(_on_window_closed)
		window.pause_requested.connect(pause_requested.emit)
	GameEvents.published.connect(_on_event_published)


func setup(story: Story, party: Party) -> void:
	_story = story
	_prompts.setup(party)


func has_window() -> bool:
	return _window != null


## Mostra quem falta chegar a uma saída. Ninguém, para esconder o aviso.
func show_missing(missing: Array[PlayerSlot]) -> void:
	_waiting_notice.show_missing(missing)


func _on_event_published(event: GameEvent) -> void:
	match event.type:
		GameEvent.MAP_ENTERED:
			_place_title.announce(_story.campaign.maps[event.data.map].name)
		GameEvent.DIALOGUE_REQUESTED:
			if not has_window() and not is_on_hold:
				_open(event)
		GameEvent.READING_REQUESTED:
			_waiting.append(event)
			_open_next()


func _open_next() -> void:
	if not has_window() and not is_on_hold and not _waiting.is_empty():
		_open(_waiting.pop_front())


func _open(request: GameEvent) -> void:
	_prompts.hide()
	match request.type:
		GameEvent.DIALOGUE_REQUESTED:
			_window = _dialogue_box
			_open_dialogue(request.data)
		GameEvent.READING_REQUESTED:
			_window = _reading_window
			_reading_window.open(
				request.data.title, request.data.pages, _get_slot(request.data.player)
			)
	window_opened.emit()


func _open_dialogue(request: Dictionary) -> void:
	var campaign := _story.campaign
	var slot := _get_slot(request.player)
	var runner := DialogueRunner.new(
		_story, campaign.find_dialogue(request.dialogue), request.npc, slot.index, slot.sheet
	)
	runner.start()
	_dialogue_box.open(runner, campaign.create_npc_sheet(request.npc), slot)


func _get_slot(player: int) -> PlayerSlot:
	return PlayerRoster.get_slots()[player]


func _on_window_closed() -> void:
	_window = null
	_open_next()
	if not has_window():
		_prompts.show()
		window_closed.emit()
