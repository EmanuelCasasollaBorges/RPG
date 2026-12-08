class_name DifficultySetting
## Dificuldade preferida, gravada com as outras preferências do computador.

const _SECTION := "game"
const _KEY := "difficulty"


static func load_preference() -> String:
	var config := ConfigFile.new()
	if config.load(DisplaySettings.file_path) != OK:
		return Difficulty.ADVENTURE
	var difficulty: Variant = config.get_value(_SECTION, _KEY, Difficulty.ADVENTURE)
	return difficulty if difficulty in Difficulty.ALL else Difficulty.ADVENTURE


static func save_preference(difficulty: String) -> void:
	var config := ConfigFile.new()
	config.load(DisplaySettings.file_path)
	config.set_value(_SECTION, _KEY, difficulty)
	var error := config.save(DisplaySettings.file_path)
	if error != OK:
		push_warning("Dificuldade não gravada: %s" % error_string(error))


## Passa para a seguinte e retorna a nova.
static func change() -> String:
	var index := Difficulty.ALL.find(load_preference())
	var difficulty := Difficulty.ALL[(index + 1) % Difficulty.ALL.size()]
	save_preference(difficulty)
	return difficulty
