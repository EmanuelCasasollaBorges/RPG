class_name HeroPanel
extends PanelContainer
## Quem está na vez: retrato, vida e o que ainda resta do turno.

const _SPENT_COLOR := Color(1, 1, 1, 0.3)

@onready var _portrait: BattlePortrait = %Portrait
@onready var _banner: PanelContainer = %Banner
@onready var _banner_label: Label = %BannerLabel
@onready var _name_label: Label = %NameLabel
@onready var _bar: HealthBar = %HealthBar
@onready var _points_label: Label = %PointsLabel
@onready var _resources: HBoxContainer = %Resources
@onready var _action: Control = %Action
@onready var _bonus: Control = %Bonus
@onready var _reaction: Control = %Reaction


func show_fighter(combatant: Combatant) -> void:
	_portrait.display(combatant)
	_name_label.text = combatant.name
	if combatant.is_hero():
		_banner.self_modulate = PlayerSlot.COLORS[combatant.player]
		_banner_label.text = "Jogador %d" % (combatant.player + 1)
	else:
		_banner.self_modulate = BattleTexts.ENEMY_COLOR
		_banner_label.text = "Inimigo"
	_resources.visible = combatant.is_hero()
	refresh(combatant, true)


func refresh(combatant: Combatant, is_instant := false) -> void:
	var vitality := combatant.vitality
	_bar.show_points(
		vitality.hit_points, vitality.max_hit_points, vitality.temporary_hit_points, is_instant
	)
	_points_label.text = "%d/%d" % [vitality.hit_points, vitality.max_hit_points]
	if vitality.temporary_hit_points > 0:
		_points_label.text += " +%d" % vitality.temporary_hit_points
	var is_able := combatant.is_able()
	_action.modulate = _get_color(is_able and (combatant.has_action or combatant.attacks_left > 0))
	_bonus.modulate = _get_color(is_able and combatant.has_bonus_action)
	_reaction.modulate = _get_color(is_able and combatant.has_reaction)


func _get_color(is_available: bool) -> Color:
	return Color.WHITE if is_available else _SPENT_COLOR
