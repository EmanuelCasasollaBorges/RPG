class_name BattleHud
extends CanvasLayer
## Tela de uma luta: ordem dos turnos, comandos de quem está na vez, rolagens e registro.
##
## Só o jogador da vez comanda; qualquer um pode pausar. Não executa nada: avisa o comando escolhido
## e o que destacar no mapa.

signal command_chosen(command: Dictionary)
signal reaction_answered(accepts: bool)
## Casas a destacar: `reach`, `path`, `targets`, `area`, `cursor` e `cursor_size`, todas opcionais.
signal highlight_changed(highlight: Dictionary)
signal pause_requested

enum Mode { WATCH, MENU, MOVE, TARGET, REACTION }

## Parte da tela que os painéis deixam livre.
const FREE_AREA := Rect2(48, 122, 1184, 396)

const _STEPS: Dictionary[MenuInput.Command, Vector2i] = {
	MenuInput.Command.UP: Vector2i.UP,
	MenuInput.Command.DOWN: Vector2i.DOWN,
	MenuInput.Command.LEFT: Vector2i.LEFT,
	MenuInput.Command.RIGHT: Vector2i.RIGHT,
}

var _battle: Battle
var _mode := Mode.WATCH
## Vaga de quem comanda agora, ou `null`.
var _slot: PlayerSlot
## Listas de opções abertas, da principal à atual, e a posição escolhida em cada uma.
var _menus: Array[Array] = []
var _indexes: Array[int] = []
var _cursor := Vector2i.ZERO
var _reach: Dictionary[Vector2i, Dictionary] = {}
var _target := 0

@onready var _menu_input: MenuInput = $MenuInput
@onready var _tags: FighterTags = $Tags
@onready var _turn_bar: TurnBar = %TurnBar
@onready var _round_label: Label = %RoundLabel
@onready var _roll_panel: RollPanel = %RollPanel
@onready var _hero_panel: HeroPanel = %HeroPanel
@onready var _command_bar: CommandBar = %CommandBar
@onready var _log: BattleLog = %BattleLog
@onready var _announcement: PanelContainer = %Announcement
@onready var _announcement_label: Label = %AnnouncementLabel


func _ready() -> void:
	_menu_input.command_issued.connect(_on_command_issued)
	_menu_input.set_active(false)
	_command_bar.option_hovered.connect(_on_option_hovered)
	_command_bar.option_clicked.connect(_on_option_clicked)
	PlayerRoster.slots_changed.connect(_refresh_hint)
	_announcement.hide()
	hide()


func open(battle: Battle) -> void:
	_battle = battle
	_mode = Mode.WATCH
	_turn_bar.open(battle)
	_log.clear()
	_round_label.text = ""
	_hero_panel.hide()
	_command_bar.hide()
	_menu_input.set_active(true)
	show()


## A luta acabou: os botões passam a ser do resumo.
func finish() -> void:
	_stop_asking()
	_menu_input.set_active(false)


func close() -> void:
	_stop_asking()
	_menu_input.set_active(false)
	_tags.clear()
	hide()


func add_fighter(combatant: Combatant, visual: BodyVisual) -> void:
	_tags.add(combatant, visual)


func remove_fighter(id: String) -> void:
	_tags.remove(id)
	_turn_bar.remove(id)


func show_order(order: Array) -> void:
	_turn_bar.show_order(order)


func show_round(number: int) -> void:
	_round_label.text = "Rodada %d" % number


func show_turn(combatant: Combatant) -> void:
	_turn_bar.show_current(combatant.id)
	_hero_panel.show()
	_hero_panel.show_fighter(combatant)
	_command_bar.show()
	_show_watching(combatant)


## Vida de alguém no momento em que o golpe aparece.
func show_points(id: String, points: int, temporary := 0) -> void:
	_tags.show_points(_battle.find(id), points, temporary)
	_turn_bar.show_points(id, points, temporary)


func refresh(combatant: Combatant) -> void:
	_tags.refresh(combatant)
	if _battle.get_current() == combatant:
		_hero_panel.refresh(combatant)


