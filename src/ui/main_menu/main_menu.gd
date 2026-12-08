class_name MainMenu
extends Control
## Tela inicial: continuar ou começar uma aventura, ver os personagens, ajustar o jogo ou sair.

## Aventura mais recente que dá para abrir, ou `null`.
var _latest: SavedAdventure

@onready var _continue_button: Button = %ContinueButton
@onready var _latest_label: Label = %LatestLabel
@onready var _new_campaign_button: Button = %NewCampaignButton


func _ready() -> void:
	AudioManager.set_screen("menu")
	PlayerRoster.reset()
	CharacterCreation.is_workshop = false
	_continue_button.pressed.connect(_continue)
	_new_campaign_button.pressed.connect(_begin)
	%LoadButton.pressed.connect(SceneRouter.go_to_saves)
	%CharactersButton.pressed.connect(SceneRouter.go_to_characters)
	%SettingsButton.pressed.connect(SceneRouter.go_to_settings)
	%CreditsButton.pressed.connect(SceneRouter.go_to_credits)
	%QuitButton.pressed.connect(get_tree().quit)
	_latest = SaveStore.load_latest()
	_continue_button.visible = _latest != null
	_latest_label.visible = _latest != null
	if _latest != null:
		_latest_label.text = "%s · %s · %s de jogo" % [
			_latest.campaign_name, _latest.place, SaveTexts.get_played(_latest.played)
		]
	# Sem um botão em foco, controle e teclado não conseguem navegar pelo menu.
	MenuSounds.watch(self)
	(_new_campaign_button if _latest == null else _continue_button).grab_focus()


func _continue() -> void:
	var problems := AdventureGate.prepare(_latest)
	if problems.is_empty():
		SceneRouter.go_to_gathering()
	else:
		_latest_label.text = problems[0]
		MenuSounds.say(MenuSounds.REFUSED)


## Com uma só campanha instalada, não há o que escolher.
func _begin() -> void:
	var campaigns := CampaignLibrary.list()
	if campaigns.size() == 1:
		NextAdventure.begin(campaigns[0].directory)
		SceneRouter.go_to_lobby()
	else:
		SceneRouter.go_to_campaigns()
