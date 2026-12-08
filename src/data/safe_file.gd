class_name SafeFile
## Grava sem arriscar o que já estava gravado.
##
## A primeira linha do arquivo traz a soma de todo o resto, então um arquivo cortado ou alterado é
## reconhecido. Cada gravação é conferida antes de tomar o lugar da anterior, que vira a cópia de
## segurança. Em qualquer instante existe ao menos um arquivo inteiro.

enum State {
	MISSING,
	GOOD,
	## O arquivo se perdeu, e o conteúdo é o da cópia de segurança.
	RECOVERED,
	DAMAGED,
	## Inteiro, mas escrito de um jeito que este jogo ainda não conhece.
	UNKNOWN,
}

const BACKUP := ".bak"
const TEMPORARY := ".tmp"
const DAMAGED := ".damaged"

const _MARK := "RPG2D-SAVE"
const _VERSION := 1
## Nenhuma aventura chega perto disso. Evita travar o jogo com um arquivo enorme.
const _MAX_SIZE := 32 * 1024 * 1024


## Conteúdo mais novo que estiver inteiro: `state` e `text`. Não muda nenhum arquivo.
static func read(path: String) -> Dictionary:
	# Uma gravação interrompida depois de conferida é mais nova do que o arquivo.
	var pending := _inspect(path + TEMPORARY)
	if pending.state == State.GOOD:
		return pending
	var current := _inspect(path)
	if current.state in [State.GOOD, State.UNKNOWN]:
		return current
	var backup := _inspect(path + BACKUP)
	if backup.state == State.GOOD:
		return {"state": State.RECOVERED, "text": backup.text}
	if current.state == State.MISSING and backup.state == State.MISSING:
		return {
			"state": State.MISSING if pending.state == State.MISSING else State.DAMAGED, "text": ""
		}
	return {"state": State.DAMAGED, "text": ""}


## O mesmo, só da cópia de segurança: para quem recusou o conteúdo, embora inteiro.
static func read_backup(path: String) -> Dictionary:
	return _inspect(path + BACKUP)


static func write(path: String, text: String) -> Error:
	var error := _finish_interrupted(path)
	if error != OK:
		return error
	error = _write_checked(path + TEMPORARY, text)
	return error if error != OK else _promote(path)


## Remove o arquivo e tudo o que foi guardado junto dele.
static func remove(path: String) -> Error:
	for file_name in list_parts(path):
		var error := DirAccess.remove_absolute(path.get_base_dir().path_join(file_name))
		if error != OK:
			return error
	return OK


## Nomes do arquivo e das cópias dele que existem.
static func list_parts(path: String) -> Array[String]:
	var parts: Array[String] = []
	var name := path.get_file()
	for file_name in DirAccess.get_files_at(path.get_base_dir()):
		if file_name in [name, name + BACKUP, name + TEMPORARY]:
			parts.append(file_name)
		elif file_name.begins_with(name + DAMAGED):
			parts.append(file_name)
	return parts


## Uma gravação completa que não chegou a tomar o lugar do arquivo faz isso agora.
static func _finish_interrupted(path: String) -> Error:
	return _promote(path) if _inspect(path + TEMPORARY).state == State.GOOD else OK


static func _write_checked(path: String, text: String) -> Error:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_string("%s %d %s\n%s" % [_MARK, _VERSION, text.sha256_text(), text])
	file.flush()
	var error := file.get_error()
	file.close()
	if error != OK:
		return error
	var written := _inspect(path)
	return OK if written.state == State.GOOD and written.text == text else ERR_FILE_CORRUPT


## Põe a gravação conferida no lugar do arquivo. O que havia vira a cópia de segurança; se estava
## ilegível, é posto de lado, e a cópia antiga continua.
static func _promote(path: String) -> Error:
	match _inspect(path).state:
		State.GOOD:
			var error := DirAccess.rename_absolute(path, path + BACKUP)
			if error != OK:
				return error
		State.DAMAGED, State.UNKNOWN:
			var error := put_aside(path)
			if error != OK:
				return error
	return DirAccess.rename_absolute(path + TEMPORARY, path)


## Muda o nome do arquivo, para ninguém gravar por cima dele.
static func put_aside(path: String) -> Error:
	var number := 1
	while FileAccess.file_exists("%s%s%d" % [path, DAMAGED, number]):
		number += 1
	return DirAccess.rename_absolute(path, "%s%s%d" % [path, DAMAGED, number])


static func _inspect(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {"state": State.MISSING, "text": ""}
	var damaged := {"state": State.DAMAGED, "text": ""}
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null or file.get_length() > _MAX_SIZE:
		return damaged
	var bytes := file.get_buffer(file.get_length())
	var end := bytes.find("\n".unicode_at(0))
	if end < 0:
		return damaged
	var header := bytes.slice(0, end).get_string_from_ascii().split(" ")
	if header.size() != 3 or header[0] != _MARK or not header[1].is_valid_int():
		return damaged
	if header[1].to_int() != _VERSION:
		return {"state": State.UNKNOWN, "text": ""}
	var content := bytes.slice(end + 1)
	if _sum(content) != header[2]:
		return damaged
	return {"state": State.GOOD, "text": content.get_string_from_utf8()}


static func _sum(content: PackedByteArray) -> String:
	var context := HashingContext.new()
	context.start(HashingContext.HASH_SHA256)
	if not content.is_empty():
		context.update(content)
	return context.finish().hex_encode()
