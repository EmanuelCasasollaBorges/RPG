class_name ConfirmBox
extends CanvasLayer
## Pergunta antes de algo que não volta atrás. Começa no "não".

signal answered(accepts: bool)

## Quem tinha o foco, para devolvê-lo.
var _previous: Control

@onready var _question_label: Label = %QuestionLabel
@onready var _detail_label: Label = %DetailLabel
@onready var _yes_button: Button = %YesButton
@onready var _no_button: Button = %NoButton


func _ready() -> void:
	_yes_button.pressed.connect(_answer.bind(true))
	_no_button.pressed.connect(_answer.bind(false))
	MenuSounds.watch(self, [_no_button])
	hide()


func _unhandled_input(event: InputEvent) -> void:
	if visible and (
		Gamepad.is_button_press(event, Gamepad.BACK_BUTTON)
		or Keyboard.is_key_press(event, [KEY_ESCAPE])
	):
		get_viewport().set_input_as_handled()
		MenuSounds.say(MenuSounds.CANCEL)
		_answer(false)


## Mostra a pergunta. A resposta vem no retorno e em `answered`.
func ask(question: String, detail: String, yes: String, no := "Cancelar") -> bool:
	_question_label.text = question
	_detail_label.text = detail
	_detail_label.visible = not detail.is_empty()
	_yes_button.text = yes
	_no_button.text = no
	_previous = get_viewport().gui_get_focus_owner()
	MenuSounds.say(MenuSounds.OPEN)
	show()
	_no_button.grab_focus()
	return await answered


func _answer(accepts: bool) -> void:
	hide()
	if is_instance_valid(_previous) and _previous.is_visible_in_tree():
		_previous.grab_focus()
	answered.emit(accepts)
