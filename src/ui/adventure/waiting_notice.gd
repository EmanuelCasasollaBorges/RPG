class_name WaitingNotice
extends PanelContainer
## Aviso de quem falta chegar para o grupo mudar de mapa.

const _MARGIN := 28

@onready var _label: Label = $Label


## Mostra quem falta, ou se esconde se não faltar ninguém.
func show_missing(missing: Array[PlayerSlot]) -> void:
	visible = not missing.is_empty()
	var names := missing.map(func(slot: PlayerSlot) -> String:
		return "%s, %s" % [slot.get_label(), slot.sheet.character_name]
	)
	_label.text = "Para seguir, falta chegar perto:\n%s" % "\n".join(names)
	set_anchors_and_offsets_preset(PRESET_CENTER_TOP, PRESET_MODE_MINSIZE, _MARGIN)
