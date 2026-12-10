class_name AdventureUi
extends CanvasLayer
## Interface da aventura: avisos, acompanhamento das missões e janelas, uma de cada vez.
##
## O que chega com uma janela aberta espera a vez, na ordem. As exceções são a conversa, o diário, a
## mochila e o grimório, que só fazem sentido na hora em que o jogador os pede. A janela do acampamento
## dá a vez a todas as outras e volta depois delas. O diário dá a vez à narração que mostra de novo.

## Uma janela abriu e o grupo deve esperar.
signal window_opened
## Não há mais janela aberta.
signal window_closed
## Alguém pediu pausa com uma janela aberta, que recebe os botões no lugar do menu.
signal pause_requested

## Tempo sem avanço depois do qual o acompanhamento destaca o caminho, e depois o mestre lembra o
## objetivo em voz alta, uma vez por objetivo.
const LOST_TIME := 150.0
const HINT_TIME := 300.0

## Durante uma viagem, nenhuma janela abre. O que for pedido espera.
var is_on_hold := false:
	set(value):
		is_on_hold = value
		_refresh_overlays()
		if not value:
			_open_next()
## A tela está toda escura: uma cena começa sem apagar o mundo antes.
var is_dark := false

var _story: Story
## Janela aberta, ou `null`.
var _window: AdventureWindow
## Pedidos que esperam a janela atual fechar.
var _waiting: Array[GameEvent] = []
## Janelas que esperam a atual, e a última volta primeiro: a conversa, durante um teste, e o
## acampamento.
var _suspended: Array[AdventureWindow] = []
## Recebe a vaga e o alcance em pés, e retorna os objetos que uma magia alcança.
var _list_objects: Callable
## Recebe o objeto, a vaga, a magia e o espaço, e a conjura no mapa.
var _cast_on_object: Callable
## Grava a aventura. Retorna o que impediu, ou vazio.
var _save: Callable
## Retorna o tempo de jogo, em segundos.
var _get_played: Callable
## Música pedida pela janela aberta, ou vazio para a da cena.
var _music := ""
## Segundos de exploração sem nenhum avanço, e o objetivo de que o mestre já lembrou sozinho.
var _idle := 0.0
var _hinted := ""
var _confirm_box: ConfirmBox = preload("res://src/ui/common/confirm_box.tscn").instantiate()

@onready var _prompts: InteractionPrompts = $InteractionPrompts
@onready var _waiting_notice: WaitingNotice = $WaitingNotice
@onready var _place_title: PlaceTitle = $PlaceTitle
@onready var _tracker: QuestTracker = $QuestTracker
@onready var _notices: Control = $Notices
@onready var _notice: QuestNotice = $Notices/QuestNotice
@onready var _save_notice: SaveNotice = $SaveNotice
@onready var _banner: NarrationBanner = $NarrationBanner
@onready var _dialogue_box: DialogueBox = $DialogueBox
@onready var _reading_window: ReadingWindow = $ReadingWindow
@onready var _journal_window: JournalWindow = $JournalWindow
@onready var _region_window: RegionWindow = $RegionWindow
@onready var _narration_window: NarrationWindow = $NarrationWindow
@onready var _check_window: CheckWindow = $CheckWindow
@onready var _inventory_window: InventoryWindow = $InventoryWindow
@onready var _shop_window: ShopWindow = $ShopWindow
@onready var _loot_window: LootWindow = $LootWindow
@onready var _grimoire_window: GrimoireWindow = $GrimoireWindow
@onready var _growth_window: GrowthWindow = $GrowthWindow
@onready var _camp_window: CampWindow = $CampWindow
@onready var _rest_window: RestWindow = $RestWindow
@onready var _cinematic_window: CinematicWindow = $CinematicWindow
@onready var _ending_window: EndingWindow = $EndingWindow
@onready var _fade: ScreenFade = $CinematicFade
@onready var _windows: Array[AdventureWindow] = [
	_dialogue_box, _reading_window, _journal_window, _narration_window, _check_window,
	_inventory_window, _shop_window, _loot_window, _grimoire_window, _growth_window,
	_camp_window, _rest_window, _cinematic_window, _ending_window, _region_window,
]


