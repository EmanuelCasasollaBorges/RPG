class_name SaveStore
## Aventuras gravadas no computador, uma por arquivo, com a cópia anterior ao lado.

const _EXTENSION := ".save"

## Pasta das aventuras. Os testes usam outra para não tocar nas do jogador.
static var directory := "user://saves"


## Todas as aventuras, da mais recente para a mais antiga. As que não puderam ser lidas vêm no fim.
static func load_all() -> Array[SavedAdventure]:
	var adventures: Array[SavedAdventure] = []
	for id in _list_ids():
		adventures.append(load_one(id))
	adventures.sort_custom(func(a: SavedAdventure, b: SavedAdventure) -> bool:
		if a.is_usable() != b.is_usable():
			return a.is_usable()
		return a.saved_at > b.saved_at if a.saved_at != b.saved_at else a.id > b.id
	)
	return adventures


## A mais recente que possa ser aberta, ou `null`.
static func load_latest() -> SavedAdventure:
	var adventures := load_all()
	return null if adventures.is_empty() or not adventures[0].is_usable() else adventures[0]


## Aventura com o identificador, mesmo que não possa ser aberta, ou `null` se não existir. Não muda
## nenhum arquivo.
static func load_one(id: String) -> SavedAdventure:
	var content := SafeFile.read(_get_path(id))
	var adventure := SavedAdventure.new()
	match content.state:
		SafeFile.State.MISSING:
			return null
		SafeFile.State.UNKNOWN:
			adventure.status = SavedAdventure.Status.NEWER
		SafeFile.State.DAMAGED:
			adventure.status = SavedAdventure.Status.DAMAGED
		_:
			adventure = _decode(id, content)
	# O nome do arquivo é que vale: alguém pode tê-lo copiado.
	adventure.id = id
	return adventure


## O conteúdo inteiro também pode ser recusado. Nesse caso, a cópia ainda pode servir.
static func _decode(id: String, content: Dictionary) -> SavedAdventure:
	var problems: Array[String] = []
	var adventure := SaveFormat.decode(content.text, problems)
	if not problems.is_empty():
		push_warning("Aventura %s recusada:\n%s" % [id, "\n".join(problems)])
	var is_recovered: bool = content.state == SafeFile.State.RECOVERED
	if adventure.status == SavedAdventure.Status.DAMAGED and not is_recovered:
		var backup := SafeFile.read_backup(_get_path(id))
		if backup.state == SafeFile.State.GOOD:
			var previous := SaveFormat.decode(backup.text)
			if previous.is_usable():
				adventure = previous
				is_recovered = true
	if adventure.is_usable() and is_recovered:
		adventure.status = SavedAdventure.Status.RECOVERED
	return adventure


static func write(adventure: SavedAdventure) -> Error:
	var error := DirAccess.make_dir_recursive_absolute(directory)
	if error != OK:
		return error
	if adventure.id.is_empty():
		adventure.id = create_id()
	var path := _get_path(adventure.id)
	error = _keep_unreadable(path)
	return error if error != OK else SafeFile.write(path, SaveFormat.encode(adventure))


## Cópia independente, com outro identificador, ou `null` se não for possível.
static func copy(id: String) -> SavedAdventure:
	var adventure := load_one(id)
	if adventure == null or not adventure.is_usable():
		return null
	adventure.id = create_id()
	adventure.status = SavedAdventure.Status.READY
	return adventure if write(adventure) == OK else null


## Exclui a aventura e as cópias dela.
static func delete(id: String) -> Error:
	return SafeFile.remove(_get_path(id))


## Identificador novo. O começo é a hora, e o resto evita que dois coincidam.
static func create_id() -> String:
	return "%d-%08x" % [int(Time.get_unix_time_from_system()), randi()]


## Um arquivo inteiro, mas que este jogo não entende, não pode virar a cópia de segurança: na gravação
## seguinte, ela seria substituída.
static func _keep_unreadable(path: String) -> Error:
	var content := SafeFile.read(path)
	if content.state != SafeFile.State.GOOD or SaveFormat.decode(content.text).is_usable():
		return OK
	return SafeFile.put_aside(path) if FileAccess.file_exists(path) else OK


static func _list_ids() -> Array[String]:
	var ids: Array[String] = []
	if not DirAccess.dir_exists_absolute(directory):
		return ids
	for file_name in DirAccess.get_files_at(directory):
		var end := file_name.find(_EXTENSION)
		if end > 0 and file_name.left(end) not in ids and _is_part(file_name.substr(end)):
			ids.append(file_name.left(end))
	return ids


## Só o arquivo, a cópia e a gravação pendente. Um arquivo posto de lado não é uma aventura.
static func _is_part(suffix: String) -> bool:
	return suffix.trim_prefix(_EXTENSION) in ["", SafeFile.BACKUP, SafeFile.TEMPORARY]


static func _get_path(id: String) -> String:
	return directory.path_join(id + _EXTENSION)
