class_name SavesScreen
extends ListScreen
## Aventuras gravadas: continuar, duplicar ou excluir uma delas.

const _FIGURE_SIZE := Vector2(104, 120)

var _adventures: Array[SavedAdventure] = []

@onready var _confirm_box: ConfirmBox = $ConfirmBox


func _get_title() -> String:
	return "Carregar campanha"


func _get_empty_text() -> String:
	return "Nenhuma aventura salva ainda. Comece uma nova campanha: o jogo a salva sozinho."


func _list_rows() -> Array[String]:
	_adventures = SaveStore.load_all()
	var rows: Array[String] = []
	for adventure in _adventures:
		if adventure.campaign_name.is_empty():
			rows.append("Aventura danificada")
		else:
			rows.append("%s · %s" % [SaveTexts.get_date(adventure.saved_at), adventure.campaign_name])
	return rows


func _show_details(index: int) -> void:
	var adventure := _adventures[index]
	if not adventure.is_usable():
		_add_text("Não dá para abrir", &"InkTitleLabel", 28)
		_add_text(adventure.get_problem())
		_add_text("Arquivo: %s.save" % adventure.id)
		return
	_add_text(adventure.campaign_name, &"InkTitleLabel", 30)
	_add_heroes(adventure)
	_add_text("Lugar: %s" % adventure.place, &"InkStrongLabel")
	_add_text(adventure.chapter)
	_add_text("Tempo de jogo: %s" % SaveTexts.get_played(adventure.played))
	_add_text("Salva em %s" % SaveTexts.get_date(adventure.saved_at))
	_add_text("Dificuldade: %s" % Difficulty.NAMES[adventure.difficulty])
	if adventure.status == SavedAdventure.Status.RECOVERED:
		_add_text(adventure.get_problem(), &"WarningLabel", 20)


func _add_heroes(adventure: SavedAdventure) -> void:
	var box := HBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	_details.add_child(box)
	var sheets := adventure.create_sheets()
	for player in sheets:
		var column := VBoxContainer.new()
		column.custom_minimum_size.x = 158.0
		box.add_child(column)
		var figure := HeroFigure.new()
		figure.custom_minimum_size = _FIGURE_SIZE
		figure.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		column.add_child(figure)
		figure.display(sheets[player])
		for text: String in [
			sheets[player].character_name,
			"%s, nível %d" % [sheets[player].character_class.display_name, sheets[player].level],
		]:
			var label := Label.new()
			label.theme_type_variation = &"InkLabel"
			label.add_theme_font_size_override("font_size", 18)
			label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			label.clip_text = true
			label.text = text
			column.add_child(label)


func _get_actions() -> Dictionary[MenuInput.Command, Dictionary]:
	var actions: Dictionary[MenuInput.Command, Dictionary] = {}
	if not _adventures.is_empty():
		if _adventures[_cursor].is_usable():
			actions[MenuInput.Command.CONFIRM] = {"text": "continuar", "run": _continue}
			actions[MenuInput.Command.INVENTORY] = {"text": "duplicar", "run": _copy}
		actions[MenuInput.Command.JOURNAL] = {"text": "excluir", "run": _delete}
	actions[MenuInput.Command.BACK] = {"text": "voltar", "run": SceneRouter.go_to_main_menu}
	return actions


func _continue() -> void:
	var problems := AdventureGate.prepare(_adventures[_cursor])
	if problems.is_empty():
		SceneRouter.go_to_gathering()
	else:
		_message_label.text = "\n".join(problems)


func _copy() -> void:
	var adventure := _adventures[_cursor]
	if not await _ask(
		_confirm_box, "Duplicar esta aventura?",
		"As duas cópias seguem separadas: o que acontecer em uma não muda a outra.", "Duplicar"
	):
		return
	var copy := SaveStore.copy(adventure.id)
	_reload()
	_message_label.text = (
		"Não foi possível gravar a cópia." if copy == null else "Aventura duplicada."
	)


func _delete() -> void:
	var adventure := _adventures[_cursor]
	if not await _ask(
		_confirm_box, "Excluir esta aventura?",
		"%s\nEla e as cópias de segurança somem do computador. Os personagens de vocês continuam."
		% ("Aventura danificada" if adventure.campaign_name.is_empty() else "%s, %s, %s de jogo." % [
			adventure.campaign_name, adventure.place, SaveTexts.get_played(adventure.played)
		]), "Excluir"
	):
		return
	var error := SaveStore.delete(adventure.id)
	_reload()
	_message_label.text = (
		"Aventura excluída." if error == OK else "Não foi possível excluir a aventura."
	)
