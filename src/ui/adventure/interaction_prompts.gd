class_name InteractionPrompts
extends HBoxContainer
## Avisos do que cada jogador pode fazer onde está, como "A: Falar com Ana".

const _PROMPT_SCENE := preload("res://src/ui/adventure/interaction_prompt.tscn")
const _MAX_PROMPT_WIDTH := 380.0


## Reserva espaço para que os avisos de todo o grupo caibam lado a lado.
func setup(party: Party) -> void:
	var characters := party.get_characters()
	var gaps := get_theme_constant("separation") * (characters.size() - 1)
	var width := minf(floorf((size.x - gaps) / characters.size()), _MAX_PROMPT_WIDTH)
	for character in characters:
		var prompt: InteractionPrompt = _PROMPT_SCENE.instantiate()
		prompt.custom_minimum_size.x = width
		add_child(prompt)
		prompt.follow(character.interactor)
