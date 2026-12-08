class_name CommandBar
extends PanelContainer
## O que quem está na vez pode fazer: os ícones e a explicação do escolhido.

signal option_hovered(index: int)
signal option_clicked(index: int)

@onready var _title_label: Label = %TitleLabel
@onready var _hint_label: Label = %HintLabel
@onready var _options_box: HBoxContainer = %Options
@onready var _text_label: Label = %TextLabel


func show_options(options: Array[Dictionary], index: int) -> void:
	for child in _options_box.get_children():
		_options_box.remove_child(child)
		child.queue_free()
	for position in options.size():
		var option := CommandOption.new(options[position])
		option.hovered.connect(option_hovered.emit.bind(position))
		option.clicked.connect(option_clicked.emit.bind(position))
		_options_box.add_child(option)
	_options_box.visible = not options.is_empty()
	select(options, index)


func select(options: Array[Dictionary], index: int) -> void:
	for position in _options_box.get_child_count():
		(_options_box.get_child(position) as CommandOption).is_selected = position == index
	if not options.is_empty():
		var option := options[index]
		show_text(option.name, option.text, option.problem)


## Um problema toma o lugar da explicação.
func show_text(title: String, text: String, problem := "") -> void:
	_title_label.text = title
	_text_label.text = text if problem.is_empty() else problem
	_text_label.theme_type_variation = &"InkLabel" if problem.is_empty() else &"WarningLabel"


func show_hint(hint: String) -> void:
	_hint_label.text = hint
