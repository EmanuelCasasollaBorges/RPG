class_name TurnBar
extends HBoxContainer
## Ordem dos turnos: um retrato por participante, com a vida. O da vez é maior.

const _SIZE := 60.0
const _CURRENT_SIZE := 76.0

var _battle: Battle
var _portraits: Dictionary[String, BattlePortrait] = {}
var _bars: Dictionary[String, HealthBar] = {}
var _tokens: Dictionary[String, Control] = {}


func _init() -> void:
	add_theme_constant_override("separation", 6)
	alignment = BoxContainer.ALIGNMENT_CENTER
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func open(battle: Battle) -> void:
	_battle = battle
	for token in get_children():
		remove_child(token)
		token.queue_free()
	_tokens.clear()
	_portraits.clear()
	_bars.clear()


## Refaz a ordem, em que quem chega depois pode entrar no meio.
func show_order(order: Array) -> void:
	for id: String in order:
		if not _tokens.has(id):
			_add(_battle.find(id))
	for index in order.size():
		move_child(_tokens[order[index]], index)


func show_current(id: String) -> void:
	for other in _tokens:
		var side := _CURRENT_SIZE if other == id else _SIZE
		_portraits[other].custom_minimum_size = Vector2.ONE * side
		_tokens[other].modulate.a = 1.0 if other == id else 0.88


func show_points(id: String, points: int, temporary: int) -> void:
	if _bars.has(id):
		_bars[id].show_points(points, _battle.find(id).vitality.max_hit_points, temporary)
		_portraits[id].show_fallen(points == 0)


## Quem saiu da luta deixa a fila. Um herói caído continua, porque ainda tem turnos.
func remove(id: String) -> void:
	if _tokens.has(id):
		_tokens[id].hide()


func _add(combatant: Combatant) -> void:
	var token := VBoxContainer.new()
	token.add_theme_constant_override("separation", 2)
	token.mouse_filter = Control.MOUSE_FILTER_IGNORE
	token.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var portrait := BattlePortrait.new()
	portrait.custom_minimum_size = Vector2.ONE * _SIZE
	portrait.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	token.add_child(portrait)
	portrait.display(combatant)
	var stripe := ColorRect.new()
	stripe.custom_minimum_size = Vector2(0.0, 5.0)
	stripe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stripe.color = (
		PlayerSlot.COLORS[combatant.player] if combatant.is_hero() else BattleTexts.ENEMY_COLOR
	)
	token.add_child(stripe)
	var bar := HealthBar.new()
	bar.custom_minimum_size = Vector2(_SIZE, 9.0)
	token.add_child(bar)
	add_child(token)
	_tokens[combatant.id] = token
	_portraits[combatant.id] = portrait
	_bars[combatant.id] = bar
	bar.show_points(combatant.vitality.hit_points, combatant.vitality.max_hit_points, 0, true)