func _ready() -> void:
	for window in _windows:
		window.closed.connect(_on_window_closed)
		window.pause_requested.connect(pause_requested.emit)
	_camp_window.rest_requested.connect(_open_rest)
	_journal_window.replay_requested.connect(_replay)
	_journal_window.recap_requested.connect(show_recap)
	add_child(_confirm_box)
	_cinematic_window.music_changed.connect(_refresh_music)
	GameEvents.published.connect(_on_event_published)


func setup(
	story: Story, party: Party, list_objects: Callable, cast_on_object: Callable, save: Callable,
	get_played: Callable
) -> void:
	_story = story
	_save = save
	_get_played = get_played
	_list_objects = list_objects
	_cast_on_object = cast_on_object
	_prompts.setup(party)
	_tracker.setup(story)
	_notice.setup(story)
	_banner.setup(story, party)
	PlayerRoster.slots_changed.connect(offer_growth)


func _unhandled_input(event: InputEvent) -> void:
	if has_window() or is_on_hold:
		return
	if _find_presser(event, Gamepad.JOURNAL_BUTTON, Keyboard.JOURNAL_KEYS) != null:
		get_viewport().set_input_as_handled()
		GameEvents.publish(GameEvent.JOURNAL_REQUESTED)
		return
	var slot := _find_presser(event, Gamepad.MAP_BUTTON, Keyboard.MAP_KEYS)
	if slot != null and _story.atlas.has_region():
		get_viewport().set_input_as_handled()
		GameEvents.publish(GameEvent.REGION_MAP_REQUESTED, {"player": slot.index})
		return
	slot = _find_presser(event, Gamepad.INVENTORY_BUTTON, Keyboard.INVENTORY_KEYS)
	if slot != null:
		get_viewport().set_input_as_handled()
		GameEvents.publish(GameEvent.INVENTORY_REQUESTED, {"player": slot.index})
		return
	slot = _find_presser(event, Gamepad.GRIMOIRE_BUTTON, Keyboard.GRIMOIRE_KEYS)
	if slot != null:
		get_viewport().set_input_as_handled()
		GameEvents.publish(GameEvent.GRIMOIRE_REQUESTED, {"player": slot.index})


## Quem apertou o botão ou uma das teclas, ou `null`. Só vale de quem está jogando: um controle livre
## primeiro precisa assumir uma vaga.
func _find_presser(event: InputEvent, button: JoyButton, keys: Array[Key]) -> PlayerSlot:
	var slot: PlayerSlot = null
	if Gamepad.is_button_press(event, button):
		slot = PlayerRoster.find_by_device(event.device)
	elif Keyboard.is_key_press(event, keys):
		slot = PlayerRoster.find_commanded_by(InputDevice.KEYBOARD)
	return null if slot == null or slot.is_missing_controller() else slot


func has_window() -> bool:
	return _window != null or _confirm_box.visible


func _process(delta: float) -> void:
	if _story == null or has_window() or is_on_hold or _is_camping():
		return
	_idle += delta
	_tracker.is_lost = _idle >= LOST_TIME
	if _idle < HINT_TIME:
		return
	var objectives := _story.guide.list_objectives()
	var key := "" if objectives.is_empty() else "%s/%s" % [_story.guide.get_tracked_quest(), objectives[0].id]
	if key != _hinted:
		_hinted = key
		var parts := Journey.list_help_parts(_story)
		parts.append(_story.campaign.recaps.texts.get("lost", ""))
		for part in parts:
			if not part.is_empty():
				_banner.announce({"narration": "", "title": "Dica do mestre", "text": part, "voice": {}, "wait": false})
	_idle = LOST_TIME


