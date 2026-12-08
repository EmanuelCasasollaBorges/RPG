class_name NextAdventure
## O que a cena da aventura vai abrir: uma campanha desde o começo ou uma aventura gravada.

const DEFAULT_DIRECTORY := "res://campaigns/missing_villager"

## Pasta da campanha.
static var campaign_directory := DEFAULT_DIRECTORY

static var _saved: SavedAdventure


static func begin(directory: String) -> void:
	campaign_directory = directory
	_saved = null


static func resume(adventure: SavedAdventure, directory: String) -> void:
	campaign_directory = directory
	_saved = adventure


## Aventura que será retomada, ou `null`.
static func get_saved() -> SavedAdventure:
	return _saved


## Aventura a retomar, ou `null` para começar do zero. Só é entregue uma vez.
static func take_saved() -> SavedAdventure:
	var saved := _saved
	_saved = null
	return saved
