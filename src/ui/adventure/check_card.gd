class_name CheckCard
extends BoxContainer
## Um personagem em um teste: retrato, dados, a conta e o que falta ele fazer.
##
## Largo, quando ele rola sozinho; estreito, quando há até quatro lado a lado.

## Os dados do resultado pararam.
signal landed

const _UNUSED_DIE_COLOR := Color(1, 1, 1, 0.35)
const _DIMMED_COLOR := Color(1, 1, 1, 0.5)
const _NARROW_WIDTH := 252.0
const _WIDE_SUM_WIDTH := 350.0
## Meio da cabeça em relação à origem do desenho. No retrato pequeno, só ela interessa.
const _HEAD_CENTER := Vector2(0.0, -32.0)

## Verdadeiro enquanto os dados rolam.
var is_rolling := false

var _result: D20Result

@onready var _header: BoxContainer = %Header
@onready var _portrait: PanelContainer = %Portrait
@onready var _stage: Control = %Stage
@onready var _visual: CharacterVisual = %CharacterVisual
@onready var _banner: PanelContainer = %Banner
@onready var _player_label: Label = %PlayerLabel
@onready var _name_label: Label = %NameLabel
@onready var _dice_box: HBoxContainer = %Dice
@onready var _dice: Array[DieView] = [%FirstDie, %SecondDie]
@onready var _sum_box: VBoxContainer = %Sum
@onready var _total_label: Label = %TotalLabel
@onready var _detail_label: Label = %DetailLabel
@onready var _state_label: Label = %StateLabel


func _ready() -> void:
	_stage.resized.connect(_center_portrait)
	_dice[0].landed.connect(_on_landed)


func set_wide(is_wide: bool) -> void:
	vertical = not is_wide
	add_theme_constant_override("separation", 24 if is_wide else 6)
	custom_minimum_size.x = 0.0 if is_wide else _NARROW_WIDTH
	_sum_box.custom_minimum_size.x = _WIDE_SUM_WIDTH if is_wide else 0.0
	_header.vertical = is_wide
	_portrait.custom_minimum_size = Vector2(176, 168) if is_wide else Vector2(76, 76)
	_visual.scale = Vector2.ONE * (3.0 if is_wide else 2.0)
	for die in _dice:
		die.custom_minimum_size = Vector2.ONE * (240.0 if is_wide else 104.0)
	_sum_box.alignment = (
		BoxContainer.ALIGNMENT_CENTER if is_wide else BoxContainer.ALIGNMENT_BEGIN
	)
	var alignment := HORIZONTAL_ALIGNMENT_LEFT if is_wide else HORIZONTAL_ALIGNMENT_CENTER
	for label: Label in [_total_label, _detail_label, _state_label]:
		label.horizontal_alignment = alignment
	_name_label.add_theme_font_size_override("font_size", 24 if is_wide else 18)
	_total_label.add_theme_font_size_override("font_size", 44 if is_wide else 28)
	_detail_label.add_theme_font_size_override("font_size", 24 if is_wide else 18)
	_state_label.add_theme_font_size_override("font_size", 24 if is_wide else 20)
	_center_portrait()


## Apresenta o personagem antes de rolar. `test` é `null` se ele não conseguiria tentar.
func show_hero(slot: PlayerSlot, test: D20Test, shows_dice: bool) -> void:
	_result = null
	is_rolling = false
	modulate = Color.WHITE if test != null else _DIMMED_COLOR
	_visual.display(slot.sheet)
	_banner.self_modulate = slot.get_color()
	_player_label.text = "Jogador %d" % (slot.index + 1)
	_name_label.text = slot.sheet.character_name
	_dice_box.visible = shows_dice and test != null
	if test == null:
		_total_label.text = ""
		_detail_label.text = ""
		return
	var has_two := test.get_stance() != D20Test.Stance.NORMAL
	for die in _dice:
		die.modulate = Color.WHITE
		die.visible = die == _dice[0] or has_two
		die.show_die(20, slot.get_color())
	_total_label.text = "d20 %s" % _format_signed(test.get_total_modifier())
	_detail_label.text = _describe(test)


func show_state(text: String) -> void:
	_state_label.text = text
	_state_label.visible = not text.is_empty()


## Rola os dados até o resultado, que já saiu. A conta só aparece quando eles param.
func play(result: D20Result) -> void:
	_result = result
	is_rolling = true
	_total_label.text = "…"
	show_state("")
	for index in result.dice.size():
		_dice[index].roll_to(result.dice[index])


## Termina a animação agora.
func skip() -> void:
	for die in _dice:
		die.skip()


## As partes da conta em texto. Vantagem e desvantagem levam o motivo de cada uma.
func _describe(test: D20Test) -> String:
	var parts := PackedStringArray()
	for modifier in test.get_modifiers():
		parts.append("%s %s" % [modifier.reason, _format_signed(modifier.value).replace(" ", "")])
	var lines := PackedStringArray([(", " if vertical else "\n").join(parts)])
	var has_both := not (test.get_advantages().is_empty() or test.get_disadvantages().is_empty())
	if vertical and has_both:
		lines.append("Vantagem e desvantagem se anulam")
		return "\n".join(lines)
	if not test.get_advantages().is_empty():
		lines.append("Vantagem: %s" % _join_reasons(test.get_advantages()))
	if not test.get_disadvantages().is_empty():
		lines.append("Desvantagem: %s" % _join_reasons(test.get_disadvantages()))
	return "\n".join(lines)


## Motivos em sequência. Só a primeira letra muda, para não estragar os nomes.
func _join_reasons(reasons: Array[String]) -> String:
	return ", ".join(reasons.map(
		func(reason: String) -> String: return reason.left(1).to_lower() + reason.substr(1)
	))


static func _format_signed(value: int) -> String:
	return "+ %d" % value if value >= 0 else "− %d" % -value


func _on_landed() -> void:
	if not is_rolling:
		return
	is_rolling = false
	for index in _result.dice.size():
		_dice[index].modulate = Color.WHITE if index == _result.kept else _UNUSED_DIE_COLOR
	_total_label.text = "%d %s = %d" % [
		_result.natural, _format_signed(_result.total - _result.natural), _result.total
	]
	if _result.rerolled >= 0:
		_detail_label.text += "\nSorte: rolou de novo um 1"
	landed.emit()


func _center_portrait() -> void:
	var center := _HEAD_CENTER if vertical else CharacterVisual.CENTER
	_visual.position = _stage.size / 2.0 - center * _visual.scale