func float_text(id: String, text: String, color := FighterTags.NOTE_COLOR, size := 30) -> void:
	_tags.float_text(id, text, color, size)


func add_to_log(text: String) -> void:
	_log.add(text)


func get_log() -> Array[String]:
	return _log.get_entries()


## Mostra uma rolagem de d20 e espera os dados pararem.
func show_roll(
	title: String, roll: Dictionary, roller: Combatant, verdict: String, is_good: bool
) -> void:
	var color := PlayerSlot.COLORS[roller.player] if roller.is_hero() else BattleTexts.ENEMY_COLOR
	await _roll_panel.play(title, roll, color, verdict, is_good)


## Faixa no meio da tela, como "Emboscada!".
func announce(text: String, duration := 1.1) -> void:
	_announcement_label.text = text
	_announcement.show()
	_announcement.modulate.a = 0.0
	var tween := _announcement.create_tween()
	tween.tween_property(_announcement, "modulate:a", 1.0, 0.15)
	tween.tween_interval(duration)
	tween.tween_property(_announcement, "modulate:a", 0.0, 0.25)
	tween.tween_callback(_announcement.hide)


## Passa o comando ao jogador da vez. A resposta vem em `command_chosen`.
func ask(combatant: Combatant) -> void:
	_slot = PlayerRoster.get_slots()[combatant.player]
	_hero_panel.refresh(combatant)
	_open_menus(Mode.MENU, BattleMenu.create(_battle))


## Pergunta a um jogador se ele quer reagir. A resposta vem em `reaction_answered`.
func ask_reaction() -> void:
	var combatant := _battle.find(_battle.reaction.combatant)
	_slot = PlayerRoster.get_slots()[combatant.player]
	_hero_panel.show_fighter(combatant)
	_open_menus(Mode.REACTION, BattleMenu.create_reaction(_battle))


## Verdadeiro enquanto espera um jogador.
func is_asking() -> bool:
	return _mode != Mode.WATCH


## Aponta uma casa do mapa com o mouse, que é de quem usa o teclado.
func point_at(cell: Vector2i, is_click: bool) -> void:
	if not _accepts_mouse():
		return
	if _mode == Mode.MOVE:
		if _battle.grid.area.has_point(cell):
			_cursor = cell
			_show_move()
			if is_click:
				_confirm_move()
	elif _mode == Mode.TARGET:
		var targets: Array = _get_option().targets
		for index in targets.size():
			var target := _battle.find(targets[index])
			if cell in BattleGrid.list_cells(target.cell, target.size):
				_target = index
				_show_target()
				if is_click:
					_confirm_target()
				return


func _stop_asking() -> void:
	_mode = Mode.WATCH
	_slot = null
	_menus.clear()
	_indexes.clear()
	_tags.mark("", "")
	highlight_changed.emit({})


func _show_watching(combatant: Combatant) -> void:
	_command_bar.show_options([], 0)
	_command_bar.show_hint("")
	var text := "" if combatant.creature == null else combatant.creature.description
	_command_bar.show_text("Vez de %s" % combatant.name, text)


func _open_menus(mode: Mode, options: Array[Dictionary]) -> void:
	_mode = mode
	_menus = [options]
	_indexes = [BattleMenu.find_default(options)]
	_show_menu()


## Começa na primeira opção que dá para escolher.
func _find_first_possible(options: Array[Dictionary]) -> int:
	for index in options.size():
		if options[index].problem.is_empty():
			return index
	return 0


func _get_option() -> Dictionary:
	return _menus[-1][_indexes[-1]]


func _show_menu() -> void:
	_tags.mark("", "")
	var options: Array[Dictionary] = []
	options.assign(_menus[-1])
	_command_bar.show_options(options, _indexes[-1])
	_refresh_hint()
	_highlight_option()


func _select(index: int) -> void:
	_indexes[-1] = index
	var options: Array[Dictionary] = []
	options.assign(_menus[-1])
	_command_bar.select(options, index)
	_highlight_option()


