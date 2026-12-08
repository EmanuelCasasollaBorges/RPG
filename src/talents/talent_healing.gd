class_name TalentHealing
## Curas dos talentos. As mesmas contas valem na luta e fora dela.

const _SECOND_WIND_DIE := 10
const _LIFE_PER_LEVEL := 5


## Recuperar o Fôlego: 1d10 mais o nível de guerreiro. Retorna quanto curaria.
static func roll_second_wind(
	roller: DiceRoller, roll_id: String, sheet: CharacterSheet, player: int, target: Vitality
) -> int:
	return Healing.roll(
		roller, roll_id, "1d%d+%d" % [_SECOND_WIND_DIE, sheet.level], sheet.character_name, player,
		"Recuperar o Fôlego", target
	)


## Quanto Preservar a Vida ainda pode curar em alguém: até a metade do máximo.
static func get_room(vitality: Vitality) -> int:
	if vitality.is_dead:
		return 0
	@warning_ignore("integer_division")
	return maxi(vitality.max_hit_points / 2 - vitality.hit_points, 0)


## Reparte os pontos de Preservar a Vida: um a um, sempre para quem está pior. Retorna a parte de cada
## um.
static func share_life(level: int, patients: Array) -> Array[int]:
	var shares: Array[int] = []
	shares.resize(patients.size())
	for _point in level * _LIFE_PER_LEVEL:
		var worst := -1
		var lowest := INF
		for index in patients.size():
			var patient: Vitality = patients[index]
			if shares[index] < get_room(patient):
				var part := float(patient.hit_points + shares[index]) / patient.max_hit_points
				if part < lowest:
					lowest = part
					worst = index
		if worst < 0:
			break
		shares[worst] += 1
	return shares
