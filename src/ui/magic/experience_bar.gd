class_name ExperienceBar
extends Control
## Quanto falta para o próximo nível.

const _INK := Color("1b1a2c")
const _EMPTY := Color("4a3340")
const _GOLD := Color("f0b93a")
const _BORDER := 2.0

var _part := 0.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size.y = 12.0


func show_sheet(sheet: CharacterSheet) -> void:
	var start := Progression.get_experience_for(sheet.level)
	var end := Progression.get_experience_for(mini(sheet.level + 1, Progression.MAX_LEVEL))
	_part = clampf((sheet.experience - start) / maxf(end - start, 1.0), 0.0, 1.0)
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), _INK)
	var inner := Rect2(Vector2.ZERO, size).grow(-_BORDER)
	draw_rect(inner, _EMPTY)
	var width := roundf(inner.size.x * _part)
	draw_rect(Rect2(inner.position, Vector2(width, inner.size.y)), _GOLD)
	draw_rect(Rect2(inner.position, Vector2(width, 2.0)), _GOLD.lightened(0.4))
