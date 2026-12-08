class_name CampWindow
extends AdventureWindow
## O que o grupo faz em um acampamento ou em uma hospedagem. Qualquer um escolhe.
##
## As outras janelas abrem por cima, e esta volta quando elas fecham. O jogo pode ser salvo com ela
## aberta.

## Alguém quer descansar. `kind` é um dos `Hero.RESTS`.
signal rest_requested(kind: String)

## Parte da tela que a janela deixa livre, para a câmera enquadrar o grupo nela.
const FREE_AREA := Rect2(484.0, 40.0, 764.0, 500.0)
## O que sobra embaixo dela, para as narrações.
const BANNER_AREA := Rect2(484.0, 540.0, 764.0, 148.0)

const _ROW_SCENE := preload("res://src/ui/common/menu_row.tscn")
const _ROW_HEIGHT := 40.0
const _BACK := "back"
const _LEAVE := "leave"
## Por quanto tempo ignora os botões: a janela abre no meio da ação de alguém.
const _GUARD_TIME := 0.3

var _story: Story
## Grava a aventura. Retorna o que impediu, ou vazio.
var _save: Callable
## Cada linha tem `id`, `title`, `text`, que explica a ação, e `problem`, se ela não puder acontecer.
var _options: Array[Dictionary] = []
var _cursor := 0
var _is_talking := false
## Resposta à última ação, até o próximo comando.
var _message := ""
var _guard := 0.0

@onready var _title_label: Label = %TitleLabel
@onready var _moment_label: Label = %MomentLabel
@onready var _supplies_label: Label = %SuppliesLabel
@onready var _row_box: VBoxContainer = %Rows
@onready var _text_label: Label = %TextLabel


func _process(delta: float) -> void:
	_guard = maxf(_guard - delta, 0.0)


## Mostra o lugar em que o grupo já está.
func open(story: Story, save: Callable) -> void:
	_story = story
	_save = save
	_cursor = 0
	_is_talking = false
	_message = str(story.resting.get_place().text)
	_guard = _GUARD_TIME
	_show_title(_title_label, story.resting.get_place().name)
	_show_for(null)
	_refresh()


## O descanso, as mochilas ou a hora podem ter mudado.
func resume() -> void:
	_guard = _GUARD_TIME
	super()
	_refresh()


func _get_hint(confirm: String) -> String:
	return "%s: escolher" % confirm


func _execute_for(slot: PlayerSlot, command: MenuInput.Command) -> void:
	if _guard > 0.0:
		return
	match command:
		MenuInput.Command.UP:
			_select(_cursor - 1)
		MenuInput.Command.DOWN:
			_select(_cursor + 1)
		MenuInput.Command.CONFIRM:
			_choose(slot)
		MenuInput.Command.BACK:
			# A última linha é sempre a de sair.
			if _is_talking:
				_show_talks(false)
			else:
				_select(_options.size() - 1)
		MenuInput.Command.JOURNAL:
			GameEvents.publish(GameEvent.JOURNAL_REQUESTED)
		MenuInput.Command.INVENTORY:
			GameEvents.publish(GameEvent.INVENTORY_REQUESTED, {"player": slot.index})


func _select(index: int) -> void:
	_cursor = wrapi(index, 0, _options.size())
	_message = ""
	_refresh()


func _choose(slot: PlayerSlot) -> void:
	var option := _options[_cursor]
	_message = option.problem
	if not option.problem.is_empty():
		_refresh()
		MenuSounds.say(MenuSounds.REFUSED)
		return
	MenuSounds.touch()
	if _is_talking:
		if option.id == _BACK:
			_show_talks(false)
		else:
			_story.resting.hear(option.id, slot.index)
		return
	match option.id:
		Hero.SHORT_REST, Hero.LONG_REST:
			rest_requested.emit(option.id)
		"talk":
			_show_talks(true)
		"bags":
			GameEvents.publish(GameEvent.INVENTORY_REQUESTED, {"player": slot.index})
		"magic":
			GameEvents.publish(GameEvent.GRIMOIRE_REQUESTED, {"player": slot.index})
		"journal":
			GameEvents.publish(GameEvent.JOURNAL_REQUESTED)
		"wait":
			_message = _story.resting.wait()
			if _message.is_empty():
				var period := _story.clock.get_period()
				_message = "O tempo passa. Agora é %s." % TimeTexts.PERIOD_NAMES[period]
			_refresh()
		"save":
			_message = _save.call()
			if _message.is_empty():
				_message = "Aventura salva."
			else:
				MenuSounds.say(MenuSounds.REFUSED)
			_refresh()
		_LEAVE:
			_close()


