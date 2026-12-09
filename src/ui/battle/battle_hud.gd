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

enum Mode { WATCH, MENU, AIM, REACTION }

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
## Vaga do herói que age. Se o dono não veio, quem comanda é outro.
var _player := -1
## Listas de opções abertas, da principal à atual, e a posição escolhida em cada uma.
var _menus: Array[Array] = []
var _indexes: Array[int] = []
## Escolha em andamento no mapa, ou `null`.
var _aim: BattleAim
## O jogador pediu a descrição completa do que escolhe.
var _shows_details := false

@onready var _menu_input: MenuInput = $MenuInput
@onready var _tags: FighterTags = $Tags
@onready var _turn_bar: TurnBar = %TurnBar
@onready var _round_label: Label = %RoundLabel
@onready var _roll_panel: RollPanel = %RollPanel
@onready var _hero_panel: HeroPanel = %HeroPanel
@onready var _command_bar: CommandBar = %CommandBar
@onready var _details_panel: PanelContainer = %Details
@onready var _details: MagicDetails = %MagicDetails
@onready var _log: BattleLog = %BattleLog
@onready var _announcement: PanelContainer = %Announcement
@onready var _announcement_label: Label = %AnnouncementLabel
@onready var _subtitles: SubtitleBox = %SubtitleBox


func _ready() -> void:
	_menu_input.command_issued.connect(MenuSounds.wrap(_on_command_issued))
	_menu_input.set_active(false)
	_command_bar.option_hovered.connect(_on_option_hovered)
	_command_bar.option_clicked.connect(_on_option_clicked)
	PlayerRoster.slots_changed.connect(_on_slots_changed)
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
	NarrationManager.stop(_subtitles.speech)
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


## O mestre descreve a cena sem parar a luta.
func narrate(text: String, voice: Dictionary) -> void:
	var speech := NarrationManager.say(text, voice)
	_subtitles.speech = speech
	await speech.ended
	if _subtitles.speech == speech:
		_subtitles.speech = null


## Passa o comando ao jogador da vez. A resposta vem em `command_chosen`.
func ask(combatant: Combatant) -> void:
	_obey(combatant.player)
	_hero_panel.refresh(combatant)
	_open_menus(Mode.MENU, BattleMenu.create(_battle))


## Pergunta a um jogador se ele quer reagir. A resposta vem em `reaction_answered`.
func ask_reaction() -> void:
	var combatant := _battle.find(_battle.reaction.combatant)
	_obey(combatant.player)
	_hero_panel.show_fighter(combatant)
	_open_menus(Mode.REACTION, BattleMenu.create_reaction(_battle))


func _obey(player: int) -> void:
	_player = player
	_slot = PlayerRoster.get_commander(player)


## O dono de um herói pode chegar no meio da vez dele.
func _on_slots_changed() -> void:
	if is_asking():
		_obey(_player)
		_refresh_hint()


## Verdadeiro enquanto espera um jogador.
func is_asking() -> bool:
	return _mode != Mode.WATCH


## Aponta uma casa do mapa com o mouse, que é de quem usa o teclado.
func point_at(cell: Vector2i, is_click: bool) -> void:
	if not _accepts_mouse():
		return
	if _mode == Mode.AIM and _aim.point_at(cell):
		_show_aim()
		if is_click:
			_confirm_aim()


func _stop_asking() -> void:
	_mode = Mode.WATCH
	_slot = null
	_menus.clear()
	_indexes.clear()
	_aim = null
	_tags.mark({})
	_details_panel.hide()
	highlight_changed.emit({})


func _show_watching(combatant: Combatant) -> void:
	_command_bar.show_options([], 0)
	_command_bar.show_hint("")
	var text := "" if combatant.creature == null else combatant.creature.description
	_command_bar.show_text("Vez de %s" % combatant.name, text)


func _open_menus(mode: Mode, options: Array[Dictionary]) -> void:
	_mode = mode
	_shows_details = false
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
	_tags.mark({})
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
	_refresh_hint()
	_highlight_option()


