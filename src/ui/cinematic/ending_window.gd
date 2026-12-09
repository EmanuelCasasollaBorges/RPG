class_name EndingWindow
extends AdventureWindow
## Resumo do fim da campanha: o grupo, o que ele fez, o que veio disso e os créditos da história.
##
## Só fala do que o grupo viveu. Uma missão que ninguém aceitou e um fim que não aconteceu não
## aparecem.

const _GUARD_TIME := 0.6
const _FIGURE_SIZE := Vector2(128, 132)
const _CARD_WIDTH := 230.0
const _MAX_HEIGHT := 400.0
const _TEXT_STYLE := &"InkLabel"
const _STRONG_STYLE := &"InkStrongLabel"

## Música do fim, ou vazio para a da cena.
var music := ""

## Cada página tem `title` e `lines`, como em `TextPages.split_lines`. A primeira mostra o grupo.
var _pages: Array[Dictionary] = []
var _page := 0
var _guard := 0.0
## Quem já confirmou a última página.
var _votes := GroupVote.new()
var _story: Story
var _exports: Dictionary[int, String] = {}

@onready var _title_label: Label = %TitleLabel
@onready var _name_label: Label = %NameLabel
@onready var _heroes: HBoxContainer = %Heroes
@onready var _line_box: VBoxContainer = %Lines
@onready var _page_label: Label = %PageLabel


## `played` é o tempo de jogo, em segundos.
func open(story: Story, narration_id: String, played: int) -> void:
	_story = story
	_exports.clear()
	var narration: Dictionary = story.campaign.narrations[narration_id]
	music = narration.music
	_show_title(_title_label, narration.closing.title)
	_show_heroes(story)
	_pages = [{"title": story.campaign.name, "lines": _list_deeds(story, played)}]
	var consequences: Array[Array] = []
	for consequence: Dictionary in narration.closing.consequences:
		if story.is_met(consequence["if"]):
			consequences.append([consequence.text, _TEXT_STYLE])
	_add_pages("O que ficou", consequences)
	_add_pages("Missões", _list_quests(story))
	var credits: Array[Array] = []
	for line: String in narration.closing.credits:
		credits.append([line, _TEXT_STYLE])
	_add_pages("Créditos", credits)
	_votes.clear()
	_show_page(0)
	_show_for(null)


func _get_opening_sound() -> String:
	return ""


func _process(delta: float) -> void:
	_guard = maxf(_guard - delta, 0.0)


func _gui_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
		if _accepts_mouse():
			_execute_for(
				PlayerRoster.find_commanded_by(InputDevice.KEYBOARD), MenuInput.Command.CONFIRM
			)


func _execute_for(slot: PlayerSlot, command: MenuInput.Command) -> void:
	if _guard > 0.0:
		return
	match command:
		MenuInput.Command.PREVIOUS:
			if _page == 0:
				_export_hero(slot)
		MenuInput.Command.LEFT, MenuInput.Command.UP:
			_turn_to(_page - 1)
		MenuInput.Command.RIGHT, MenuInput.Command.DOWN:
			_turn_to(_page + 1)
		MenuInput.Command.CONFIRM:
			if not _is_last_page():
				_turn_to(_page + 1)
				return
			MenuSounds.touch()
			_votes.add(slot)
			_count_votes()


func _get_hint(confirm: String) -> String:
	var hint := _get_navigation_hint(confirm)
	if _page == 0 and _votes.is_empty() and _can_export():
		hint += " · %s: guardar meu herói" % _get_button_names(MenuInput.Command.PREVIOUS)
	return hint


func _get_navigation_hint(confirm: String) -> String:
	if not _is_last_page():
		return "%s: próxima página" % confirm
	if _votes.is_empty():
		var is_for_all := GroupVote.list_voters().size() > 1
		return ("%s, todos: voltar ao mundo" if is_for_all else "%s: voltar ao mundo") % confirm
	return _votes.describe_missing()


func _can_export() -> bool:
	for player in _story.heroes:
		if not _exports.has(player) and _story.get_hero(player).get_next_level() == 0:
			return true
	return false


