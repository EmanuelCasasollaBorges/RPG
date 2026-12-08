class_name CampaignFixture
## Campanha de teste, gravada em uma pasta temporária.

## Fora da pasta do jogo, como ficaria uma campanha baixada.
const DIRECTORY := "user://tests/campaign"


## Campanha mínima e correta, com todos os tipos de elemento.
static func create_files() -> Dictionary:
	return {
		"campaign.json": {
			"format": 1,
			"id": "test",
			"name": "Teste",
			"description": "Campanha dos testes.",
			"version": "1.0.0",
			"start": {"map": "village", "entry": "start"},
			"chapters": [
				{"id": "one", "name": "Um", "description": "Começo.", "quests": ["rescue"]}
			],
		},
		"maps/village.json": {
			"id": "village",
			"name": "Vila",
			"scene": "village",
			"entities": [
				{"kind": "npc", "spot": "plaza_center", "npc": "ana"},
				{
					"kind": "chest", "spot": "plaza_corner", "id": "box", "name": "Baú",
					"pages": ["Uma chave."], "effects": [{"set_flag": "has_key"}],
				},
				{
					"kind": "door", "spot": "forest_gate", "id": "gate", "name": "Portão",
					"to": {"map": "village", "entry": "start"},
					"locked": {"if": [{"flag": "has_key", "is": false}], "text": "Trancado."},
				},
			],
		},
		"npcs/ana.json": {
			"id": "ana", "name": "Ana", "race": "elf", "class": "mage", "dialogue": "ana",
			"appearance": {"skin": 1},
		},
		"dialogues/ana.json": {
			"id": "ana",
			"starts": [
				{"node": "bye", "if": [{"quest": "rescue", "is": "active"}]},
				{"node": "hello"},
			],
			"nodes": [
				{
					"id": "hello",
					"text": "Ajuda?",
					"options": [
						{"text": "Sim.", "effects": [{"start_quest": "rescue"}]},
						{"text": "Não.", "next": "bye"},
					],
				},
				{"id": "bye", "text": "Até logo."},
			],
		},
		"quests/rescue.json": {
			"id": "rescue",
			"name": "Resgate",
			"description": "Encontre Téo.",
			"objectives": [
				{
					"id": "look", "text": "Olhe a vila.",
					"done_when": {"event": "map_entered", "map": "village"},
				},
			],
		},
		"encounters/wolves.json": {
			"id": "wolves",
			"name": "Lobos",
			"description": "Dois lobos.",
			"map": "village",
			"spot": "forest_gate",
			"when": {"event": "object_used", "object": "gate"},
			"enemies": [{"creature": "wolf", "count": [1, 2, 2, 3]}],
		},
		"items/all.json": [
			_create_item("key", "Chave", "key", {"icon": "iron_key"}),
			_create_item("apple", "Maçã", "food", {"icon": "bread", "stack": 10, "value": 5}),
			_create_item("fang", "Presa", "treasure", {"icon": "fang", "value": 200}),
		],
		"shops/bazaar.json": {
			"id": "bazaar", "name": "Bazar", "npc": "ana", "buys": ["weapon", "treasure", "food"],
			"stock": [
				{"item": "torch"}, {"item": "healing_potion", "count": 2},
				{"item": "apple", "count": 5, "price": 10},
			],
		},
		"narrations/all.json": [
			{
				"id": "opening", "text": "Era uma vez.",
				"when": {"event": "adventure_started", "campaign": "test"},
			},
			{
				"id": "box", "text": "O baú range.",
				"when": {"event": "object_used", "object": "box", "player": 1},
			},
		],
	}


static func _create_item(
	id: String, name: String, category: String, extra: Dictionary
) -> Dictionary:
	return {
		"id": id, "name": name, "description": "%s de teste." % name, "category": category
	}.merged(extra)


## Grava e lê a campanha, antes alterada por `change`, se houver. Retorna `null` se a
## alteração a tornar inválida.
static func load_changed(change := Callable()) -> Campaign:
	var files := create_files()
	if change.is_valid():
		change.call(files)
	save(files)
	return CampaignLoader.new().load_from(DIRECTORY)


## Grava os arquivos em uma pasta limpa. Um conteúdo `null` deixa o arquivo de fora.
static func save(files: Dictionary) -> void:
	clear()
	for path: String in files:
		if files[path] != null:
			write(path, files[path])


## Um texto é gravado como está; qualquer outro conteúdo, como JSON.
static func write(path: String, content: Variant) -> void:
	var full_path := DIRECTORY.path_join(path)
	DirAccess.make_dir_recursive_absolute(full_path.get_base_dir())
	var file := FileAccess.open(full_path, FileAccess.WRITE)
	file.store_string(content if content is String else JSON.stringify(content))


static func clear() -> void:
	DirAccess.make_dir_recursive_absolute(DIRECTORY)
	for folder in DirAccess.get_directories_at(DIRECTORY):
		for file_name in DirAccess.get_files_at(DIRECTORY.path_join(folder)):
			DirAccess.remove_absolute(DIRECTORY.path_join(folder).path_join(file_name))
	for file_name in DirAccess.get_files_at(DIRECTORY):
		DirAccess.remove_absolute(DIRECTORY.path_join(file_name))
