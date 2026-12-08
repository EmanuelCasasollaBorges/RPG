class_name NarrationWindow
extends AdventureWindow
## Narração que para a aventura. O fundo escurece, e qualquer jogador segue adiante.

const _LINES_PER_PAGE := 6
const _FADE_DURATION := 0.4
## Por quanto tempo uma página nova ignora os botões. A narração pode surgir no meio de um toque, e
## dois jogadores podem confirmar juntos: sem isso, uma página passaria sem ninguém ler.
const _GUARD_TIME := 0.4

var _narration: Dictionary
var _pages: Array[String] = []
var _page := 0
var _guard := 0.0

@onready var _shade: ColorRect = %Shade
@onready var _title_ribbon: PanelContainer = %TitleRibbon
@onready var _title_label: Label = %TitleLabel
@onready var _text_label: Label = %TextLabel
@onready var _page_label: Label = %PageLabel


## Exibe a narração pedida em um evento `narration_requested`.
func open(narration: Dictionary) -> void:
	_narration = narration
	_title_ribbon.visible = not narration.title.is_empty()
	_show_title(_title_label, narration.title)
	_pages = TextPages.split(narration.text, _text_label, _LINES_PER_PAGE)
	_show_page(0)
	_show_for(null)
	_shade.modulate.a = 0.0
	create_tween().tween_property(_shade, "modulate:a", 1.0, _FADE_DURATION)
	GameEvents.publish(GameEvent.NARRATION_STARTED, {
		"narration": narration.narration, "title": narration.title, "text": narration.text
	})


func _process(delta: float) -> void:
	_guard = maxf(_guard - delta, 0.0)


func _gui_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
		if _accepts_mouse():
			_execute(MenuInput.Command.CONFIRM)


func _execute(command: MenuInput.Command) -> void:
	if _guard > 0.0:
		return
	match command:
		MenuInput.Command.LEFT, MenuInput.Command.UP:
			_show_page(maxi(_page - 1, 0))
		MenuInput.Command.RIGHT, MenuInput.Command.DOWN:
			_show_page(mini(_page + 1, _pages.size() - 1))
		MenuInput.Command.CONFIRM:
			if _page < _pages.size() - 1:
				_show_page(_page + 1)
			else:
				GameEvents.publish(
					GameEvent.NARRATION_ENDED, {"narration": _narration.narration}
				)
				_close()


func _show_page(page: int) -> void:
	if page > _page or page == 0:
		_guard = _GUARD_TIME
	if page != _page:
		MenuSounds.say(MenuSounds.PAGE)
	_page = page
	_text_label.text = _pages[page]
	_page_label.text = "Página %d de %d" % [page + 1, _pages.size()] if _pages.size() > 1 else ""
	_refresh_player()
