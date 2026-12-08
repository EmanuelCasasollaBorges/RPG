class_name AudioLibrary
## Sons, músicas e ambientes do jogo, lidos de `data/audio` na primeira consulta.
##
## É o único lugar que sabe qual arquivo toca. Os outros módulos usam os identificadores.

const DIRECTORY := "res://data/audio"

const _SPECS: Dictionary[String, Dictionary] = {
	"sounds": AudioSchema.SOUND,
	"sets": AudioSchema.SET,
	"tracks": AudioSchema.TRACK,
	"playlists": AudioSchema.PLAYLIST,
	"ambiences": AudioSchema.AMBIENCE,
	"scenes": AudioSchema.SCENE,
	"cues": AudioSchema.CUE,
}

## Conteúdo de cada pasta, por identificador.
static var _content: Dictionary[String, Dictionary] = {}


## Som com o identificador, ou vazio se não existir.
static func find_sound(id: String) -> Dictionary:
	return _get_all("sounds").get(id, {})


static func find_track(id: String) -> Dictionary:
	return _get_all("tracks").get(id, {})


static func find_playlist(id: String) -> Dictionary:
	return _get_all("playlists").get(id, {})


static func find_ambience(id: String) -> Dictionary:
	return _get_all("ambiences").get(id, {})


static func has_set(id: String) -> bool:
	return _get_all("sets").has(id)


## Identificador do som de uma família em um momento, ou vazio se ela não tiver.
static func find_in_set(set_id: String, moment: String) -> String:
	return _get_all("sets").get(set_id, {}).get("sounds", {}).get(moment, "")


static func get_ids(folder: String) -> Array[String]:
	var ids: Array[String] = []
	ids.assign(_get_all(folder).keys())
	return ids


static func get_cues() -> Array:
	return _get_all("cues").values()


## Música ou ambiente, conforme `kind`, de um lugar, um clima e uma parte do dia: o da primeira cena
## que combina. Retorna vazio se nenhuma combinar.
static func choose(kind: String, setting: String, mood: String, period: String) -> String:
	for scene: Dictionary in _get_all("scenes").values():
		if not scene[kind].is_empty() and _fits(scene.when, setting, mood, period):
			return scene[kind]
	return ""


## Arquivos de um som, um para cada variação.
static func get_files(sound: Dictionary) -> Array[String]:
	var files: Array[String] = []
	for number in sound.count:
		files.append(sound.file.replace("#", str(number + 1)))
	return files


## Problemas que a forma de cada arquivo não mostra: nomes que não existem e arquivos que faltam.
static func find_problems(content: Dictionary) -> Array[String]:
	var problems: Array[String] = []
	for sound: Dictionary in content.sounds.values():
		for file in get_files(sound):
			_check_file(problems, sound.id, file)
	for track: Dictionary in content.tracks.values():
		_check_file(problems, track.id, track.file)
	for family: Dictionary in content.sets.values():
		for sound_id: String in family.sounds.values():
			_check_name(problems, family.id, content.sounds, sound_id)
	for playlist: Dictionary in content.playlists.values():
		for track_id: String in playlist.tracks:
			_check_name(problems, playlist.id, content.tracks, track_id)
		_check_range(problems, playlist.id, playlist.pause)
	for ambience: Dictionary in content.ambiences.values():
		for layer: Dictionary in ambience.beds + ambience.calls:
			_check_name(problems, ambience.id, content.sounds, layer.sound)
			var is_bed := not layer.has("every")
			if is_bed != content.sounds.get(layer.sound, {}).get("loop", is_bed):
				problems.append("%s: '%s' deveria %sser contínuo." % [
					ambience.id, layer.sound, "" if is_bed else "não "
				])
			_check_range(problems, ambience.id, layer.get("every", [0, 0]))
	for scene: Dictionary in content.scenes.values():
		_check_name(problems, scene.id, content.playlists, scene.music)
		_check_name(problems, scene.id, content.ambiences, scene.ambience)
	for cue: Dictionary in content.cues.values():
		_check_name(problems, cue.id, content.sounds, cue.sound)
		_check_name(problems, cue.id, content.playlists, cue.music)
		for pattern: Dictionary in [cue.on] + cue.until:
			_check_pattern(problems, cue.id, pattern)
	return problems


static func _get_all(folder: String) -> Dictionary:
	if _content.is_empty():
		_load()
	return _content[folder]


static func _load() -> void:
	var problems: Array[String] = []
	for folder in _SPECS:
		var catalog := JsonCatalog.new()
		_content[folder] = catalog.load_from(DIRECTORY.path_join(folder), _SPECS[folder])
		problems.append_array(catalog.problems)
	for problem in problems + find_problems(_content):
		push_error("Catálogo de áudio: %s" % problem)


static func _fits(when: Dictionary, setting: String, mood: String, period: String) -> bool:
	return (when.setting.is_empty() or setting in when.setting) \
			and (when.mood.is_empty() or mood in when.mood) \
			and (when.period.is_empty() or period in when.period)


static func _check_file(problems: Array[String], id: String, file: String) -> void:
	if not ResourceLoader.exists(StreamCache.get_path_of(file)):
		problems.append("%s: não existe o arquivo '%s'." % [id, file])


static func _check_name(
	problems: Array[String], id: String, known: Dictionary, name: String
) -> void:
	if not name.is_empty() and not known.has(name):
		problems.append("%s: '%s' não existe." % [id, name])


static func _check_range(problems: Array[String], id: String, limits: Array) -> void:
	if limits[0] > limits[1]:
		problems.append("%s: o intervalo %s está invertido." % [id, limits])


static func _check_pattern(problems: Array[String], id: String, pattern: Dictionary) -> void:
	var type: Variant = pattern.get("event")
	if type is not String or not GameEvent.SCHEMA.has(type):
		problems.append("%s: o evento '%s' não existe." % [id, type])
		return
	for field: String in pattern:
		if field != "event" and not GameEvent.SCHEMA[type].has(field):
			problems.append("%s: o evento '%s' não tem '%s'." % [id, type, field])