## O grupo avançou: as dicas de quem está perdido recomeçam a contar.
func _note_progress() -> void:
	_idle = 0.0
	_tracker.is_lost = false


## O mestre conta várias falas seguidas numa janela. Uma janela aberta, como o diário, espera.
func tell(title: String, parts: Array[String]) -> void:
	if parts.is_empty():
		return
	var had_window := _window != null
	if had_window:
		_suspend()
	_window = _narration_window
	_narration_window.tell(title, parts)
	_refresh_overlays()
	if not had_window:
		window_opened.emit()


## "O que aconteceu até agora?": só o que o grupo já viveu.
func show_recap() -> void:
	tell("Nossa jornada até aqui", Journey.list_recap_parts(_story))


## O mestre diz o objetivo acompanhado, onde ele fica e por onde seguir. Nunca a solução.
func show_help() -> void:
	_note_progress()
	tell("Ajuda do mestre", Journey.list_help_parts(_story))


## Na volta a uma aventura já começada, oferece ouvir o que aconteceu. Retorna depois da resposta.
func offer_recap() -> void:
	if _story.get_started_quests().is_empty():
		return
	window_opened.emit()
	var accepts := await _confirm_box.ask(
		"Bem-vindos de volta!", "Querem ouvir o mestre contar o que aconteceu até agora?",
		"Ouvir a recapitulação", "Seguir jogando"
	)
	if accepts:
		show_recap()
	else:
		window_closed.emit()


## A dica fica no alto, à direita: só a conversa, que ocupa o pé da tela, a deixa aparecer.
func allows_tips() -> bool:
	return _window == null or _window is DialogueBox


## Passa à frente das outras janelas a cena que esperar a vez. Retorna `false` se não houver.
func put_cinematic_first() -> bool:
	for request in _waiting:
		if _is_cinematic(request):
			_waiting.erase(request)
			_waiting.push_front(request)
			return true
	return false


## Verdadeiro se outra janela pode abrir agora.
func _can_open() -> bool:
	return not is_on_hold and (_window == null or _window == _camp_window)


## Explica por que a interface impede de gravar, ou retorna vazio.
func find_save_problem() -> String:
	if _window == _dialogue_box or _dialogue_box in _suspended:
		return "Terminem a conversa para salvar."
	if _window == _check_window:
		return "Terminem o teste para salvar."
	if _window == _rest_window:
		return "Terminem o descanso para salvar."
	if not _can_open() or not _waiting.is_empty():
		return "Fechem a janela aberta para salvar."
	return ""


## Avisa que a aventura foi gravada ou, com `problem`, por que não foi.
func show_save_result(problem: String) -> void:
	_save_notice.announce(problem, CampWindow.FREE_AREA if _is_camping() else Rect2())


## Mostra quem falta chegar a uma saída. Ninguém, para esconder o aviso.
func show_missing(missing: Array[PlayerSlot]) -> void:
	_waiting_notice.show_missing(missing)