func _show_talks(is_talking: bool) -> void:
	_is_talking = is_talking
	_cursor = 0
	_message = ""
	_refresh()


func _refresh() -> void:
	_options = _list_talks() if _is_talking else _list_actions()
	_cursor = clampi(_cursor, 0, _options.size() - 1)
	_moment_label.visible = _story.campaign.clock != null
	_moment_label.text = TimeTexts.get_moment(_story.clock)
	_supplies_label.text = "Refeições: %d    Ouro: %s" % [
		_story.goods.count_food(), Purse.describe(_story.goods.purse.copper)
	]
	for row in _row_box.get_children():
		_row_box.remove_child(row)
		row.queue_free()
	for index in _options.size():
		var row: MenuRow = _ROW_SCENE.instantiate()
		_row_box.add_child(row)
		row.custom_minimum_size.y = _ROW_HEIGHT
		row.set_title(_options[index].title)
		row.is_dim = not _options[index].problem.is_empty()
		row.is_selected = index == _cursor
		row.clicked.connect(_on_row_clicked.bind(index))
	var option := _options[_cursor]
	_text_label.text = _message
	if _message.is_empty():
		_text_label.text = option.text if option.problem.is_empty() else option.problem


func _list_actions() -> Array[Dictionary]:
	var resting := _story.resting
	var options: Array[Dictionary] = []
	for kind in Hero.RESTS:
		if kind not in resting.get_place().rests:
			continue
		options.append(_create_option(
			kind, _get_rest_title(kind),
			"%s. %s" % [RestTexts.get_duration(_story, kind), RestTexts.get_cost(_story, kind)],
			resting.find_problem(kind)
		))
	var talks := resting.list_talks()
	if not talks.is_empty():
		var news := talks.filter(func(talk: Dictionary) -> bool: return talk.is_new).size()
		options.append(_create_option(
			"talk", "Conversar" if news == 0 else "Conversar (%d)" % news, "O que se diz junto ao fogo."
			if resting.is_camping() else "O que se diz à mesa."
		))
	options.append_array([
		_create_option("bags", "Mochilas", "Itens, equipamento, poções e o que mais cada um levar."),
		_create_option("magic", "Magias e talentos", "Depois de dormir, dá para trocar as preparadas."),
		_create_option("journal", "Diário", "Missões, anotações e testes."),
		_create_option("wait", "Esperar", "Até a próxima parte do dia. Não recupera nada."),
		_create_option("save", "Salvar", "Guarda a aventura agora."),
		_create_option(
			_LEAVE, "Levantar acampamento" if resting.is_camping() else "Voltar à aventura",
			"O grupo segue viagem."
		),
	])
	return options


func _get_rest_title(kind: String) -> String:
	if kind == Hero.LONG_REST and _story.resting.is_at_inn():
		var cost := _story.resting.get_cost()
		return "Passar a noite (%s)" % ("de graça" if cost == 0 else Purse.describe(cost))
	return RestTexts.get_title(kind)


func _list_talks() -> Array[Dictionary]:
	var options: Array[Dictionary] = []
	for talk in _story.resting.list_talks():
		var text := "" if talk.is_new else "O grupo já falou disso."
		options.append(_create_option(talk.id, talk.name, text))
	options.append(_create_option(_BACK, "Voltar", ""))
	return options


func _create_option(id: String, title: String, text: String, problem := "") -> Dictionary:
	return {"id": id, "title": title, "text": text, "problem": problem}


func _on_row_clicked(index: int) -> void:
	if not _accepts_mouse() or _guard > 0.0:
		return
	if index == _cursor:
		_choose(PlayerRoster.find_commanded_by(InputDevice.KEYBOARD))
	else:
		_select(index)
