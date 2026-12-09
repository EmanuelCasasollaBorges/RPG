class_name CinematicWindow
extends AdventureWindow
## Cena em tela cheia: ilustrações, títulos e legendas, com a voz do mestre. Ver
## `docs/NARRATION_DESIGN.md`.
##
## Cada tomada dura o que a fala demorar, então nenhum botão é necessário. Passar uma tomada é de
## qualquer jogador. Pular a cena é de todos.

## Mudou a música pedida pela cena.
signal music_changed

## Uma tomada por vez. Depois da última, a cena pode esperar o grupo.
enum _Stage { COVERING, SHOWING, WAITING, LEAVING }

## Por quanto tempo uma tomada nova ignora os botões: dois jogadores que confirmam juntos passam uma,
## não duas.
const _GUARD_TIME := 0.4
const _COVER_TIME := 0.5
const _CROSS_TIME := 1.0
## Antes da fala, para a imagem chegar primeiro, e depois dela.
const _LEAD_TIME := 0.7
const _TAIL_TIME := 0.8
## Duração de uma tomada sem texto e sem tempo definido.
const _SILENT_TIME := 4.5
const _TITLE_TIME := 0.8
## Sozinho, é preciso pedir duas vezes para pular, dentro deste tempo.
const _SURE_TIME := 4.0

## Música da cena, ou vazio para a do mundo.
var music := ""

var _campaign: Campaign
var _narration: Dictionary
var _is_replay := false
var _stage := _Stage.COVERING
var _index := -1
var _time := 0.0
## Duração prevista da tomada.
var _length := 0.0
var _guard := 0.0
var _speech: Speech
var _skips := GroupVote.new()
var _sure_time := 0.0
## Quem já confirmou o fim, se for preciso que todos confirmem.
var _votes := GroupVote.new()
## Imagens da tomada atual e da próxima, pelo caminho. As que não abrem ficam com `null`.
var _images: Dictionary[String, Texture2D] = {}
var _tween: Tween

@onready var _scene: Control = %Scene
@onready var _back: ShotPicture = %Back
@onready var _front: ShotPicture = %Front
@onready var _card: Control = %Card
## Escurece a imagem atrás do letreiro.
@onready var _card_shade: Control = %CardShade
@onready var _card_title: Label = %CardTitle
@onready var _card_subtitle: Label = %CardSubtitle
@onready var _curtain: ColorRect = %Curtain
@onready var _subtitles: SubtitleBox = %SubtitleBox


## Exibe a narração da campanha. Com `is_dark`, a tela já está escura. Com `is_replay`, o grupo a vê de
## novo pelo diário, e a história não fica sabendo.
func open(campaign: Campaign, narration_id: String, is_dark := false, is_replay := false) -> void:
	_campaign = campaign
	_narration = campaign.narrations[narration_id]
	_is_replay = is_replay
	_index = -1
	_time = 0.0
	_sure_time = 0.0
	_stage = _Stage.COVERING
	_skips.clear()
	_votes.clear()
	_scene.hide()
	_card.hide()
	_card_shade.modulate.a = 0.0
	_subtitles.speech = null
	_curtain.modulate.a = 1.0 if is_dark else 0.0
	music = _narration.music
	_show_for(null)
	if not is_replay:
		GameEvents.publish(GameEvent.NARRATION_STARTED, {
			"narration": narration_id, "title": _narration.title, "text": _narration.text
		})
	_animate().tween_property(_curtain, "modulate:a", 1.0, 0.0 if is_dark else _COVER_TIME)
	_tween.tween_callback(_show_shot.bind(0))


## A música e as imagens já dizem que a cena começou.
func _get_opening_sound() -> String:
	return ""


func _process(delta: float) -> void:
	if not visible:
		return
	_guard = maxf(_guard - delta, 0.0)
	if _sure_time > 0.0:
		_sure_time -= delta
		if _sure_time <= 0.0:
			_refresh_player()
	if _stage == _Stage.SHOWING or _stage == _Stage.WAITING:
		_time += delta
		_front.progress = minf(_time / _length, 1.0)
	if _stage == _Stage.SHOWING:
		_advance()


func _gui_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
		if _accepts_mouse():
			_execute_for(
				PlayerRoster.find_commanded_by(InputDevice.KEYBOARD), MenuInput.Command.CONFIRM
			)


func _execute_for(slot: PlayerSlot, command: MenuInput.Command) -> void:
	if command == MenuInput.Command.JOURNAL:
		_ask_to_skip(slot)
	elif command == MenuInput.Command.CONFIRM and _guard <= 0.0:
		if _stage == _Stage.SHOWING and _can_skip():
			_go_on()
		elif _stage == _Stage.WAITING:
			_votes.add(slot)
			MenuSounds.touch()
			_count_votes()


func _get_hint(confirm: String) -> String:
	var skip := _get_button_names(MenuInput.Command.JOURNAL)
	match _stage:
		_Stage.SHOWING:
			if not _can_skip():
				return ""
			if not _skips.is_empty():
				return "%s: pular a cena. Falta %s" % [skip, _skips.describe_missing()]
			if _sure_time > 0.0:
				return "%s de novo: pular a cena" % skip
			return "%s: adiante    %s: pular a cena" % [confirm, skip]
		_Stage.WAITING:
			if _votes.is_empty():
				var is_for_all: bool = _narration.then == "everyone" and GroupVote.list_voters().size() > 1
				return ("%s, todos: continuar" if is_for_all else "%s: continuar") % confirm
			return "Falta %s" % _votes.describe_missing()
	return ""


