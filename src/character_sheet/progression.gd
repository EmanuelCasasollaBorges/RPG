class_name Progression
## Níveis, experiência e bônus de proficiência. Ninguém sobe de nível sozinho: isto é só a tabela.

const MAX_LEVEL := 20

## Experiência total para alcançar cada nível, a partir do 1.
const _EXPERIENCE: Array[int] = [
	0, 300, 900, 2_700, 6_500, 14_000, 23_000, 34_000, 48_000, 64_000, 85_000, 100_000, 120_000,
	140_000, 165_000, 195_000, 225_000, 265_000, 305_000, 355_000,
]


static func is_valid_level(level: int) -> bool:
	return level >= 1 and level <= MAX_LEVEL


static func get_experience_for(level: int) -> int:
	return _EXPERIENCE[level - 1]


## Maior nível que a experiência permite.
static func get_level_for(experience: int) -> int:
	var level := 1
	while level < MAX_LEVEL and experience >= get_experience_for(level + 1):
		level += 1
	return level


## De +2, no nível 1, a +6, no 17.
static func get_proficiency_bonus(level: int) -> int:
	return 2 + floori((level - 1) / 4.0)
