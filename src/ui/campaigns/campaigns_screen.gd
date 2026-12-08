class_name CampaignsScreen
extends ListScreen
## Escolha da campanha de uma aventura nova, entre as instaladas.

var _campaigns: Array[Dictionary] = []


func _get_title() -> String:
	return "Nova campanha"


func _get_empty_text() -> String:
	return "Nenhuma campanha instalada."


func _list_rows() -> Array[String]:
	_campaigns = CampaignLibrary.list()
	var rows: Array[String] = []
	for campaign in _campaigns:
		rows.append(campaign.name)
	return rows


func _show_details(index: int) -> void:
	_add_text(_campaigns[index].name, &"InkTitleLabel", 30)
	_add_text(_campaigns[index].description, &"InkLabel", 24)
	_add_text("Versão %s" % _campaigns[index].version, &"InkLabel", 20)


func _get_actions() -> Dictionary[MenuInput.Command, Dictionary]:
	var actions: Dictionary[MenuInput.Command, Dictionary] = {}
	if not _campaigns.is_empty():
		actions[MenuInput.Command.CONFIRM] = {"text": "jogar", "run": _choose}
	actions[MenuInput.Command.BACK] = {"text": "voltar", "run": SceneRouter.go_to_main_menu}
	return actions


## Uma campanha com erros não pode fazer o grupo criar heróis à toa.
func _choose() -> void:
	var directory: String = _campaigns[_cursor].directory
	var loader := CampaignLoader.new()
	if loader.load_from(directory) == null:
		push_warning("Campanha recusada:\n%s" % "\n".join(loader.problems))
		_message_label.text = "Esta campanha tem erros: %s" % loader.problems[0]
		return
	NextAdventure.begin(directory)
	SceneRouter.go_to_lobby()