func _on_slots_changed() -> void:
	super()
	if not visible:
		return
	# Quem faltava pode ter ficado sem controle.
	if _stage == _Stage.SHOWING and not _skips.is_empty() and _skips.is_complete():
		_leave()
	elif _stage == _Stage.WAITING and not _votes.is_empty():
		_count_votes()


func _can_skip() -> bool:
	return _narration.skip or _is_replay


func _ask_to_skip(slot: PlayerSlot) -> void:
	if _stage != _Stage.SHOWING or not _can_skip():
		return
	MenuSounds.touch()
	if GroupVote.list_voters().size() == 1:
		if _sure_time > 0.0:
			_leave()
			return
		_sure_time = _SURE_TIME
	else:
		_skips.add(slot)
		if _skips.is_complete():
			_leave()
			return
	_refresh_player()


func _count_votes() -> void:
	if _narration.then != "everyone" or _votes.is_complete():
		_leave()
	else:
		_refresh_player()


func _get_shot() -> Dictionary:
	return _narration.shots[_index]


func _advance() -> void:
	if _subtitles.speech != _speech and _time >= _LEAD_TIME:
		NarrationManager.resume(_speech)
		_subtitles.speech = _speech
	if _time >= _CROSS_TIME and _index + 1 < _narration.shots.size():
		_open_image(_narration.shots[_index + 1].image)
	if _time >= _length and (_speech == null or _speech.is_over()):
		_go_on()


func _go_on() -> void:
	if _index + 1 < _narration.shots.size():
		_change_to(_index + 1)
	elif _narration.then in ["", "continue"] or _is_replay:
		_leave()
	else:
		_stage = _Stage.WAITING
		_guard = _GUARD_TIME
		_hush()
		_refresh_player()


## Passa para outra tomada. Pelo preto, a troca espera a tela escurecer.
func _change_to(index: int) -> void:
	_guard = _GUARD_TIME
	_hush()
	if _narration.shots[index].fade != "black":
		_show_shot(index)
		return
	_stage = _Stage.COVERING
	_animate().tween_property(_curtain, "modulate:a", 1.0, _COVER_TIME)
	_tween.tween_callback(_show_shot.bind(index))


func _show_shot(index: int) -> void:
	_index = index
	_time = 0.0
	_stage = _Stage.SHOWING
	_guard = _GUARD_TIME
	var shot := _get_shot()
	_speech = null if shot.text.is_empty() else NarrationManager.prepare(shot.text, shot.voice)
	_subtitles.speech = null
	_length = _SILENT_TIME if shot.time == 0 and _speech == null else shot.time / 1000.0
	if _speech != null:
		_length = maxf(_length, _LEAD_TIME + _speech.duration + _TAIL_TIME)

	_back.copy(_front)
	_front.display(_open_image(shot.image), shot.from, shot.to)
	for path: String in _images.keys():
		if path != shot.image:
			_images.erase(path)
	_scene.show()
	var is_covered := _curtain.modulate.a > 0.0
	var is_cross: bool = shot.fade == "cross" and not is_covered
	_front.modulate.a = 0.0 if is_cross else 1.0
	var tween := _animate().set_parallel()
	tween.tween_property(_front, "modulate:a", 1.0, _CROSS_TIME)
	tween.tween_property(_curtain, "modulate:a", 0.0, 0.0 if shot.fade == "cut" else _CROSS_TIME)
	_show_card(shot, tween)

	AudioManager.play(shot.sound)
	if not shot.music.is_empty() and shot.music != music:
		music = shot.music
		music_changed.emit()
	_refresh_player()


func _show_card(shot: Dictionary, tween: Tween) -> void:
	var title: String = shot.title
	for chapter: Dictionary in _campaign.chapters:
		if chapter.id == shot.chapter:
			title = chapter.name
	_card.visible = not title.is_empty()
	_card_title.text = title
	_card_subtitle.text = shot.subtitle
	_card_subtitle.visible = not shot.subtitle.is_empty()
	_card.modulate.a = 0.0
	tween.tween_property(_card, "modulate:a", 1.0, _TITLE_TIME).set_delay(_LEAD_TIME / 2.0)
	var shade := 1.0 if _card.visible else 0.0
	tween.tween_property(_card_shade, "modulate:a", shade, _TITLE_TIME)


## Retorna a imagem, ou `null` se ela faltar: a cena segue no escuro, com o texto.
func _open_image(path: String) -> Texture2D:
	if path.is_empty():
		return null
	if not _images.has(path):
		_images[path] = ContentFiles.open_image(_campaign.directory, path)
		if _images[path] == null:
			push_warning("Imagem indisponível: %s" % path)
	return _images[path]


func _hush() -> void:
	NarrationManager.stop(_speech)
	_subtitles.speech = null
	_speech = null


## Escurece e fecha. Quem abriu a janela revela o que vem depois.
func _leave() -> void:
	_stage = _Stage.LEAVING
	_hush()
	_refresh_player()
	_animate().tween_property(_curtain, "modulate:a", 1.0, _COVER_TIME)
	_tween.tween_callback(_finish)


func _finish() -> void:
	_images.clear()
	for picture: ShotPicture in [_back, _front]:
		picture.display(null, {}, null)
	if not _is_replay:
		GameEvents.publish(GameEvent.NARRATION_ENDED, {"narration": _narration.id})
	_menu_input.set_active(false)
	hide()
	closed.emit()


func _animate() -> Tween:
	if _tween != null:
		_tween.kill()
	_tween = create_tween()
	return _tween
