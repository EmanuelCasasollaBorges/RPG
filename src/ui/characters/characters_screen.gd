class_name CharactersScreen
extends ListScreen
## Personagens salvos, que podem começar aventuras novas. Aqui dá para vê-los e criar outros.

const _FIGURE_SIZE := Vector2(130, 150)

var _sheets: Array[CharacterSheet] = []
var _adventures: Array[SavedAdventure] = []


func _ready() -> void:
	_adventures = SaveStore.load_all().filter(
		func(adventure: SavedAdventure) -> bool: return adventure.is_usable()
	)
	super()


func _get_title() -> String:
	return "Meus personagens"


func _get_empty_text() -> String:
	return "Nenhum herói salvo ainda. Crie o primeiro!"


func _list_rows() -> Array[String]:
	_sheets = CharacterStore.load_all()
	var rows: Array[String] = []
	for sheet in _sheets:
		rows.append(sheet.character_name)
	return rows


func _show_details(index: int) -> void:
	var sheet := _sheets[index]
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 20)
	_details.add_child(header)
	var figure := HeroFigure.new()
	figure.custom_minimum_size = _FIGURE_SIZE
	header.add_child(figure)
	figure.display(sheet)
	var title := Label.new()
	title.theme_type_variation = &"InkTitleLabel"
	title.add_theme_font_size_override("font_size", 28)
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.text = "%s\n%s" % [sheet.character_name, sheet.get_summary()]
	header.add_child(title)
	_add_text("   ".join(Attributes.ALL.map(func(attribute: String) -> String:
		return "%s %d" % [Attributes.NAMES[attribute], sheet.get_attribute(attribute)]
	)))
	var skills := sheet.get_skills().map(
		func(skill: String) -> String: return Skills.NAMES[skill]
	)
	_add_text(
		"Perícias: %s" % ", ".join(skills) if sheet.get_skills_left() == 0
		else "Herói antigo: falta escolher as perícias, ao começar uma campanha."
	)
	_add_text(_describe_adventures(sheet))


## Cada aventura leva a sua cópia do personagem, com o nível dela.
func _describe_adventures(sheet: CharacterSheet) -> String:
	var lines := PackedStringArray()
	for adventure in _adventures:
		var heroes := adventure.create_sheets()
		for player in heroes:
			if heroes[player].id == sheet.id:
				lines.append("%s, nível %d" % [adventure.campaign_name, heroes[player].level])
	if lines.is_empty():
		return "Ainda não está em nenhuma aventura salva."
	var shown := lines.slice(0, 3)
	if lines.size() > shown.size():
		shown.append("e mais %d" % (lines.size() - shown.size()))
	return "Nas aventuras: %s" % "; ".join(shown)


func _get_actions() -> Dictionary[MenuInput.Command, Dictionary]:
	return {
		MenuInput.Command.INVENTORY: {"text": "criar herói", "run": _create},
		MenuInput.Command.BACK: {"text": "voltar", "run": SceneRouter.go_to_main_menu},
	}


## Quem pediu cria o herói com o próprio dispositivo.
func _create() -> void:
	PlayerRoster.reset()
	PlayerRoster.claim(_device)
	PlayerRoster.lock()
	CharacterCreation.is_workshop = true
	SceneRouter.go_to_character_creation()
