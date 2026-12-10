class_name NarrationWindow
extends AdventureWindow
## Narração que para a aventura. O fundo escurece, o mestre lê em voz alta, e o grupo segue adiante.

const _LINES_PER_PAGE := 6
const _FADE_DURATION := 0.4
## Por quanto tempo uma página nova ignora os botões. A narração pode surgir no meio de um toque, e
## dois jogadores podem confirmar juntos: sem isso, uma página passaria sem ninguém ler.
const _GUARD_TIME := 0.4
## Espera entre o fim da fala e o fim de uma narração que segue sozinha.
const _LAST_TIME := 1.0

## Música enquanto a narração estiver na tela, ou vazio para a da cena.
var music := ""

var _narration: Dictionary
## O que encerra a última página, entre os `CampaignSchema.NARRATION_ENDS`.
var _then := ""
var _is_replay := false
## Um `PageVoice` ou, numa fala em partes, um `PartsVoice`.
var _voice: Variant
var _pages: Array[String] = []
var _page := 0
var _guard := 0.0
var _last_time := 0.0
## Quem já confirmou a última página, se for preciso que todos confirmem.
var _votes := GroupVote.new()

@onready var _shade: ColorRect = %Shade
@onready var _title_ribbon: PanelContainer = %TitleRibbon
@onready var _title_label: Label = %TitleLabel
@onready var _text_label: Label = %TextLabel
@onready var _page_label: Label = %PageLabel


## Exibe a narração pedida em um evento `narration_requested`. `definition` é a da campanha, ou vazio se
## ela não vier de lá.
func open(narration: Dictionary, definition := {}) -> void:
	_begin(narration, definition)
	_then = definition.get("then", "")
	_is_replay = false
	_refresh_player()
	GameEvents.publish(GameEvent.NARRATION_STARTED, {
		"narration": narration.narration, "title": narration.title, "text": narration.text
	})


## Conta de novo uma narração que já aconteceu. A história não fica sabendo.
func replay(definition: Dictionary) -> void:
	_begin(definition, definition)
	_then = ""
	_is_replay = true


## O mestre conta várias falas seguidas, cada uma com a sua voz, como a recapitulação. A história
## não fica sabendo.
func tell(title: String, parts: Array[String]) -> void:
	var part_pages: Array[Array] = []
	_pages = []
	for part in parts:
		var pages := TextPages.split(part, _text_label, _LINES_PER_PAGE)
		part_pages.append(pages)
		_pages.append_array(pages)
	_begin(
		{"narration": "", "title": title, "text": "\n\n".join(parts), "voice": {}}, {},
		PartsVoice.new(parts, part_pages)
	)
	_then = ""
	_is_replay = true


func _begin(narration: Dictionary, definition: Dictionary, parts_voice: PartsVoice = null) -> void:
	_narration = narration
	music = definition.get("music", "")
	_votes.clear()
	_last_time = 0.0
	_title_ribbon.visible = not narration.title.is_empty()
	_show_title(_title_label, narration.title)
	if parts_voice == null:
		_pages = TextPages.split(narration.text, _text_label, _LINES_PER_PAGE)
		_voice = PageVoice.new(narration.text, _pages, narration.voice)
	else:
		_voice = parts_voice
	_page = 0
	_show_page(0)
	_show_for(null)
	_shade.modulate.a = 0.0
	create_tween().tween_property(_shade, "modulate:a", 1.0, _FADE_DURATION)


func _process(delta: float) -> void:
	_guard = maxf(_guard - delta, 0.0)
	if not visible:
		return
	if _voice.is_page_over():
		if _is_automatic():
			_show_page(_page + 1)
		else:
			_voice.wait()
	elif _then == "continue" and _voice.speech.is_over():
		_last_time += delta
		if _last_time >= _LAST_TIME:
			_finish()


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
		MenuInput.Command.LEFT, MenuInput.Command.UP:
			_show_page(maxi(_page - 1, 0), true)
		MenuInput.Command.RIGHT, MenuInput.Command.DOWN:
			_show_page(mini(_page + 1, _pages.size() - 1))
		MenuInput.Command.CONFIRM:
			if _page < _pages.size() - 1:
				_show_page(_page + 1)
			elif _then != "everyone":
				_finish()
			else:
				MenuSounds.touch()
				_votes.add(slot)
				_count_votes()


func _get_hint(confirm: String) -> String:
	if _then == "everyone" and not _votes.is_empty():
		return _votes.describe_missing()
	return super(confirm)


func _on_slots_changed() -> void:
	super()
	# Quem faltava pode ter ficado sem controle.
	if visible and not _votes.is_empty():
		_count_votes()


func _count_votes() -> void:
	if _votes.is_complete():
		_finish()
	else:
		_refresh_player()


func _finish() -> void:
	_voice.stop()
	if not _is_replay:
		GameEvents.publish(GameEvent.NARRATION_ENDED, {"narration": _narration.narration})
	_close()


## As páginas viram com a voz, se der para ouvir e o jogador quiser, ou se a narração segue sozinha.
func _is_automatic() -> bool:
	if _then == "continue":
		return true
	return (
		NarrationManager.is_audible(_voice.speech)
		and NarrationManager.get_setting(NarrationSettings.AUTOMATIC) == 1
	)


## Com `is_again`, a voz repete a página.
func _show_page(page: int, is_again := false) -> void:
	if page > _page or page == 0:
		_guard = _GUARD_TIME
	if page != _page:
		MenuSounds.say(MenuSounds.PAGE)
	_page = page
	_text_label.text = _pages[page]
	_page_label.text = "Página %d de %d" % [page + 1, _pages.size()] if _pages.size() > 1 else ""
	_voice.turn_to(page, is_again)
	_refresh_player()
