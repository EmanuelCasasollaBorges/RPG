extends Node
## Autoload `SceneRouter`: troca entre as telas principais do jogo.

const MAIN_MENU := "res://src/ui/main_menu/main_menu.tscn"
const CREDITS := "res://src/ui/credits/credits_screen.tscn"
const SETTINGS := "res://src/ui/settings/settings_screen.tscn"
const SAVES := "res://src/ui/saves/saves_screen.tscn"
const CAMPAIGNS := "res://src/ui/campaigns/campaigns_screen.tscn"
const CHARACTERS := "res://src/ui/characters/characters_screen.tscn"
const GATHERING := "res://src/ui/gathering/gathering_screen.tscn"
const LOBBY := "res://src/ui/lobby/lobby.tscn"
const CHARACTER_CREATION := "res://src/ui/character_creation/character_creation.tscn"
const WORLD := "res://src/world/world.tscn"


func go_to_main_menu() -> void:
	_change_to(MAIN_MENU)


func go_to_credits() -> void:
	_change_to(CREDITS)


func go_to_settings() -> void:
	_change_to(SETTINGS)


func go_to_saves() -> void:
	_change_to(SAVES)


func go_to_campaigns() -> void:
	_change_to(CAMPAIGNS)


func go_to_characters() -> void:
	_change_to(CHARACTERS)


## Reúne o grupo da aventura que está em `NextAdventure`.
func go_to_gathering() -> void:
	_change_to(GATHERING)


func go_to_lobby() -> void:
	_change_to(LOBBY)


func go_to_character_creation() -> void:
	_change_to(CHARACTER_CREATION)


func go_to_world() -> void:
	_change_to(WORLD)


func _change_to(scene_path: String) -> void:
	var error := get_tree().change_scene_to_file(scene_path)
	if error != OK:
		push_error("Falha ao abrir a tela %s: %s" % [scene_path, error_string(error)])
