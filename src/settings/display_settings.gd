extends Node
## Autoload `DisplaySettings`: preferência de tela cheia, gravada no computador.

const _SECTION := "display"
const _FULLSCREEN_KEY := "fullscreen"

## Arquivo de preferências. Os testes usam outro para não alterar as do jogador.
var file_path := "user://settings.cfg"


func _ready() -> void:
	if load_fullscreen_preference():
		_apply(true)


func is_fullscreen() -> bool:
	return get_window().mode in [Window.MODE_FULLSCREEN, Window.MODE_EXCLUSIVE_FULLSCREEN]


func set_fullscreen(enabled: bool) -> void:
	_apply(enabled)
	var config := ConfigFile.new()
	config.load(file_path)
	config.set_value(_SECTION, _FULLSCREEN_KEY, enabled)
	var error := config.save(file_path)
	if error != OK:
		push_warning("Preferência de tela cheia não gravada: %s" % error_string(error))


func load_fullscreen_preference() -> bool:
	var config := ConfigFile.new()
	if config.load(file_path) != OK:
		return false
	return config.get_value(_SECTION, _FULLSCREEN_KEY, false) == true


func _apply(enabled: bool) -> void:
	get_window().mode = Window.MODE_FULLSCREEN if enabled else Window.MODE_WINDOWED
