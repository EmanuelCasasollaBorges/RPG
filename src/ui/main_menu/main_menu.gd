class_name MainMenu
extends Control
## Tela inicial: começar uma campanha, ajustar a tela, ler os créditos ou sair do jogo.

@onready var _new_campaign_button: Button = %NewCampaignButton
@onready var _quit_button: Button = %QuitButton


func _ready() -> void:
	PlayerRoster.reset()
	_new_campaign_button.pressed.connect(SceneRouter.go_to_lobby)
	%CreditsButton.pressed.connect(SceneRouter.go_to_credits)
	_quit_button.pressed.connect(get_tree().quit)
	# Sem um botão em foco, controle e teclado não conseguem navegar pelo menu.
	_new_campaign_button.grab_focus()
