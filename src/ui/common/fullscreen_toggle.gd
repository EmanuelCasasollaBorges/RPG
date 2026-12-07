class_name FullscreenToggle
extends Button
## Botão que liga e desliga a tela cheia e mostra o estado atual.


func _ready() -> void:
	pressed.connect(_on_pressed)
	# A janela também pode mudar por fora do jogo, pelos botões do sistema.
	get_window().size_changed.connect(_refresh)
	_refresh()


func _on_pressed() -> void:
	DisplaySettings.set_fullscreen(not DisplaySettings.is_fullscreen())
	_refresh()


func _refresh() -> void:
	text = "Tela cheia: %s" % ("ligada" if DisplaySettings.is_fullscreen() else "desligada")
