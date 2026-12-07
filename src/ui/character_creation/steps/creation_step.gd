class_name CreationStep
extends VBoxContainer
## Base das etapas de criação. Cada etapa edita uma parte da ficha de um jogador.

## Emitido pelas etapas quando a ficha ou a prévia mudam.
@warning_ignore("unused_signal")
signal changed

var slot: PlayerSlot
var sheet: CharacterSheet


## Recebe o jogador e a ficha em edição. Chamado antes de a etapa entrar na tela.
func setup(player_slot: PlayerSlot, edited_sheet: CharacterSheet) -> void:
	slot = player_slot
	sheet = edited_sheet
	add_theme_constant_override("separation", 3)


func get_title() -> String:
	return ""


func get_advance_text() -> String:
	return "Continuar"


## Ficha mostrada na prévia.
func get_preview() -> CharacterSheet:
	return sheet


## Explica o que impede de avançar, ou retorna vazio se nada impedir.
func get_problem() -> String:
	return ""


## Verdadeiro se o teclado físico deve escrever nesta etapa.
func wants_typing() -> bool:
	return false


func move(_direction: Vector2i) -> void:
	pass


## Trata o botão de confirmar. Retorna `false` para que ele avance a etapa.
func press() -> bool:
	return false


func _add_label(variation: StringName) -> Label:
	var label := Label.new()
	label.theme_type_variation = variation
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(label)
	return label
