class_name Npc
extends MapEntity
## Personagem da campanha: mostra o nome e, ao ser usado, pede uma conversa.

var _npc_id: String
var _dialogue_id: String
var _sheet: CharacterSheet

@onready var _visual: CharacterVisual = $CharacterVisual
@onready var _name_label: Label = $NameLabel
@onready var _talk_marker: Sprite2D = $TalkMarker
@onready var _interactable: Interactable = $Interactable


func setup(definition: Dictionary, story: Story) -> void:
	var campaign := story.campaign
	_npc_id = definition.npc
	_dialogue_id = campaign.npcs[_npc_id].dialogue
	_sheet = campaign.create_npc_sheet(_npc_id)


func _ready() -> void:
	_visual.display(_sheet)
	_name_label.text = _sheet.character_name
	var name_top := _name_label.offset_bottom - _name_label.get_minimum_size().y
	_talk_marker.position.y = name_top - 10.0
	_interactable.action = "Falar com %s" % _sheet.character_name
	_interactable.interacted.connect(_on_interacted)
	_interactable.targeted_changed.connect(_talk_marker.set_visible)


func _on_interacted(slot: PlayerSlot, from: Vector2) -> void:
	_visual.face_toward(from - global_position)
	GameEvents.publish(GameEvent.DIALOGUE_REQUESTED, {
		"dialogue": _dialogue_id, "npc": _npc_id, "player": slot.index
	})
