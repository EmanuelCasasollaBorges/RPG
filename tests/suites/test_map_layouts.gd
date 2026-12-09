extends TestSuite
## Mapas que vêm na pasta da campanha, como texto: leitura, conferência e montagem.

const _OUTDOOR := {
	"style": "outdoor",
	"rows": [
		"TTTTTTTTTTTT",
		"T....~~....T",
		"T.,,,==,,..T",
		"T....~~..^^T",
		"T.o..~~..^^T",
		"T....~~....T",
		"TTTTTTTTTTTT",
	],
	"entries": {"west": {"at": [2, 2]}, "east": {"at": [9, 2], "spread": "row"}},
	"spots": {"bridge": [5, 2], "corner": [3, 4]},
	"props": [{"prop": "house", "at": [8, 5]}, {"prop": "barrel", "at": [3, 5], "offset": [4, -2]}],
	"scatter": {"density": 30, "seed": 7},
	"sounds": [{"sound": "river", "at": [5, 4]}],
}
const _CAVE := {
	"style": "cave",
	"rows": [
		"##########",
		"#........#",
		"#..o..,,.#",
		"#....~~..#",
		"####..####",
		"   #..#   ",
		"   ####   ",
	],
	"entries": {"mouth": {"at": [4, 5]}},
	"spots": {"pool": [3, 3]},
}
const _HALL := {
	"style": "interior",
	"walls": "stone",
	"rows": [
		"##########",
		"##########",
		"##########",
		"#........#",
		"#..::::..#",
		"#..::::..#",
		"#........#",
		"##########",
	],
	"entries": {"door": {"at": [5, 6]}},
	"spots": {"altar": [5, 4]},
	"props": [{"prop": "table", "at": [2, 4]}, {"prop": "rug_red", "at": [5, 5]}],
}


func _exit_tree() -> void:
	NextAdventure.campaign_directory = "res://campaigns/missing_villager"
	CampaignFixture.clear()


## A campanha de teste com três mapas da pasta dela no lugar da vila.
func _use_layouts(files: Dictionary) -> void:
	files["layouts/field.json"] = _OUTDOOR.duplicate(true)
	files["layouts/cave.json"] = _CAVE.duplicate(true)
	files["layouts/hall.json"] = _HALL.duplicate(true)
	files["maps/village.json"].erase("scene")
	files["maps/village.json"]["layout"] = "layouts/field.json"
	files["maps/village.json"].entities = [
		{"kind": "npc", "spot": "corner", "npc": "ana"},
		{
			"kind": "chest", "spot": "bridge", "id": "box", "name": "Baú",
			"pages": ["Uma chave."], "effects": [{"set_flag": "has_key"}],
		},
		{
			"kind": "door", "spot": "corner", "id": "gate", "name": "Portão",
			"to": {"map": "cave", "entry": "mouth"},
			"locked": {"if": [{"flag": "has_key", "is": false}], "text": "Trancado."},
		},
	]
	files["campaign.json"].start = {"map": "village", "entry": "west"}
	files["maps/cave.json"] = {
		"id": "cave", "name": "Gruta", "layout": "layouts/cave.json", "setting": "cave",
		"entities": [{
			"kind": "exit", "spot": "pool", "id": "cave_exit", "name": "Saída",
			"to": {"map": "hall", "entry": "door"},
		}],
	}
	files["maps/hall.json"] = {"id": "hall", "name": "Salão", "layout": "layouts/hall.json", "setting": "castle"}
	for path: String in files:
		if path.begins_with("encounters/") or path.begins_with("narrations/") or path.begins_with("camps/"):
			files[path] = null


func _load(change := Callable()) -> CampaignLoader:
	var files := CampaignFixture.create_files()
	_use_layouts(files)
	if change.is_valid():
		change.call(files)
	CampaignFixture.save(files)
	var loader := CampaignLoader.new()
	loader.load_from(CampaignFixture.DIRECTORY)
	return loader


func _problems_of(change: Callable) -> String:
	var loader := _load(change)
	expected_error_count += 0
	return "\n".join(loader.problems)


func test_a_campaign_can_bring_its_own_maps() -> void:
	var loader := _load()
	check(loader.problems.is_empty(), "abre: %s" % "\n".join(loader.problems))
	var campaign := CampaignLoader.new().load_from(CampaignFixture.DIRECTORY)
	check(campaign.get_layout("village") != null, "o mapa vem da pasta")
	check(campaign.get_layout("hall").style == "interior", "o interior também")
	check(campaign.list_map_nodes("village").has("./Entries/east"), "as entradas viram nós")
	check(campaign.list_map_nodes("cave").has("./Spots/pool"), "os pontos também")


func test_mistakes_in_a_layout_are_refused() -> void:
	var cases := {
		"tem 11 casas": func(files: Dictionary) -> void: files["layouts/field.json"].rows[1] = "T....~~...T",
		"a letra 'Z'": func(files: Dictionary) -> void: files["layouts/field.json"].rows[2] = "T.,,,==,,.ZT",
		"onde não se anda": func(files: Dictionary) -> void: files["layouts/field.json"].entries.west.at = [5, 1],
		"objeto de cenário 'castelo'": func(files: Dictionary) -> void:
			files["layouts/field.json"].props.append({"prop": "castelo", "at": [1, 1]}),
		"fora do mapa": func(files: Dictionary) -> void: files["layouts/cave.json"].spots.far = [30, 2],
		"só vale ao ar livre": func(files: Dictionary) -> void: files["layouts/cave.json"].mist = true,
		"e só um deles": func(files: Dictionary) -> void: files["maps/hall.json"].scene = "tavern",
		"layouts/hall.json": func(files: Dictionary) -> void: files["layouts/hall.json"] = null,
		"não tem o ponto 'moon'": func(files: Dictionary) -> void:
			files["maps/cave.json"].entities[0].spot = "moon",
		"dentro da pasta": func(files: Dictionary) -> void: files["maps/hall.json"].layout = "../hall.json",
	}
	for expected: String in cases:
		var problems := _problems_of(cases[expected])
		check(problems.contains(expected), "recusa '%s': %s" % [expected, problems])


