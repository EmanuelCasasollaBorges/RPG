class_name BattleSetup
## Monta uma luta a partir de um encontro da campanha, do grupo e do lugar.


## `heroes` são as posições de cada um no mapa, pela vaga. `attempt` distingue as tentativas: cada
## uma tem dados novos.
static func create(
	encounter: Dictionary, story: Story, map: GameMap, heroes: Dictionary[int, Vector2],
	bodies: EncounterBodies, attempt: int
) -> Battle:
	var points: Array[Vector2] = []
	points.assign(heroes.values())
	for body in bodies.bodies:
		points.append(body.global_position)
	var battle := Battle.new(
		"%s/%d" % [encounter.id, attempt], BattleGround.create(map, points), story.dice
	)
	battle.can_retreat = encounter.retreat
	battle.is_ambush = encounter.ambush
	battle.flee_at = Difficulty.get_flee_at(story.difficulty, encounter.flee_at / 100.0)
	if encounter.goal != null:
		battle.target_group = encounter.goal.get("defeat", "")
		battle.rounds_to_survive = encounter.goal.get("survive", 0)
	for object: Dictionary in encounter.objects:
		battle.features.append(_create_feature(object, story, map))

	_add_enemies(battle, encounter, story, map, bodies)
	for player in heroes:
		var hero := story.get_hero(player)
		var combatant := Combatant.from_hero(
			player, hero.sheet, hero.vitality, hero.pack, hero.magic, hero.talent_uses
		)
		combatant.cell = battle.find_free_cell(BattleGround.to_cell(heroes[player]), combatant)
		battle.add(combatant)
	return battle


static func _add_enemies(
	battle: Battle, encounter: Dictionary, story: Story, map: GameMap, bodies: EncounterBodies
) -> void:
	var planned := EncounterPlan.list_enemies(encounter, story.heroes.size(), story.difficulty)
	var totals: Dictionary[String, int] = {}
	for enemy in planned:
		totals[enemy.creature] = totals.get(enemy.creature, 0) + 1
	var numbers: Dictionary[String, int] = {}
	var conditions: Array = encounter.surprised_if
	var is_surprised := not conditions.is_empty() and story.is_met(conditions)
	var place := 0
	for enemy in planned:
		numbers[enemy.creature] = numbers.get(enemy.creature, 0) + 1
		var own_name: String = enemy.name
		if own_name.is_empty() and totals[enemy.creature] == 1:
			own_name = CreatureCatalog.find(enemy.creature).name
		var combatant := Combatant.from_creature(
			enemy.creature, numbers[enemy.creature], enemy.behavior, own_name
		)
		combatant.group = enemy.group
		if enemy.round > 1:
			combatant.cell = BattleGround.to_cell(map.get_spot_position(enemy.spot))
			battle.add_reinforcement(enemy.round, combatant)
			continue
		var corner := bodies.bodies[place].global_position - (
			Vector2.ONE * (combatant.size - 1) * BattleGround.CELL_SIZE / 2.0
		)
		combatant.cell = BattleGround.to_cell(corner)
		combatant.is_surprised = is_surprised
		battle.add(combatant)
		place += 1


static func _create_feature(object: Dictionary, story: Story, map: GameMap) -> Dictionary:
	var definition := story.campaign.find_object(object.object)
	return {
		"id": object.object,
		"name": object.action,
		"cell": BattleGround.to_cell(map.get_spot_position(definition.spot)),
		"uses": object.uses,
		"effect": {
			"damage": object.damage, "type": object.type, "save": object.save,
			"difficulty": object.difficulty, "radius": object.radius, "condition": object.condition,
		},
	}
