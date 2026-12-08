class_name BattleLog
extends PanelContainer
## Registro da luta: as últimas frases, com a mais nova embaixo.

const _MAX_LINES := 5
const _MAX_ENTRIES := 12

var _entries: Array[String] = []

@onready var _label: Label = %LogLabel


func clear() -> void:
	_entries.clear()
	_refresh()


func add(text: String) -> void:
	if text.is_empty():
		return
	_entries.append(text)
	if _entries.size() > _MAX_ENTRIES:
		_entries.pop_front()
	_refresh()


func get_entries() -> Array[String]:
	return _entries.duplicate()


func _refresh() -> void:
	_label.text = "\n".join(_entries)
	_label.lines_skipped = maxi(_label.get_line_count() - _MAX_LINES, 0)
