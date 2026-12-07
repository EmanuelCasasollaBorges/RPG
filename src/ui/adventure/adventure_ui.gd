class_name AdventureUi
extends CanvasLayer
## Interface da aventura: avisos de interação e a janela de conversa.

## Uma janela abriu e o grupo deve esperar.
signal window_opened
## Não há mais janela aberta.
signal window_closed
## Alguém pediu pausa com uma janela aberta, que recebe os botões no lugar do menu.
signal pause_requested

var _story: Story

@onready var _prompts: InteractionPrompts = $InteractionPrompts
@onready var _dialogue_box: DialogueBox = $DialogueBox


func _ready() -> void:
	_dialogue_box.closed.connect(_on_dialogue_closed)
	_dialogue_box.pause_requested.connect(pause_requested.emit)
	GameEvents.published.connect(_on_event_published)


func setup(story: Story, party: Party) -> void:
	_story = story
	_prompts.setup(party)


func _on_event_published(event: GameEvent) -> void:
	if event.type == GameEvent.DIALOGUE_REQUESTED and not _dialogue_box.visible:
		_open_dialogue(event.data)


func _open_dialogue(request: Dictionary) -> void:
	var campaign := _story.campaign
	var slot := PlayerRoster.get_slots()[request.player]
	var runner := DialogueRunner.new(
		_story, campaign.find_dialogue(request.dialogue), request.npc, slot.index, slot.sheet
	)
	runner.start()
	_prompts.hide()
	_dialogue_box.open(runner, campaign.create_npc_sheet(request.npc), slot)
	window_opened.emit()


func _on_dialogue_closed() -> void:
	_prompts.show()
	window_closed.emit()