## Antes de escolher, o mapa já mostra até onde a opção chega.
func _highlight_option() -> void:
	var option := _get_option()
	var actor := _battle.find(_battle.reaction.combatant) if _mode == Mode.REACTION else (
		_battle.get_current()
	)
	var highlight := {"cursor": actor.cell, "cursor_size": actor.size}
	if _mode == Mode.REACTION:
		var enemy := _battle.find(_battle.reaction.target)
		highlight.targets = BattleGrid.list_cells(enemy.cell, enemy.size)
	elif option.has("moves") and option.problem.is_empty():
		highlight.reach = _list_stops(BattleMoves.find_reach(_battle, actor))
	elif option.has("targets"):
		highlight.targets = _list_target_cells(option)
	highlight_changed.emit(highlight)


func _list_stops(reach: Dictionary[Vector2i, Dictionary]) -> Array[Vector2i]:
	return reach.keys().filter(func(cell: Vector2i) -> bool: return reach[cell].can_stop)


func _list_target_cells(option: Dictionary) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for id: String in option.targets:
		if _battle.find_problem(option.command.merged({"target": id})).is_empty():
			var target := _battle.find(id)
			cells.append_array(BattleGrid.list_cells(target.cell, target.size))
	return cells


func _execute(command: MenuInput.Command) -> void:
	match _mode:
		Mode.MENU, Mode.REACTION:
			_execute_in_menu(command)
		Mode.MOVE:
			if _STEPS.has(command):
				var area := _battle.grid.area
				_cursor = (_cursor + _STEPS[command]).clamp(area.position, area.end - Vector2i.ONE)
				_show_move()
			elif command == MenuInput.Command.CONFIRM:
				_confirm_move()
			elif command == MenuInput.Command.BACK:
				_return_to_menu()
		Mode.TARGET:
			if _STEPS.has(command):
				var step := 1 if command in [MenuInput.Command.RIGHT, MenuInput.Command.DOWN] else -1
				_target = posmod(_target + step, _get_option().targets.size())
				_show_target()
			elif command == MenuInput.Command.CONFIRM:
				_confirm_target()
			elif command == MenuInput.Command.BACK:
				_return_to_menu()


func _execute_in_menu(command: MenuInput.Command) -> void:
	match command:
		MenuInput.Command.LEFT, MenuInput.Command.UP:
			_select(posmod(_indexes[-1] - 1, _menus[-1].size()))
		MenuInput.Command.RIGHT, MenuInput.Command.DOWN:
			_select(posmod(_indexes[-1] + 1, _menus[-1].size()))
		MenuInput.Command.CONFIRM:
			_choose()
		MenuInput.Command.BACK:
			if _menus.size() > 1:
				_menus.pop_back()
				_indexes.pop_back()
				_show_menu()


func _choose() -> void:
	var option := _get_option()
	if not option.problem.is_empty():
		return
	if option.has("accepts"):
		_stop_asking()
		reaction_answered.emit(option.accepts)
	elif option.has("options"):
		_menus.append(option.options)
		_indexes.append(_find_first_possible(option.options))
		_show_menu()
	elif option.has("moves"):
		_mode = Mode.MOVE
		_cursor = _battle.get_current().cell
		_reach = BattleMoves.find_reach(_battle, _battle.get_current())
		_show_move()
	elif option.has("targets"):
		_mode = Mode.TARGET
		_target = 0
		for index: int in option.targets.size():
			if _find_target_problem(option, index).is_empty():
				_target = index
				break
		_show_target()
	else:
		_send(option.command)


func _send(command: Dictionary) -> void:
	_stop_asking()
	command_chosen.emit(command)


func _return_to_menu() -> void:
	_mode = Mode.MENU
	_show_menu()


