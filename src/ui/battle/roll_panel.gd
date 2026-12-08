class_name RollPanel
extends PanelContainer
## Uma rolagem de d20 na luta: o dado, a conta e o resultado.

const _ROLL_TIME := 0.65
const _HOLD_TIME := 0.75
const _UNUSED_COLOR := Color(1, 1, 1, 0.35)
const _GOOD := Color(0.16, 0.42, 0.14)
const _BAD := Color(0.66, 0.08, 0.06)

## Cada rolagem mostrada aumenta o número, para uma não esconder a seguinte.
var _count := 0

@onready var _dice: Array[DieView] = [%FirstDie, %SecondDie]
@onready var _title_label: Label = %TitleLabel
@onready var _sum_label: Label = %SumLabel
@onready var _verdict_label: Label = %VerdictLabel


func _ready() -> void:
	for die in _dice:
		die.roll_time = _ROLL_TIME
	hide()


## Rola até o resultado, que já saiu, e espera os dados pararem. `roll` tem os campos de
## `D20Result`.
func play(title: String, roll: Dictionary, color: Color, verdict: String, is_good: bool) -> void:
	_count += 1
	var number := _count
	_title_label.text = title
	_sum_label.text = "…"
	_verdict_label.text = ""
	show()
	for index in _dice.size():
		var die := _dice[index]
		die.visible = index < roll.dice.size()
		if die.visible:
			die.modulate = Color.WHITE
			die.show_die(20, color)
			die.roll_to(roll.dice[index])
	await get_tree().create_timer(_ROLL_TIME, false).timeout
	if number != _count:
		return
	for index: int in roll.dice.size():
		_dice[index].modulate = Color.WHITE if index == roll.kept else _UNUSED_COLOR
	_sum_label.text = CheckTexts.get_sum(roll.dice[roll.kept], roll.total)
	DieView.play_fate(roll.dice[roll.kept])
	_verdict_label.text = verdict
	_verdict_label.add_theme_color_override("font_color", _GOOD if is_good else _BAD)
	_hide_later(number)


## Termina agora.
func skip() -> void:
	for die in _dice:
		die.skip()


func _hide_later(number: int) -> void:
	await get_tree().create_timer(_HOLD_TIME + _ROLL_TIME, false).timeout
	if number == _count:
		hide()
