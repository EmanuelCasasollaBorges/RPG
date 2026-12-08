class_name CampaignLibrary
## Campanhas instaladas: as do jogo e as que o jogador puser na pasta dele.
##
## Lê só o começo de cada uma, para listar depressa. Quem confere o resto é o `CampaignLoader`, quando
## a aventura vai começar.

const _MAIN_FILE := "campaign.json"

## Pastas em que procurar. Cada campanha é uma subpasta. Se duas tiverem o mesmo identificador, vale a
## da primeira pasta.
static var directories: Array[String] = ["res://campaigns", "user://campaigns"]


## Cada campanha, com `id`, `name`, `description`, `version` e `directory`.
static func list() -> Array[Dictionary]:
	var campaigns: Array[Dictionary] = []
	var known: Array[String] = []
	for directory in directories:
		if not DirAccess.dir_exists_absolute(directory):
			continue
		for folder in DirAccess.get_directories_at(directory):
			var campaign := _read_summary(directory.path_join(folder))
			if not campaign.is_empty() and campaign.id not in known:
				known.append(campaign.id)
				campaigns.append(campaign)
	return campaigns


## Pasta da campanha, ou vazio se ela não estiver instalada.
static func find_directory(campaign_id: String) -> String:
	for campaign in list():
		if campaign.id == campaign_id:
			return campaign.directory
	return ""


static func _read_summary(directory: String) -> Dictionary:
	var path := directory.path_join(_MAIN_FILE)
	if not FileAccess.file_exists(path):
		return {}
	var problems: Array[String] = []
	var data: Variant = JsonFile.read(path, _MAIN_FILE, problems)
	if data is not Dictionary or data.get("format") != float(CampaignSchema.FORMAT):
		push_warning("Campanha ignorada em %s: %s" % [directory, problems])
		return {}
	var summary := {"directory": directory}
	for field: String in ["id", "name", "description", "version"]:
		if data.get(field) is not String:
			push_warning("Campanha ignorada em %s: falta '%s'." % [directory, field])
			return {}
		summary[field] = data[field]
	return summary