func _show_move() -> void:
	var actor := _battle.get_current()
	var highlight := {
		"reach": _list_stops(_reach), "cursor": _cursor, "cursor_size": actor.size,
	}
	var problem := "" if _cursor == actor.cell else (
		_battle.find_problem({"do": "move", "to": _cursor})
	)
	var text := "Escolha uma casa. Restam %s m." % Strike.to_meters(actor.get_movement_left())
	if problem.is_empty() and _cursor != actor.cell:
		var path := BattleGrid.trace_path(_reach, _cursor)
		highlight.path = path
		text = "Gasta %s m de %s m." % [
			Strike.to_meters(_reach[_cursor].cost), Strike.to_meters(actor.get_movement_left())
		]
		var threats := BattleMoves.list_threats(_battle, actor, path)
		if not threats.is_empty():
			text += "\nCuidado: %s pode atacar quando você sair de perto." % BattleTexts.join(
				threats.map(func(enemy: Combatant) -> String: return enemy.name)
			)
	_command_bar.show_text("Mover", text, problem)
	_refresh_hint()
	highlight_changed.emit(highlight)


func _confirm_move() -> void:
	if _battle.find_problem({"do": "move", "to": _cursor}).is_empty():
		_send({"do": "move", "to": _cursor})


func _find_target_problem(option: Dictionary, index: int) -> String:
	return _battle.find_problem(option.command.merged({"target": option.targets[index]}))


func _show_target() -> void:
	var option := _get_option()
	var target := _battle.find(option.targets[_target])
	var problem := _find_target_problem(option, _target)
	var text: String = option.text
	var mark := ""
	if option.has("strike") and problem.is_empty():
		var preview := BattleAttacks.preview(
			_battle, _battle.get_current(), option.strike, target
		)
		text = BattleTexts.describe_preview(option.strike, preview)
		mark = "%d%%" % roundi(preview.chance * 100.0)
	_command_bar.show_text(target.name, text, problem)
	_tags.mark(target.id, mark)
	_refresh_hint()
	highlight_changed.emit({
		"targets": _list_target_cells(option), "cursor": target.cell, "cursor_size": target.size,
	})


func _confirm_target() -> void:
	var option := _get_option()
	if _find_target_problem(option, _target).is_empty():
		_send(option.command.merged({"target": option.targets[_target]}))


## Os botões exibidos mudam se outro dispositivo assumir a vaga.
func _refresh_hint() -> void:
	if _mode == Mode.WATCH:
		return
	if _slot.is_missing_controller():
		_command_bar.show_hint("Esperando um controle")
		return
	var hint := "%s: escolher" % InputDevice.get_button_name(
		_slot.device_id, MenuInput.Command.CONFIRM
	)
	if _mode in [Mode.MOVE, Mode.TARGET] or _menus.size() > 1:
		hint += "   %s: voltar" % InputDevice.get_button_name(
			_slot.device_id, MenuInput.Command.BACK
		)
	_command_bar.show_hint(hint)


func _on_command_issued(device_id: int, command: MenuInput.Command) -> void:
	if _is_pause_command(device_id, command):
		pause_requested.emit()
		return
	var slot := PlayerRoster.find_commanded_slot(device_id, command == MenuInput.Command.CONFIRM)
	if slot == null:
		return
	if _mode == Mode.WATCH:
		if command == MenuInput.Command.CONFIRM:
			_roll_panel.skip()
	elif slot == _slot:
		_execute(command)


## Start de qualquer jogador. No teclado, Esc primeiro volta e só depois pausa.
func _is_pause_command(device_id: int, command: MenuInput.Command) -> bool:
	if device_id != InputDevice.KEYBOARD:
		return command == MenuInput.Command.START and PlayerRoster.find_by_device(device_id) != null
	if command != MenuInput.Command.BACK:
		return false
	var is_commanding := _slot != null and _slot.accepts_keyboard()
	return not is_commanding or (_mode in [Mode.MENU, Mode.REACTION] and _menus.size() == 1)


func _accepts_mouse() -> bool:
	var slot := PlayerRoster.find_commanded_by(InputDevice.KEYBOARD)
	return slot != null and slot == _slot and not slot.is_missing_controller()


func _on_option_hovered(index: int) -> void:
	if _accepts_mouse() and _mode in [Mode.MENU, Mode.REACTION]:
		_select(index)


func _on_option_clicked(index: int) -> void:
	if not _accepts_mouse():
		return
	if _mode in [Mode.MOVE, Mode.TARGET]:
		_mode = Mode.MENU
	_select(index)
	_choose()
