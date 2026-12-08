extends TestSuite
## Casas, distâncias, caminhos, visão e cobertura.


func test_distance_counts_diagonals_as_one_step() -> void:
	var origin := Vector2i(5, 5)
	check(BattleGrid.get_distance(origin, Vector2i(6, 6)) == 5, "a diagonal fica ao lado")
	check(BattleGrid.get_distance(origin, Vector2i(8, 6)) == 15, "vale o maior eixo")
	check(BattleGrid.get_distance(origin, origin) == 0, "a mesma casa")
	check(BattleGrid.get_distance(Vector2i(2, 2), Vector2i(4, 2), 2) == 5, "ao lado de um grande")
	check(BattleGrid.get_distance(Vector2i(4, 2), Vector2i(2, 2), 1, 2) == 5, "nos dois sentidos")


func test_reach_respects_budget_and_terrain() -> void:
	var grid := _draw(["........", ".,,.....", "........"])
	var reach := grid.find_reach(Vector2i(0, 1), 15, {})
	check(reach[Vector2i(3, 0)].cost == 15, "três passos contornam a moita")
	check(reach[Vector2i(1, 1)].cost == 10, "terreno difícil custa o dobro")
	check(not reach.has(Vector2i(4, 1)), "não passa do movimento")
	check(BattleGrid.trace_path(reach, Vector2i(3, 0)).size() == 3, "caminho com três passos")
	var crawling := grid.find_reach(Vector2i(0, 1), 15, {}, 1, true)
	check(crawling[Vector2i(0, 0)].cost == 10, "rastejar custa o dobro")
	check(crawling[Vector2i(1, 1)].cost == 15, "rastejar na moita custa o triplo")


func test_diagonal_does_not_cut_corners() -> void:
	var grid := _draw(["...", ".#.", "..."])
	var reach := grid.find_reach(Vector2i(0, 1), 10, {})
	check(not reach.has(Vector2i(2, 1)), "dar a volta na pedra custa mais que 10 pés")
	check(reach[Vector2i(1, 0)].cost == 10, "a quina obriga a um passo a mais")


func test_occupied_cells_can_be_crossed_only_by_friends() -> void:
	var grid := _draw(["....."])
	var occupied: Dictionary[Vector2i, bool] = {Vector2i(1, 0): true}
	var reach := grid.find_reach(Vector2i(0, 0), 30, occupied)
	check(not reach[Vector2i(1, 0)].can_stop, "não se para na casa de um aliado")
	check(reach[Vector2i(2, 0)].cost == 15, "a casa de outro é terreno difícil")
	occupied[Vector2i(1, 0)] = false
	reach = grid.find_reach(Vector2i(0, 0), 30, occupied)
	check(reach.size() == 1, "um inimigo fecha o corredor")


func test_large_creature_needs_a_wide_path() -> void:
	var grid := _draw(["......", "......", "##.###", "......", "......"])
	var small := grid.find_reach(Vector2i(0, 0), 60, {})
	var large := grid.find_reach(Vector2i(0, 0), 60, {}, 2)
	check(small.has(Vector2i(0, 4)), "quem ocupa uma casa passa pela fresta")
	check(not large.has(Vector2i(0, 3)), "quem ocupa quatro não passa")
	check(large.has(Vector2i(4, 0)) and not large.has(Vector2i(5, 0)), "cabe só dentro da arena")


func test_cover_depends_on_the_obstacle() -> void:
	var from := Vector2i(0, 1)
	var to := Vector2i(4, 1)
	for pair: Array in [
		["#", BattleGrid.Cover.TOTAL], ["T", BattleGrid.Cover.THREE_QUARTERS],
		["o", BattleGrid.Cover.HALF], ["~", BattleGrid.Cover.NONE], [".", BattleGrid.Cover.NONE],
	]:
		var grid := _draw([".....", "...%s." % pair[0], "....."])
		check(grid.get_cover(from, to) == pair[1], "cobertura atrás de '%s'" % pair[0])


func test_sight_is_the_same_both_ways() -> void:
	var grid := _draw([
		"..........", "..#...T...", "....##....", ".o........", "......#...", "..........",
	])
	for from: Vector2i in [Vector2i(0, 0), Vector2i(3, 3), Vector2i(9, 5), Vector2i(5, 1)]:
		for y in grid.area.size.y:
			for x in grid.area.size.x:
				var to := Vector2i(x, y)
				if grid.is_blocked(to):
					continue
				var goes := grid.get_cover(from, to) == BattleGrid.Cover.TOTAL
				var comes := grid.get_cover(to, from) == BattleGrid.Cover.TOTAL
				if goes != comes:
					check(false, "%s vê %s, mas não o contrário" % [from, to])
	check(grid.get_cover(Vector2i(0, 5), Vector2i(1, 5)) == BattleGrid.Cover.NONE, "vizinhos")


func test_corner_can_be_peeked() -> void:
	var grid := _draw([".....", "..#..", "....."])
	check(
		grid.get_cover(Vector2i(2, 0), Vector2i(3, 2)) < BattleGrid.Cover.TOTAL,
		"de trás da quina ainda se vê um pouco"
	)
	check(
		grid.get_cover(Vector2i(2, 0), Vector2i(2, 2)) == BattleGrid.Cover.TOTAL,
		"com a parede no meio, não"
	)


func test_edges_are_the_way_out() -> void:
	var grid := _draw(["....", "....", "....", "...."])
	check(grid.is_edge(Vector2i(0, 2)) and grid.is_edge(Vector2i(3, 1)), "casas da borda")
	check(not grid.is_edge(Vector2i(1, 2)), "casa do meio")
	check(not grid.is_edge(Vector2i(1, 1), 2) and grid.is_edge(Vector2i(2, 1), 2), "criatura grande")


func _draw(drawing: Array[String]) -> BattleGrid:
	return BattleFixture.new(drawing).battle.grid
