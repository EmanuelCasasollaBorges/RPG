class_name MenuRow
extends PanelContainer
## Linha de um menu operado por comandos: título e, se ajustável, um valor com setas.

signal clicked
signal adjusted(step: int)

const _DIM_ALPHA := 0.55

var is_selected := false:
	set(value):
		is_selected = value
		if value:
			MenuSounds.touch()
		_refresh_style()

## Apagada, se não serve agora ou se a lista continua depois dela.
var is_dim := false:
	set(value):
		is_dim = value
		_refresh_style()

@onready var _content: Control = $Content
@onready var _marker: Label = %Marker
@onready var _icon: TextureRect = %Icon
@onready var _title_label: Label = %TitleLabel
@onready var _swatch: ColorRect = %Swatch
@onready var _decrease_button: Button = %DecreaseButton
@onready var _value_label: Label = %ValueLabel
@onready var _increase_button: Button = %IncreaseButton
@onready var _total_label: Label = %TotalLabel


func _ready() -> void:
	_decrease_button.pressed.connect(_adjust.bind(-1))
	_increase_button.pressed.connect(_adjust.bind(1))
	_refresh_style()


func _gui_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
		MenuSounds.run(clicked.emit)


func _adjust(step: int) -> void:
	MenuSounds.run(adjusted.emit.bind(step), MenuInput.Command.RIGHT)


func set_title(title: String) -> void:
	_title_label.text = title


func set_icon(texture: Texture2D) -> void:
	_icon.texture = texture
	_icon.show()


## Quebra um título longo em várias linhas, em vez de cortá-lo. Com `max_lines`, corta só o que
## passar delas.
func wrap_title(max_lines := -1) -> void:
	_title_label.clip_text = false
	_title_label.max_lines_visible = max_lines
	if max_lines < 0:
		_title_label.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	_title_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART


## Exibe o valor entre setas, reservando `width` para que elas não mudem de lugar.
func set_value(value: String, width: float) -> void:
	_value_label.text = value
	_value_label.custom_minimum_size.x = width
	for control: Control in [_decrease_button, _value_label, _increase_button]:
		control.show()


func set_swatch(color: Color) -> void:
	_swatch.color = color
	_swatch.show()


## Exibe um resultado em destaque no fim da linha.
func set_total(total: String) -> void:
	_total_label.text = total
	_total_label.show()


func _refresh_style() -> void:
	if not is_node_ready():
		return
	theme_type_variation = &"SelectedRowPanel" if is_selected else &"RowPanel"
	_marker.text = "›" if is_selected else ""
	_content.modulate.a = _DIM_ALPHA if is_dim and not is_selected else 1.0
