extends TestSuite
## O dado na tela: a forma de cada um e o número em que ele para.


func test_shapes_have_one_face_per_number() -> void:
	for sides: int in [4, 6, 8, 10, 12, 20]:
		var shape := DieShape.get_for(sides)
		var numbers := shape.faces.map(func(face: DieShape.Face) -> int: return face.number)
		numbers.sort()
		check(numbers == range(1, sides + 1), "d%d: %s" % [sides, numbers])
		var corners := shape.faces.map(
			func(face: DieShape.Face) -> int: return face.corners.size()
		)
		var expected: int = {4: 3, 6: 4, 8: 3, 10: 4, 12: 5, 20: 3}[sides]
		check(corners.all(func(count: int) -> bool: return count == expected), "d%d" % sides)
		for face in shape.faces:
			var opposite := shape.find_face(sides + 1 - face.number)
			if sides != 4 and not opposite.normal.is_equal_approx(-face.normal):
				check(false, "d%d: faces opostas somam %d" % [sides, sides + 1])


func test_die_stops_on_the_given_number() -> void:
	var die := DieView.new()
	add_child(die)
	for sides: int in [4, 6, 8, 10, 12, 20]:
		die.show_die(sides, Color.RED)
		for value in range(1, sides + 1):
			die.roll_to(value)
			die.skip()
			await die.landed
			check(_find_front(die) == value, "d%d: para no %d" % [sides, value])
	die.show_die(100, Color.RED)
	die.show_value(73)
	var face := DieShape.get_for(100).find_face(73)
	var number := die._numbers[DieShape.get_for(100).faces.find(face)]
	check(number.text == "73" and number.visible, "o d100 escreve o número")
	die.queue_free()


func test_roll_takes_time_and_turns() -> void:
	var die := DieView.new()
	add_child(die)
	die.show_die(20, Color.RED)
	die.roll_to(7)
	var seen: Dictionary[int, bool] = {}
	var frames := 0
	while die._is_rolling and frames < 200:
		seen[_find_front(die)] = true
		frames += 1
		await wait_frames(1)
	check(absf(frames / 60.0 - DieView.ROLL_TIME) < 0.1, "dura %.2f s" % (frames / 60.0))
	check(seen.size() > 5, "passa por %d faces" % seen.size())
	check(_find_front(die) == 7, "e para no 7")
	die.queue_free()


## Número da face mais voltada para quem vê.
func _find_front(die: DieView) -> int:
	var front: DieShape.Face
	for face in DieShape.get_for(die._sides).faces:
		if front == null or _get_facing(die, face) > _get_facing(die, front):
			front = face
	return front.number


func _get_facing(die: DieView, face: DieShape.Face) -> float:
	return (die._body.basis * face.normal).z
