class_name NarrationSettings
## Preferências do narrador e das legendas, gravadas com as outras do computador.

## O mestre fala, quando houver voz.
const VOICE := "voice"
## Legendas nas cenas. Sem voz para ouvir, elas aparecem de qualquer jeito.
const SUBTITLES := "subtitles"
## Posição em `SIZES`.
const SIZE := "size"
## As páginas viram junto com a voz.
const AUTOMATIC := "automatic"

## Altura da letra das legendas, em uma tela de 720 linhas.
const SIZES: Array[int] = [28, 34, 42]
const DEFAULTS: Dictionary[String, int] = {VOICE: 1, SUBTITLES: 1, SIZE: 1, AUTOMATIC: 1}

const _SECTION := "narration"


## Valor de cada preferência. Um valor ausente ou inválido fica com o padrão.
static func load_values() -> Dictionary[String, int]:
	var config := ConfigFile.new()
	config.load(DisplaySettings.file_path)
	var values := DEFAULTS.duplicate()
	for key in DEFAULTS:
		var value: Variant = config.get_value(_SECTION, key, DEFAULTS[key])
		if value is int and value >= 0 and value < count_choices(key):
			values[key] = value
	return values


static func count_choices(key: String) -> int:
	return SIZES.size() if key == SIZE else 2


static func save(values: Dictionary[String, int]) -> void:
	var config := ConfigFile.new()
	config.load(DisplaySettings.file_path)
	for key in values:
		config.set_value(_SECTION, key, values[key])
	var error := config.save(DisplaySettings.file_path)
	if error != OK:
		push_warning("Preferências do narrador não gravadas: %s" % error_string(error))
