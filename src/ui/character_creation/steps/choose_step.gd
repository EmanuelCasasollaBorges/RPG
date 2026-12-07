class_name ChooseStep
extends RowStep
## Primeira etapa: criar um personagem ou escolher um salvo.

var _saved_sheets: Array[CharacterSheet] = []
var _list: VBoxContainer
var _detail_label: Label


func _ready() -> void:
	_list = _add_scrolling_list()
	_detail_label = _add_label(&"InkLabel")
	_detail_label.custom_minimum_size.y = 48.0

	PlayerRoster.slots_changed.connect(_reload)
	_reload()


## Ao sair da tela, a etapa ainda existe até o fim do quadro. Se outro jogador confirmasse
## nesse intervalo, ela tentaria refazer a lista.
func _exit_tree() -> void:
	PlayerRoster.slots_changed.disconnect(_reload)


func get_title() -> String:
	return "Herói"


## Personagem salvo em destaque, ou `null` se a opção for criar um novo.
func get_chosen() -> CharacterSheet:
	return _saved_sheets[_cursor - 1] if _cursor > 0 else null


func get_preview() -> CharacterSheet:
	var chosen := get_chosen()
	return chosen if chosen != null else sheet


func get_advance_text() -> String:
	return "Criar" if get_chosen() == null else "Escolher"


func get_problem() -> String:
	var chosen := get_chosen()
	if chosen != null and PlayerRoster.is_sheet_taken(chosen, slot):
		return "Outro jogador já escolheu."
	return ""


## Põe em destaque o personagem salvo com o identificador, se existir.
func highlight(id: String) -> void:
	for index in _saved_sheets.size():
		if _saved_sheets[index].id == id:
			_select(index + 1)


## Refaz a lista: outro jogador pode ter acabado de salvar ou de escolher um personagem.
func _reload() -> void:
	var chosen := get_chosen() if not _rows.is_empty() else null
	for row in _rows:
		row.queue_free()
		_list.remove_child(row)
	_rows.clear()
	_cursor = 0

	_saved_sheets = CharacterStore.load_all()
	_add_row("Criar novo", _list)
	for saved in _saved_sheets:
		var row := _add_row(saved.character_name, _list)
		if PlayerRoster.is_sheet_taken(saved, slot):
			row.modulate.a = 0.55
	_select(0)
	if chosen != null:
		highlight(chosen.id)


func _on_selected(index: int) -> void:
	if index > 0:
		var is_old := get_chosen().get_skills_left() > 0
		_detail_label.text = "Herói antigo: falta escolher as perícias." if is_old else ""
	elif _saved_sheets.is_empty():
		_detail_label.text = "Nenhum herói salvo ainda. Crie o primeiro!"
	else:
		_detail_label.text = "Crie um herói ou escolha um já salvo."
