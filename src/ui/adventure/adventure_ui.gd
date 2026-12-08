class_name AdventureUi
extends CanvasLayer
## Interface da aventura: avisos, acompanhamento das missões e janelas, uma de cada vez.
##
## O que chega com uma janela aberta espera a vez, na ordem. As exceções são a conversa, o diário, a
## mochila e o grimório, que só fazem sentido na hora em que o jogador os pede.

## Uma janela abriu e o grupo deve esperar.
signal window_opened
## Não há mais janela aberta.
signal window_closed
## Alguém pediu pausa com uma janela aberta, que recebe os botões no lugar do menu.
signal pause_requested

## Durante uma viagem, nenhuma janela abre. O que for pedido espera.
var is_on_hold := false:
	set(value):
		is_on_hold = value
		_refresh_overlays()
		if not value:
			_open_next()

var _story: Story
## Janela aberta, ou `null`.
var _window: AdventureWindow
## Pedidos que esperam a janela atual fechar.
var _waiting: Array[GameEvent] = []
## Verdadeiro se há uma conversa à espera do teste aberto.
var _is_dialogue_suspended := false
## Recebe a vaga e o alcance em pés, e retorna os objetos que uma magia alcança.
var _list_objects: Callable
## Recebe o objeto, a vaga, a magia e o espaço, e a conjura no mapa.
var _cast_on_object: Callable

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
@onready var _narration_window: NarrationWindow = $NarrationWindow
@onready var _check_window: CheckWindow = $CheckWindow
@onready var _inventory_window: InventoryWindow = $InventoryWindow
@onready var _shop_window: ShopWindow = $ShopWindow
@onready var _loot_window: LootWindow = $LootWindow
@onready var _grimoire_window: GrimoireWindow = $GrimoireWindow
@onready var _growth_window: GrowthWindow = $GrowthWindow
@onready var _windows: Array[AdventureWindow] = [
	_dialogue_box, _reading_window, _journal_window, _narration_window, _check_window,
	_inventory_window, _shop_window, _loot_window, _grimoire_window, _growth_window,
]


func _ready() -> void:
	for window in _windows:
		window.closed.connect(_on_window_closed)
		window.pause_requested.connect(pause_requested.emit)
	GameEvents.published.connect(_on_event_published)

func setup(
	story: Story, party: Party, list_objects: Callable, cast_on_object: Callable
) -> void:
	_story = story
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
	var slot := _find_presser(event, Gamepad.INVENTORY_BUTTON, Keyboard.INVENTORY_KEYS)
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
	return _window != null


## Explica por que a interface impede de gravar, ou retorna vazio.
func find_save_problem() -> String:
	if _is_dialogue_suspended or _window == _dialogue_box:
		return "Terminem a conversa para salvar."
	if _window == _check_window:
		return "Terminem o teste para salvar."
	if has_window() or not _waiting.is_empty():
		return "Fechem a janela aberta para salvar."
	return ""


## Avisa que a aventura foi gravada ou, com `problem`, por que não foi.
func show_save_result(problem: String) -> void:
	_save_notice.announce(problem)


## Mostra quem falta chegar a uma saída. Ninguém, para esconder o aviso.
func show_missing(missing: Array[PlayerSlot]) -> void:
	_waiting_notice.show_missing(missing)


func _on_event_published(event: GameEvent) -> void:
	match event.type:
		GameEvent.MAP_ENTERED, GameEvent.ADVENTURE_RESUMED:
			_place_title.announce(_story.campaign.maps[event.data.map].name)
		GameEvent.DIALOGUE_REQUESTED, GameEvent.JOURNAL_REQUESTED, GameEvent.INVENTORY_REQUESTED, \
		GameEvent.GRIMOIRE_REQUESTED:
			if not has_window() and not is_on_hold:
				_open(event)
		GameEvent.READING_REQUESTED, GameEvent.SHOP_REQUESTED, GameEvent.GROWTH_REQUESTED:
			_wait_turn(event)
		GameEvent.REWARD_GRANTED:
			if not LootWindow.list_shares(_story, event.data.items).is_empty():
				_wait_turn(event)
		GameEvent.CHECK_REQUESTED:
			if _window == _dialogue_box and _dialogue_box.is_waiting():
				# A conversa continua depois do teste, que acabou de ser pedido e sempre abre.
				_dialogue_box.suspend()
				_is_dialogue_suspended = true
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
	while not has_window() and not is_on_hold and not _waiting.is_empty():
		_open(_waiting.pop_front())


func _open(request: GameEvent) -> void:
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
			_window = _narration_window
			_narration_window.open(request.data)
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
	_refresh_overlays()
	window_opened.emit()


## Com uma janela aberta, só fica o que ajuda a entendê-la.
func _refresh_overlays() -> void:
	_prompts.visible = not has_window() and not is_on_hold
	var fills_screen := (
		_window == _journal_window or _window == _growth_window or _window is ShelfWindow
	)
	_tracker.visible = not fills_screen and not is_on_hold
	_notices.visible = not fills_screen and _window != _loot_window
	# Os avisos escondidos esperam, para ninguém perder nenhum.
	_notices.process_mode = PROCESS_MODE_INHERIT if _notices.visible else PROCESS_MODE_DISABLED
	_banner.is_on_hold = has_window() or is_on_hold


func _open_dialogue(request: Dictionary) -> void:
	var campaign := _story.campaign
	var slot := _get_slot(request.player)
	var runner := DialogueRunner.new(
		_story, campaign.find_dialogue(request.dialogue), request.npc, slot.index,
		_story.heroes[slot.index]
	)
	runner.start()
	_dialogue_box.open(runner, campaign.create_npc_sheet(request.npc), slot)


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
	if _window == _check_window:
		# Com a janela ainda contada como aberta, o que as consequências pedirem espera a vez.
		_story.close_check()
	if _is_dialogue_suspended:
		_is_dialogue_suspended = false
		_window = _dialogue_box
		_dialogue_box.resume()
		return
	_window = null
	_open_next()
	if not has_window():
		_refresh_overlays()
		window_closed.emit()