func _on_event_published(event: GameEvent) -> void:
	match event.type:
		GameEvent.QUEST_STARTED, GameEvent.OBJECTIVE_COMPLETED, GameEvent.MAP_ENTERED, \
		GameEvent.DIALOGUE_STARTED, GameEvent.ADVENTURE_RESUMED:
			_note_progress()
	match event.type:
		GameEvent.QUEST_STARTED:
			# O mestre explica a missão nova assim que o grupo estiver livre.
			var quest := _story.campaign.find_quest(event.data.quest)
			_banner.announce({
				"narration": "", "title": "Nova missão: %s" % quest.name, "text": quest.description,
				"voice": {}, "wait": false,
			})
		GameEvent.DECISION_MADE:
			var text: String = _story.campaign.recaps.decisions.get(event.data.decision, {}).get(
				event.data.choice, ""
			)
			if not text.is_empty():
				_banner.announce({
					"narration": "", "title": "Uma escolha do grupo", "text": text, "voice": {},
					"wait": false,
				})
	match event.type:
		GameEvent.MAP_ENTERED, GameEvent.ADVENTURE_RESUMED:
			_place_title.announce(_story.campaign.maps[event.data.map].name)
		GameEvent.DIALOGUE_REQUESTED, GameEvent.JOURNAL_REQUESTED, GameEvent.INVENTORY_REQUESTED, \
		GameEvent.GRIMOIRE_REQUESTED, GameEvent.REGION_MAP_REQUESTED:
			if _can_open():
				_open(event)
		GameEvent.READING_REQUESTED, GameEvent.SHOP_REQUESTED, GameEvent.GROWTH_REQUESTED, \
		GameEvent.CAMP_STARTED, GameEvent.INN_REQUESTED, GameEvent.CAMPAIGN_ENDED:
			_wait_turn(event)
		GameEvent.REWARD_GRANTED:
			if not LootWindow.list_shares(_story, event.data.items).is_empty():
				_wait_turn(event)
		GameEvent.CHECK_REQUESTED:
			if _window == _dialogue_box and _dialogue_box.is_waiting():
				# A conversa continua depois do teste, que acabou de ser pedido e sempre abre.
				_suspend()
				_open(event)
			else:
				_wait_turn(event)
		GameEvent.NARRATION_REQUESTED:
			if event.data.wait:
				_wait_turn(event)
			else:
				_banner.announce(event.data)


func _wait_turn(request: GameEvent) -> void:
	_waiting.append(request)
	_open_next()


func _open_next() -> void:
	while _can_open() and not _waiting.is_empty():
		_open(_waiting.pop_front())


func _is_cinematic(request: GameEvent) -> bool:
	return (
		request.type == GameEvent.NARRATION_REQUESTED and not request.data.narration.is_empty()
		and not _story.campaign.narrations[request.data.narration].shots.is_empty()
	)


## A janela aberta espera a próxima fechar.
func _suspend() -> void:
	_suspended.append(_window)
	_window.suspend()
	_window = null


## O grupo vai descansar no lugar em que está.
func _open_rest(kind: String) -> void:
	var present: Array[int] = []
	for slot in PlayerRoster.get_present_slots():
		present.append(slot.index)
	var session := _story.resting.open(kind, present)
	if session == null:
		return
	_suspend()
	_window = _rest_window
	_rest_window.open(_story, session, PlayerRoster.get_occupied_slots())
	_refresh_overlays()


## Mostra de novo uma narração, e depois volta ao diário.
func _replay(narration_id: String) -> void:
	var narration: Dictionary = _story.campaign.narrations[narration_id]
	_suspend()
	if narration.shots.is_empty():
		_window = _narration_window
		_narration_window.replay(narration)
	else:
		_window = _cinematic_window
		_cinematic_window.open(_story.campaign, narration_id, false, true)
	_refresh_overlays()


func _open(request: GameEvent) -> void:
	var camp := _window
	if camp != null:
		_suspend()
	_show(request)
	if not has_window() and camp != null:
		_resume_suspended()
	elif has_window():
		_refresh_overlays()
		window_opened.emit()


