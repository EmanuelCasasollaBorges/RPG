class_name BattleSummary
extends AdventureWindow
## Fim de uma luta: o que aconteceu, como cada herói ficou e o que fazer agora.

signal chosen(choice: String)

## Segue a aventura com o resultado.
const CONTINUE := "continue"
## Luta de novo, do mesmo lugar.
const RETRY := "retry"
## Volta para antes do encontro, na entrada do lugar.
const RETURN := "return"

const _ROW_SCENE := preload("res://src/ui/common/menu_row.tscn")
## Por quanto tempo ignora os botões: a luta pode acabar no meio de um toque.
const _GUARD_TIME := 0.6
const _TITLES: Dictionary[String, String] = {
	Battle.VICTORY: "Vitória!", Battle.DEFEAT: "Derrota", Battle.RETREAT: "Retirada"
}
const _COLORS: Dictionary[String, Color] = {
	Battle.VICTORY: Color(0.36, 0.62, 0.38), Battle.DEFEAT: Color(0.72, 0.26, 0.24),
	Battle.RETREAT: Color(0.62, 0.5, 0.36),
}

var _choices: Array[String] = []
var _rows: Array[MenuRow] = []
var _cursor := 0
var _guard := 0.0
## Depois de uma derrota, lembra que a dificuldade pode mudar.
var _is_defeat := false

@onready var _title_ribbon: PanelContainer = %TitleRibbon
@onready var _title_label: Label = %TitleLabel
@onready var _text_label: Label = %TextLabel
@onready var _reward_label: Label = %RewardLabel
@onready var _heroes: HBoxContainer = %Heroes
@onready var _options: VBoxContainer = %Options


func _process(delta: float) -> void:
	_guard = maxf(_guard - delta, 0.0)


## `reward` é o que o grupo vai ganhar, ou vazio.
func open(battle: Battle, encounter: Dictionary, reward: String) -> void:
	_is_defeat = battle.outcome == Battle.DEFEAT
	_title_ribbon.self_modulate = _COLORS[battle.outcome]
	_show_title(_title_label, _TITLES[battle.outcome])
	_text_label.text = get_text(battle, encounter)
	_reward_label.visible = not reward.is_empty()
	_reward_label.text = "Recompensa: %s" % reward
	for card in _heroes.get_children():
		_heroes.remove_child(card)
		card.queue_free()
	for combatant in battle.get_all():
		if combatant.is_hero():
			_heroes.add_child(_create_card(combatant))
	_show_options(battle)
	_guard = _GUARD_TIME
	_show_for(null)


## A música já diz como acabou.
func _get_opening_sound() -> String:
	return ""


## Frase da campanha para este fim ou, sem ela, uma comum.
static func get_text(battle: Battle, encounter: Dictionary) -> String:
	var rounds := "1 rodada" if battle.round_number == 1 else "%d rodadas" % battle.round_number
	match battle.outcome:
		Battle.VICTORY:
			if not encounter.victory_text.is_empty():
				return encounter.victory_text
			return "%s: o grupo venceu em %s." % [encounter.name, rounds]
		Battle.RETREAT:
			if not encounter.retreat_text.is_empty():
				return encounter.retreat_text
			return "O grupo escapou. O perigo continua no mesmo lugar."
	if not encounter.defeat_text.is_empty():
		return encounter.defeat_text
	return "Todos caíram. A história volta para antes da luta."


func _show_options(battle: Battle) -> void:
	var has_dead := battle.get_all().any(
		func(one: Combatant) -> bool: return one.is_hero() and one.vitality.is_dead
	)
	var titles: Dictionary[String, String] = {}
	if battle.outcome == Battle.DEFEAT:
		titles[RETRY] = "Tentar de novo"
		titles[RETURN] = "Voltar para a entrada, antes da luta"
	elif has_dead:
		titles[CONTINUE] = "Seguir: quem morreu volta com 1 ponto de vida e exausto"
		titles[RETRY] = "Lutar de novo"
		titles[RETURN] = "Voltar para a entrada, antes da luta"
	else:
		titles[CONTINUE] = "Continuar"
	for row in _rows:
		_options.remove_child(row)
		row.queue_free()
	_rows.clear()
	_choices.assign(titles.keys())
	for index in _choices.size():
		var row: MenuRow = _ROW_SCENE.instantiate()
		_rows.append(row)
		_options.add_child(row)
		row.set_title(titles[_choices[index]])
		row.clicked.connect(_on_row_clicked.bind(index))
	_select(0)


func _create_card(combatant: Combatant) -> Control:
	var card := VBoxContainer.new()
	card.custom_minimum_size.x = 170.0
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var portrait := BattlePortrait.new()
	portrait.custom_minimum_size = Vector2.ONE * 84.0
	portrait.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	card.add_child(portrait)
	portrait.display(combatant)
	portrait.show_fallen(combatant.vitality.hit_points == 0)
	var name_label := Label.new()
	name_label.theme_type_variation = &"InkStrongLabel"
	name_label.text = combatant.name
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_label.clip_text = true
	name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	card.add_child(name_label)
	var bar := HealthBar.new()
	bar.custom_minimum_size = Vector2(0.0, 14.0)
	card.add_child(bar)
	var vitality := combatant.vitality
	bar.show_points(vitality.hit_points, vitality.max_hit_points, 0, true)
	var state_label := Label.new()
	state_label.theme_type_variation = &"InkLabel"
	state_label.add_theme_font_size_override("font_size", 20)
	state_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	state_label.text = get_state(combatant)
	card.add_child(state_label)
	return card


## Como o herói saiu da luta.
static func get_state(combatant: Combatant) -> String:
	if combatant.vitality.is_dead:
		return "Morreu"
	if combatant.vitality.hit_points == 0:
		return "Caiu"
	var points := "%d/%d de vida" % [
		combatant.vitality.hit_points, combatant.vitality.max_hit_points
	]
	return points if combatant.is_present() else "Fugiu, %s" % points


func _select(index: int) -> void:
	_cursor = index
	for position in _rows.size():
		_rows[position].is_selected = position == index


func _execute(command: MenuInput.Command) -> void:
	if _guard > 0.0:
		return
	match command:
		MenuInput.Command.UP:
			_select(wrapi(_cursor - 1, 0, _rows.size()))
		MenuInput.Command.DOWN:
			_select(wrapi(_cursor + 1, 0, _rows.size()))
		MenuInput.Command.CONFIRM:
			_close()
			chosen.emit(_choices[_cursor])


func _on_row_clicked(index: int) -> void:
	if _accepts_mouse() and _guard <= 0.0:
		_select(index)
		_execute(MenuInput.Command.CONFIRM)


func _get_hint(confirm: String) -> String:
	var hint := "%s: escolher" % confirm
	return "A dificuldade pode mudar na pausa.    %s" % hint if _is_defeat else hint
