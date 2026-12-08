class_name AdventureGate
## Confere se uma aventura gravada pode continuar neste computador.


## O que impede a aventura de abrir, ou uma lista vazia. Sem problemas, ela fica pronta em
## `NextAdventure`. Nenhum arquivo muda.
static func prepare(adventure: SavedAdventure) -> Array[String]:
	if not adventure.is_usable():
		return [adventure.get_problem()]
	var directory := CampaignLibrary.find_directory(adventure.campaign_id)
	if directory.is_empty():
		return ["A campanha \"%s\" não está instalada." % adventure.campaign_name]
	var loader := CampaignLoader.new()
	var campaign := loader.load_from(directory)
	if campaign == null:
		push_warning("Campanha recusada:\n%s" % "\n".join(loader.problems))
		return ["A campanha \"%s\" instalada tem erros." % adventure.campaign_name]
	var problems := SaveChecker.find_problems(adventure, campaign)
	if problems.is_empty():
		NextAdventure.resume(adventure, directory)
		return []
	push_warning("Aventura %s recusada:\n%s" % [adventure.id, "\n".join(problems)])
	return ["Feita na versão %s da campanha, e a instalada é a %s. %s" % [
		adventure.campaign_version, campaign.version, problems[0]
	]]