## Só por pedido, para a luta não se encher de texto.
func _refresh_details() -> void:
	var option := _get_option()
	_details_panel.visible = _shows_details and _has_details(option)
	if not _details_panel.visible:
		return
	if option.has("spell"):
		_details.show_spell(option.spell, _battle.get_current().magic, option.command.slot)
	else:
		_details.show_talent(option.talent, _battle.get_current().talents)


func _has_details(option: Dictionary) -> bool:
	return option.has("spell") or option.has("talent")


## Antes de escolher, o mapa já mostra até onde a opção chega.
func _highlight_option() -> void:
	_refresh_details()
	var option := _get_option()
	var actor := _battle.find(_battle.reaction.combatant) if _mode == Mode.REACTION else (
		_battle.get_current()
	)
	var highlight := {"cursor": actor.cell, "cursor_size": actor.size}
	if _mode == Mode.REACTION:
		var enemy := _battle.find(_battle.reaction.target)
		highlight.targets = BattleGrid.list_cells(enemy.cell, enemy.size)
	elif option.has("moves") and option.problem.is_empty():
		highlight.reach = MoveAim.list_stops(BattleMoves.find_reach(_battle, actor))
	elif option.has("targets"):
		highlight.targets = TargetAim.list_cells(_battle, option)
	highlight_changed.emit(highlight)


func _execute(command: MenuInput.Command) -> void:
	match _mode:
		Mode.MENU, Mode.REACTION:
			_execute_in_menu(command)
		Mode.AIM:
			_execute_in_aim(command)


func _execute_in_aim(command: MenuInput.Command) -> void:
	if _STEPS.has(command):
		_aim.step(_STEPS[command])
		_show_aim()
	elif command == MenuInput.Command.CONFIRM:
		_confirm_aim()
	elif command == MenuInput.Command.BACK:
		if _aim.undo():
			_show_aim()
		else:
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
		MenuInput.Command.JOURNAL:
			_shows_details = not _shows_details
			MenuSounds.touch()
			_refresh_details()


func _choose() -> void:
	var option := _get_option()
	if not option.problem.is_empty():
		MenuSounds.say(MenuSounds.REFUSED)
		return
	MenuSounds.touch()
	if option.has("accepts"):
		_stop_asking()
		reaction_answered.emit(option.accepts)
	elif option.has("options"):
		_menus.append(option.options)
		_indexes.append(_find_first_possible(option.options))
		_show_menu()
	elif option.has("moves") or option.has("targets") or option.has("aims"):
		_mode = Mode.AIM
		_details_panel.hide()
		_aim = BattleAim.create(_battle, option)
		_show_aim()
	else:
		_send(option.command)


func _send(command: Dictionary) -> void:
	_stop_asking()
	command_chosen.emit(command)


func _return_to_menu() -> void:
	_mode = Mode.MENU
	_aim = null
	_tags.mark({})
	_show_menu()


## Mostra no mapa o que está sendo escolhido.
func _show_aim() -> void:
	MenuSounds.touch()
	var view := _aim.describe()
	_command_bar.show_text(view.title, view.text, view.problem)
	_tags.mark(view.marks)
	_refresh_hint()
	highlight_changed.emit(view.highlight)


func _confirm_aim() -> void:
	var command := _aim.confirm()
	if command.is_empty():
		_show_aim()
		MenuSounds.say(MenuSounds.REFUSED)
	else:
		_send(command)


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
	if _mode == Mode.AIM or _menus.size() > 1:
		hint += "   %s: voltar" % InputDevice.get_button_name(
			_slot.device_id, MenuInput.Command.BACK
		)
	if _mode == Mode.MENU and _has_details(_get_option()):
		hint += "   %s: detalhes" % InputDevice.get_button_name(
			_slot.device_id, MenuInput.Command.JOURNAL
		)
	if _slot.index != _player:
		hint = "%s joga por %s    %s" % [
			_slot.sheet.character_name, _battle.get_current().name
			if _mode != Mode.REACTION else _battle.find(_battle.reaction.combatant).name, hint
		]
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
	if _mode == Mode.AIM:
		_mode = Mode.MENU
	_select(index)
	_choose()