## Abre a janela do pedido, se ele ainda fizer sentido.
func _show(request: GameEvent) -> void:
	match request.type:
		GameEvent.DIALOGUE_REQUESTED:
			_window = _dialogue_box
			_open_dialogue(request.data)
		GameEvent.READING_REQUESTED:
			_window = _reading_window
			_reading_window.open(
				request.data.title, request.data.pages, _get_slot(request.data.player)
			)
		GameEvent.JOURNAL_REQUESTED:
			_window = _journal_window
			_journal_window.open(_story)
		GameEvent.REGION_MAP_REQUESTED:
			if not _story.atlas.has_region():
				return
			_window = _region_window
			_region_window.open(_story, _get_slot(request.data.player))
		GameEvent.INVENTORY_REQUESTED:
			_window = _inventory_window
			_inventory_window.open(_story, _get_slot(request.data.player))
		GameEvent.GRIMOIRE_REQUESTED:
			_window = _grimoire_window
			_grimoire_window.open(
				_story, _get_slot(request.data.player), _list_objects, _cast_on_object
			)
		GameEvent.GROWTH_REQUESTED:
			if GrowthWindow.is_automatic:
				_story.grow_alone()
			# O mesmo nível pode ter sido pedido por mais de uma recompensa.
			if GrowthWindow.list_slots(_story).is_empty():
				return
			_window = _growth_window
			_growth_window.open(_story)
		GameEvent.SHOP_REQUESTED:
			_window = _shop_window
			_shop_window.open(_story, request.data.shop, _get_slot(request.data.player))
		GameEvent.REWARD_GRANTED:
			# Enquanto esperava a vez, o grupo pode ter entregado tudo.
			var shares := LootWindow.list_shares(_story, request.data.items)
			if shares.is_empty():
				return
			_window = _loot_window
			_loot_window.open(_story, shares)
		GameEvent.NARRATION_REQUESTED:
			if _is_cinematic(request):
				_window = _cinematic_window
				_cinematic_window.open(_story.campaign, request.data.narration, is_dark)
			else:
				_window = _narration_window
				_narration_window.open(
					request.data, _story.campaign.narrations.get(request.data.narration, {})
				)
		GameEvent.CAMPAIGN_ENDED:
			_window = _ending_window
			_ending_window.open(_story, request.data.narration, _get_played.call())
		GameEvent.CHECK_REQUESTED:
			var session := _story.open_check(request.data)
			# Enquanto esperava a vez, o teste pode ter perdido o sentido.
			if session == null:
				return
			_window = _check_window
			_check_window.open(
				_story.campaign.checks[request.data.check], session,
				PlayerRoster.get_occupied_slots(),
				_story.campaign.shows_difficulty(request.data.check), _story.heroes
			)
		GameEvent.CAMP_STARTED:
			_window = _camp_window
			_camp_window.open(_story, _save)
		GameEvent.INN_REQUESTED:
			# Enquanto esperava a vez, o lugar pode ter fechado.
			var problem := _story.resting.enter_inn(request.data.inn)
			if not problem.is_empty():
				_window = _reading_window
				_reading_window.open(
					_story.campaign.inns[request.data.inn].name, [problem], _get_slot(request.data.player)
				)
				return
			_window = _camp_window
			_camp_window.open(_story, _save)


## Verdadeiro se a janela do acampamento estiver aberta, mesmo debaixo de outra.
func _is_camping() -> bool:
	return _window == _camp_window or _camp_window in _suspended


## Com uma janela aberta, só fica o que ajuda a entendê-la.
func _refresh_overlays() -> void:
	_prompts.visible = not has_window() and not is_on_hold
	var fills_screen := (
		_window == _journal_window or _window == _growth_window or _window is ShelfWindow
		or _window == _region_window
		or _window == _cinematic_window or _window == _ending_window
	)
	var is_camping := _is_camping()
	_tracker.visible = not fills_screen and not is_on_hold and not is_camping
	_notices.visible = not fills_screen and _window != _loot_window and _window != _rest_window
	# Os avisos escondidos esperam, para ninguém perder nenhum.
	_notices.process_mode = PROCESS_MODE_INHERIT if _notices.visible else PROCESS_MODE_DISABLED
	# O nome do lugar espera a cena, que o cobriria.
	_place_title.process_mode = (
		PROCESS_MODE_DISABLED if _window == _cinematic_window else PROCESS_MODE_INHERIT
	)
	_banner.free_area = CampWindow.BANNER_AREA if is_camping else Rect2()
	_banner.is_on_hold = not _can_open()
	_refresh_music()


