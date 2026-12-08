class_name ReadingWindow
extends AdventureWindow
## Janela do que se lê em um objeto, como uma placa, um livro ou o conteúdo de um baú.
##
## Cada página da campanha começa em uma página nova; uma comprida demais ocupa várias. Dá para
## voltar e reler.

const _LINES_PER_PAGE := 6

var _pages: Array[String] = []
var _page := 0

@onready var _title_label: Label = %TitleLabel
@onready var _player_banner: PanelContainer = %PlayerBanner
@onready var _player_label: Label = %PlayerLabel
@onready var _text_label: Label = %TextLabel
@onready var _page_label: Label = %PageLabel


func open(title: String, pages: Array, slot: PlayerSlot) -> void:
	_show_title(_title_label, title)
	_pages.clear()
	for page: String in pages:
		_pages.append_array(TextPages.split(page, _text_label, _LINES_PER_PAGE))
	_show_page(0)
	_show_for(slot)


## Quem toca é o livro, a placa ou o baú.
func _get_opening_sound() -> String:
	return ""


func _gui_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
		if _accepts_mouse():
			_execute(MenuInput.Command.CONFIRM)


func _execute(command: MenuInput.Command) -> void:
	match command:
		MenuInput.Command.LEFT, MenuInput.Command.UP:
			_show_page(maxi(_page - 1, 0))
		MenuInput.Command.RIGHT, MenuInput.Command.DOWN:
			_show_page(mini(_page + 1, _pages.size() - 1))
		MenuInput.Command.CONFIRM:
			if _is_last_page():
				_close()
			else:
				_show_page(_page + 1)
		MenuInput.Command.BACK:
			_close()


func _show_page(page: int) -> void:
	if page != _page:
		MenuSounds.say(MenuSounds.PAGE)
	_page = page
	_text_label.text = _pages[page]
	_page_label.text = "Página %d de %d" % [page + 1, _pages.size()] if _pages.size() > 1 else ""
	_refresh_player()


func _is_last_page() -> bool:
	return _page == _pages.size() - 1


func _get_hint(confirm: String) -> String:
	var action := "fechar" if _is_last_page() else "próxima página"
	return "%s: %s" % [confirm, action]


## Mostra também quem está lendo.
func _refresh_player() -> void:
	if _slot == null:
		return
	super()
	_player_banner.self_modulate = _slot.get_color()
	_player_label.text = "%s lê" % _slot.get_label()
