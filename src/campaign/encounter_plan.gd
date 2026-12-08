class_name EncounterPlan
## Quem aparece em um encontro, conforme o tamanho do grupo e a dificuldade.


## Um dicionário por inimigo, com `creature`, `name`, `spot`, `npc`, `behavior`, `group` e `round`.
## Os que chegam em rodadas seguintes também estão na lista.
static func list_enemies(
	encounter: Dictionary, heroes: int, difficulty: String
) -> Array[Dictionary]:
	var enemies: Array[Dictionary] = []
	for enemy: Dictionary in encounter.enemies:
		for _number in _get_count(enemy, heroes, difficulty):
			enemies.append({
				"creature": enemy.creature,
				"name": enemy.name,
				"spot": encounter.spot if enemy.spot.is_empty() else enemy.spot,
				"npc": enemy.npc,
				"behavior": enemy.behavior,
				"group": enemy.group,
				"round": enemy.round,
			})
	return enemies


## Experiência de superar o encontro, lutando ou não.
static func get_experience(encounter: Dictionary, heroes: int, difficulty: String) -> int:
	var total := 0
	for enemy in list_enemies(encounter, heroes, difficulty):
		total += CreatureCatalog.find(enemy.creature).experience
	return total


static func _get_count(enemy: Dictionary, heroes: int, difficulty: String) -> int:
	var amounts: Array = enemy.count
	match difficulty:
		Difficulty.STORY when enemy.story != null:
			amounts = enemy.story
		Difficulty.CHALLENGE when enemy.challenge != null:
			amounts = enemy.challenge
	return amounts[clampi(heroes, 1, amounts.size()) - 1]
