class_name TipCatalog
## Dicas do tutorial, lidas de `data/tips` na primeira consulta. São do jogo, iguais em todas as
## campanhas, e nunca contam nada da história.
##
## `level` diz para quem é a dica: `rules`, as regras do RPG, só para quem está começando; `game`, o
## jeito deste jogo, também para quem já conhece RPG. `important` pede a voz do mestre, se houver.

const DIRECTORY := "res://data/tips"
const LEVELS: Array[String] = ["rules", "game"]
const MAX_TEXT_LENGTH := 300
## Botões que o texto pode citar, trocados pelo nome no controle de quem lê.
const BUTTONS: Dictionary[String, MenuInput.Command] = {
	"{confirm}": MenuInput.Command.CONFIRM, "{back}": MenuInput.Command.BACK,
	"{journal}": MenuInput.Command.JOURNAL, "{inventory}": MenuInput.Command.INVENTORY,
	"{map}": MenuInput.Command.MAP, "{start}": MenuInput.Command.START,
	"{previous}": MenuInput.Command.PREVIOUS,
}

const TIP := {
	"required": {
		"id": SchemaReader.ID,
		"title": {"line": 40},
		"text": {"text": MAX_TEXT_LENGTH},
		"level": {"choice": LEVELS},
	},
	"optional": {"important": [SchemaReader.BOOL, false]},
}

static var _tips: Dictionary[String, Dictionary] = {}
static var _order: Array[String] = []


static func find(id: String) -> Dictionary:
	_load()
	return _tips.get(id, {})


## Na ordem dos arquivos, que é a de quem aprende.
static func get_ids() -> Array[String]:
	_load()
	return _order.duplicate()


## O texto com os nomes dos botões de quem está jogando, como "Enter ou X".
static func get_text(id: String) -> String:
	var text: String = find(id).get("text", "")
	for token: String in BUTTONS:
		if token in text:
			var names := PlayerRoster.get_button_names(BUTTONS[token])
			if names.is_empty():
				names = InputDevice.get_button_name(InputDevice.KEYBOARD, BUTTONS[token])
			text = text.replace(token, names)
	return text


static func _load() -> void:
	if not _order.is_empty():
		return
	var problems: Array[String] = []
	for file_name in DirAccess.get_files_at(DIRECTORY):
		if not file_name.ends_with(".json"):
			continue
		var path := DIRECTORY.path_join(file_name)
		var data: Variant = JsonFile.read(path, file_name, problems)
		if not data is Array:
			continue
		var reader := SchemaReader.new()
		var tips: Variant = reader.read(data, {"list_of": TIP}, file_name)
		problems.append_array(reader.problems)
		if not reader.problems.is_empty():
			continue
		for tip: Dictionary in tips:
			if _tips.has(tip.id):
				problems.append("%s: a dica '%s' já existe." % [file_name, tip.id])
				continue
			if tip.important and "{" in tip.text:
				# A voz é gravada para um texto só, e os botões mudam com o controle.
				problems.append("%s: a dica '%s' tem voz e não pode citar botões." % [file_name, tip.id])
			_tips[tip.id] = tip
			_order.append(tip.id)
	for problem in problems:
		push_error("Dicas: %s" % problem)