## A música é a da janela aberta, se ela pedir uma. Duas seguidas com a mesma não a recomeçam.
func _refresh_music() -> void:
	var music := ""
	if _window == _narration_window:
		music = _narration_window.music
	elif _window == _cinematic_window:
		music = _cinematic_window.music
	elif _window == _ending_window:
		music = _ending_window.music
	if music == _music:
		return
	_music = music
	if music.is_empty():
		AudioManager.end_flourish()
	else:
		AudioManager.begin_flourish(music)


func _open_dialogue(request: Dictionary) -> void:
	var campaign := _story.campaign
	var slot := _get_slot(request.player)
	var runner := DialogueRunner.new(
		_story, campaign.find_dialogue(request.dialogue), request.npc, slot.index,
		_story.heroes[slot.index]
	)
	runner.start()
	_dialogue_box.open(
		runner, campaign.create_npc_sheet(request.npc), slot, _is_story_npc(request.npc)
	)


## Verdadeiro se a conversa com o NPC importa à história: ele é procurado por uma missão em
## andamento ou a conversa dele começa missões e decisões. As outras são rotina, de um jogador só.
func _is_story_npc(npc_id: String) -> bool:
	for quest_id in _story.guide.list_active_quests():
		for objective in _story.get_open_objectives(quest_id):
			if QuestGoal.is_about_talking(objective, npc_id):
				return true
			if objective.goal.has("decide") and _story.guide.find_mark(objective).get("npc", "") == npc_id:
				return true
	var dialogue := _story.campaign.find_dialogue(_story.campaign.npcs[npc_id].dialogue)
	for node: Dictionary in dialogue.list_nodes():
		for option: Dictionary in node.options:
			for effect: Dictionary in option.effects:
				if effect.has("start_quest") or effect.has("decide"):
					return true
		for effect: Dictionary in node.effects:
			if effect.has("start_quest") or effect.has("decide"):
				return true
	return false


## Vaga de quem responde ao pedido: a de quem o provocou ou, sem ninguém, a do primeiro jogador.
func _get_slot(player: int) -> PlayerSlot:
	return PlayerRoster.get_present_slots()[0] if player < 0 else PlayerRoster.get_commander(player)


## Abre a evolução se alguém presente tiver um nível à espera, como quem chegou depois dos outros.
func offer_growth() -> void:
	var is_asked := _window == _growth_window or _waiting.any(
		func(event: GameEvent) -> bool: return event.type == GameEvent.GROWTH_REQUESTED
	)
	if not is_asked and not GrowthWindow.list_slots(_story).is_empty():
		GameEvents.publish(GameEvent.GROWTH_REQUESTED)


func _on_window_closed() -> void:
	if _window == _cinematic_window:
		# A cena termina no escuro, e o que vier depois aparece dele.
		is_dark = true
		_fade.reveal()
	_open_after_closing()
	is_dark = false


func _open_after_closing() -> void:
	var closed := _window
	if closed == _check_window:
		# Com a janela ainda contada como aberta, o que as consequências pedirem espera a vez.
		_story.close_check()
	if closed == _camp_window:
		_story.resting.leave()
	_window = null
	if closed == _rest_window:
		_story.resting.close()
		# Quem foi acordado por inimigos não volta a se sentar junto ao fogo.
		if not _story.resting.find_place_problem(_story.resting.get_place()).is_empty():
			_suspended.clear()
			_story.resting.leave()
	# A conversa continua antes de qualquer outra coisa. O acampamento espera todas.
	if _dialogue_box not in _suspended:
		_open_next()
	if has_window():
		return
	if not _suspended.is_empty():
		_resume_suspended()
		return
	_refresh_overlays()
	window_closed.emit()


func _resume_suspended() -> void:
	_window = _suspended.pop_back()
	_window.resume()
	_refresh_overlays()
