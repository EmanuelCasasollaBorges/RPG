class_name AudioSettings
## Volumes preferidos, de 0 a 100 em cada canal, gravados com as outras preferências do computador.

const MASTER := "master"
const MUSIC := "music"
const EFFECTS := "effects"
const AMBIENCE := "ambience"
const INTERFACE := "interface"
## Narração falada.
const VOICE := "voice"
const CHANNELS: Array[String] = [MASTER, MUSIC, EFFECTS, AMBIENCE, INTERFACE, VOICE]

const MAX_VOLUME := 100
const DEFAULTS: Dictionary[String, int] = {
	MASTER: 100, MUSIC: 80, EFFECTS: 80, AMBIENCE: 80, INTERFACE: 80, VOICE: 100,
}

const _SECTION := "audio"
const _MUTED_KEY := "muted"


## Volume de cada canal. Um valor ausente ou inválido fica com o padrão.
static func load_volumes() -> Dictionary[String, int]:
	var config := ConfigFile.new()
	config.load(DisplaySettings.file_path)
	var volumes := DEFAULTS.duplicate()
	for channel in CHANNELS:
		var volume: Variant = config.get_value(_SECTION, channel, DEFAULTS[channel])
		if volume is int or (volume is float and is_finite(volume)):
			volumes[channel] = clampi(int(volume), 0, MAX_VOLUME)
	return volumes


static func load_muted() -> bool:
	var config := ConfigFile.new()
	config.load(DisplaySettings.file_path)
	return config.get_value(_SECTION, _MUTED_KEY, false) is bool \
			and config.get_value(_SECTION, _MUTED_KEY, false)


static func save(volumes: Dictionary[String, int], is_muted: bool) -> void:
	var config := ConfigFile.new()
	config.load(DisplaySettings.file_path)
	for channel in volumes:
		config.set_value(_SECTION, channel, volumes[channel])
	config.set_value(_SECTION, _MUTED_KEY, is_muted)
	var error := config.save(DisplaySettings.file_path)
	if error != OK:
		push_warning("Volumes não gravados: %s" % error_string(error))
