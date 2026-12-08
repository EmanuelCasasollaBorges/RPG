class_name Difficulty
## Dificuldades da partida. Mudam quantos inimigos há e como eles escolhem, nunca um dado.

const STORY := "story"
const ADVENTURE := "adventure"
const CHALLENGE := "challenge"

const ALL: Array[String] = [STORY, ADVENTURE, CHALLENGE]
const NAMES: Dictionary[String, String] = {
	STORY: "História", ADVENTURE: "Aventura", CHALLENGE: "Desafio"
}
const DESCRIPTIONS: Dictionary[String, String] = {
	STORY: "Menos inimigos, que atacam quem está mais perto e fogem cedo.",
	ADVENTURE: "Os inimigos que a história pede, cada um com o seu jeito de lutar.",
	CHALLENGE: "Mais inimigos, que se juntam contra o mesmo herói.",
}

## Na História, os inimigos fogem ao menos quando restar esta parte da força deles.
const _STORY_FLEE_AT := 0.5


## Parte da força dos inimigos que, ao restar, põe todos em fuga. `planned` é a que a campanha definiu.
static func get_flee_at(difficulty: String, planned: float) -> float:
	return maxf(planned, _STORY_FLEE_AT) if difficulty == STORY else planned