func test_outdoor_layout_builds_a_map_like_the_scenes() -> void:
	var campaign := CampaignLoader.new().load_from(_save())
	var map := MapBuilder.create_map(campaign, "village")
	add_child(map)
	await wait_physics(2)
	check(map.get_bounds() == Rect2(0, 0, 12 * 64, 7 * 64), "o tamanho vem da grade: %s" % map.get_bounds())
	check(map.get_entry_positions("east").size() == 4, "quatro lugares em cada entrada")
	var row := map.get_entry_positions("east")
	check(is_equal_approx(row[0].y, row[3].y) and row[0].x < row[3].x, "em fila")
	check(map.get_spot_position("bridge") == Vector2(5.5, 2.5) * 64, "o ponto fica no meio da casa")
	check(map.get_surface(_at(3, 2)) == "earth", "a trilha é de terra")
	check(map.get_surface(_at(1, 1)) == "grass", "a grama é grama")
	check(map.get_surface(_at(5, 2)) == "wood", "a ponte é de madeira")
	check(not map.has_ground(_at(5, 1)), "a água não tem chão")
	check(_is_solid(map, _at(5, 4)), "a água bloqueia")
	check(not _is_solid(map, _at(5, 2)), "a ponte deixa passar")
	check(_is_solid(map, _at(10, 4)), "o penhasco bloqueia")
	check(_is_solid(map, _at(-1, 3) + Vector2(32, 0)), "ninguém sai pela borda")
	check(map.get_node("Props").get_child_count() >= 32, "as árvores viram objetos com corpo")
	check(map.get_node("Plants").get_child_count() > 0, "nasce mato na grama")
	check(map.get_node("Sounds").get_child_count() == 1, "o rio soa")
	check(not map.is_dark() or map.get_node("Light").is_outdoors(), "a luz segue a hora")
	var again := MapBuilder.create_map(campaign, "village")
	check(
		again.get_node("Plants").get_child_count() == map.get_node("Plants").get_child_count(),
		"a mesma grade gera o mesmo mapa"
	)
	again.free()
	map.free()


func test_cave_and_interior_layouts() -> void:
	var campaign := CampaignLoader.new().load_from(_save())
	var cave := MapBuilder.create_map(campaign, "cave")
	add_child(cave)
	await wait_physics(2)
	check(cave.is_dark(), "a caverna é escura")
	check(cave.get_surface(_at(2, 1)) == "stone", "o chão é de pedra")
	check(cave.get_surface(_at(6, 2)) == "earth", "o cascalho é terra")
	check(_is_solid(cave, _at(0, 2)), "a parede bloqueia")
	check(_is_solid(cave, _at(5, 3)), "o poço bloqueia")
	check(cave.get_node("Walls").get_used_cells().size() > 20, "as paredes têm desenho")
	cave.free()

	var hall := MapBuilder.create_map(campaign, "hall")
	add_child(hall)
	await wait_physics(2)
	var tile := 32.0
	check(not hall.is_dark(), "um salão comum tem luz própria")
	check(hall.get_surface(Vector2(4.5, 4.5) * tile) == "stone", "o piso de pedra")
	check(hall.get_surface(Vector2(1.5, 3.5) * tile) == "wood", "o de madeira")
	check(_is_solid(hall, Vector2(5.5, 1.5) * tile), "a parede bloqueia")
	check(not _is_solid(hall, Vector2(5.5, 3.5) * tile), "o chão logo abaixo dela, não")
	check(hall.get_node("Ground/Walls").get_used_cells().size() == 24, "três fileiras de parede")
	check(hall.get_node("Decor").get_child_count() == 1, "o tapete fica por baixo de quem passa")
	hall.free()


func test_a_battle_reads_a_layout_map() -> void:
	var campaign := CampaignLoader.new().load_from(_save())
	var map := MapBuilder.create_map(campaign, "village")
	add_child(map)
	await wait_physics(2)
	var grid := BattleGround.create(map, [map.get_entry_positions("west")[0]])
	check(grid.is_blocked(BattleGround.to_cell(_at(5, 4))), "a água vira casa bloqueada")
	check(not grid.is_blocked(BattleGround.to_cell(_at(5, 2))), "a ponte é livre")
	map.free()


func test_the_group_travels_between_layout_maps() -> void:
	var world := await open_fixture([0, 1], _use_layouts)
	check(world != null, "a aventura abre")
	var story: Story = world.get_node("Story")
	check(story.current_map == "village", "começa no mapa da pasta")
	story.apply([{"set_flag": "has_key"}, {"travel": {"map": "cave", "entry": "mouth"}}])
	for _frame in 240:
		if story.current_map == "cave" and not world.get("_is_travelling"):
			break
		await wait_frames(1)
	check(story.current_map == "cave", "viaja para a gruta")
	check(world.get_node("Map").is_dark(), "e a gruta é escura")


func _save() -> String:
	var files := CampaignFixture.create_files()
	_use_layouts(files)
	CampaignFixture.save(files)
	return CampaignFixture.DIRECTORY


func _at(x: float, y: float) -> Vector2:
	return (Vector2(x, y) + Vector2(0.5, 0.5)) * 64


func _is_solid(map: GameMap, point: Vector2) -> bool:
	var query := PhysicsPointQueryParameters2D.new()
	query.position = point
	query.collision_mask = 1
	return not map.get_world_2d().direct_space_state.intersect_point(query).is_empty()
