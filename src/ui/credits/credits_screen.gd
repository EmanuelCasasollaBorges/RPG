class_name CreditsScreen
extends Control
## Créditos e licenças: as regras, a arte e as letras. Qualquer dispositivo passa as páginas.

const _FILE := "res://data/credits.json"
const _LINES_PER_PAGE := 9

## Cada página tem `title` e `text`.
var _pages: Array[Dictionary] = []
var _page := 0

@onready var _title_label: Label = %TitleLabel
@onready var _text_label: Label = %TextLabel
@onready var _page_label: Label = %PageLabel
@onready var _previous_button: Button = %PreviousButton
@onready var _next_button: Button = %NextButton


func _ready() -> void:
	AudioManager.set_screen("menu")
	$MenuInput.command_issued.connect(MenuSounds.wrap(_on_command_issued))
	_previous_button.pressed.connect(_turn.bind(-1))
	_next_button.pressed.connect(_turn.bind(1))
	%BackButton.pressed.connect(_leave)
	MenuSounds.watch(self, [%BackButton])
	for section: Dictionary in load_sections():
		for text in TextPages.split(section.text, _text_label, _LINES_PER_PAGE):
			_pages.append({"title": section.title, "text": text})
	_turn(0)


## Seções dos créditos, cada uma com `title` e `text`.
static func load_sections() -> Array:
	var problems: Array[String] = []
	var sections: Variant = JsonFile.read(_FILE, "credits.json", problems)
	if sections is not Array:
		push_error("Créditos ilegíveis: %s" % [problems])
		return []
	return sections


func _on_command_issued(_device_id: int, command: MenuInput.Command) -> void:
	match command:
		MenuInput.Command.LEFT, MenuInput.Command.UP:
			_turn(-1)
		MenuInput.Command.RIGHT, MenuInput.Command.DOWN:
			_turn(1)
		MenuInput.Command.CONFIRM, MenuInput.Command.START:
			if _page == _pages.size() - 1:
				_leave()
			else:
				_turn(1)
		MenuInput.Command.BACK:
			_leave()


func _leave() -> void:
	MenuSounds.touch()
	SceneRouter.go_to_main_menu()


func _turn(step: int) -> void:
	if _pages.is_empty():
		return
	var page := clampi(_page + step, 0, _pages.size() - 1)
	if page != _page:
		MenuSounds.say(MenuSounds.PAGE)
	_page = page
	_title_label.text = _pages[_page].title
	_text_label.text = _pages[_page].text
	_page_label.text = "Página %d de %d" % [_page + 1, _pages.size()]
	_previous_button.disabled = _page == 0
	_next_button.disabled = _page == _pages.size() - 1