func _export_hero(slot: PlayerSlot) -> void:
	var player := slot.index
	if not _story.heroes.has(player) or _exports.has(player):
		return
	var hero := _story.get_hero(player)
	if hero.get_next_level() > 0:
		_hint_label.text = "Conclua a evolução do herói antes de guardar a ficha."
		return
	var copy := hero.create_continuation()
	var error := CharacterStore.save(copy)
	if error == OK:
		_exports[player] = copy.id
		_hint_label.text = "Ficha de %s guardada em Meus personagens." % copy.character_name
	else:
		_hint_label.text = "Não foi possível guardar a ficha. Tente novamente."


func _on_slots_changed() -> void:
	super()
	# Quem faltava pode ter ficado sem controle.
	if visible and not _votes.is_empty():
		_count_votes()


func _count_votes() -> void:
	if _votes.is_complete():
		_close()
	else:
		_refresh_player()


func _is_last_page() -> bool:
	return _page == _pages.size() - 1


func _turn_to(page: int) -> void:
	if page >= 0 and page < _pages.size():
		MenuSounds.say(MenuSounds.PAGE)
		_votes.clear()
		_show_page(page)


func _show_page(page: int) -> void:
	_guard = _GUARD_TIME
	_page = page
	_name_label.text = _pages[page].title
	_heroes.visible = page == 0
	TextPages.show_lines(_pages[page].lines, _line_box)
	for label: Label in _line_box.get_children():
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_page_label.text = "Página %d de %d" % [page + 1, _pages.size()] if _pages.size() > 1 else ""
	_refresh_player()


func _add_pages(title: String, lines: Array[Array]) -> void:
	for page in TextPages.split_lines(lines, _line_box, _MAX_HEIGHT):
		_pages.append({"title": title, "lines": page})


func _show_heroes(story: Story) -> void:
	for card in _heroes.get_children():
		_heroes.remove_child(card)
		card.queue_free()
	for player in story.heroes:
		var sheet := story.heroes[player]
		var card := VBoxContainer.new()
		card.custom_minimum_size.x = _CARD_WIDTH
		_heroes.add_child(card)
		var figure := HeroFigure.new()
		figure.custom_minimum_size = _FIGURE_SIZE
		figure.size_flags_horizontal = SIZE_SHRINK_CENTER
		card.add_child(figure)
		figure.display(sheet)
		for line: Array in [
			[sheet.character_name, _STRONG_STYLE],
			["%s, nível %d" % [sheet.character_class.display_name, sheet.level], _TEXT_STYLE],
		]:
			var label := Label.new()
			label.theme_type_variation = line[1]
			label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			label.clip_text = true
			label.text = line[0]
			card.add_child(label)


func _list_deeds(story: Story, played: int) -> Array[Array]:
	var deeds := PackedStringArray(["Tempo de jogo: %s" % SaveTexts.get_played(played)])
	if story.campaign.clock != null:
		var days := story.clock.get_day()
		deeds.append("A aventura durou %s" % ("1 dia" if days == 1 else "%d dias" % days))
	var started := story.get_started_quests()
	var completed := started.filter(_is_completed.bind(story)).size()
	if not started.is_empty():
		deeds.append("Missões cumpridas: %d de %d" % [completed, started.size()])
	return [["\n".join(deeds), _TEXT_STYLE]]


## Primeiro as cumpridas, depois as que fracassaram ou ficaram no caminho.
func _list_quests(story: Story) -> Array[Array]:
	var lines: Array[Array] = []
	for wants_completed: bool in [true, false]:
		for quest_id in story.get_started_quests():
			if _is_completed(quest_id, story) == wants_completed:
				var state := QuestTexts.get_state_name(story.get_quest_state(quest_id)).to_lower()
				lines.append([
					"%s: %s" % [story.campaign.find_quest(quest_id).name, state], _TEXT_STYLE
				])
	return lines


func _is_completed(quest_id: String, story: Story) -> bool:
	return story.get_quest_state(quest_id) == QuestLog.COMPLETED
