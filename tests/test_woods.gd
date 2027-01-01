extends "res://tests/test_colony.gd"
## Where people choose their own work, lumber camps share the woods, and whoever is free cuts the closest tree to their camp.

const Claims := preload("res://scripts/sim/claims.gd")
const Choosing := preload("res://scripts/sim/choosing.gd")
const Place := preload("res://scripts/sim/place.gd")
const Tasks := preload("res://scripts/sim/tasks.gd")
const Winter := preload("res://scripts/sim/winter.gd")


func _runs(method_name: String) -> bool:
	return method_name.begins_with("test_woods_")


func _two_camps() -> Colony:
	var place := Place.survival(42)
	place.picks_work = true
	var sim := Colony.new()
	sim.setup(42, place)
	sim.needs_off = true
	sim.apply_command({"type": "dev_reveal"})
	var spots: Array[Vector2i] = []
	for cell in Tasks.cells_around(sim, Rect2i(sim.map.landing + sim.map.inland() * 14, Vector2i.ONE), 4000):
		if spots.is_empty() or WorldMap.distance(spots[0], cell) >= 4.0:
			spots.append(cell)
		if spots.size() == 2:
			break
	for spot in spots:
		var camp := Building.new()
		camp.id = 500 + sim.buildings.size()
		camp.kind = Defs.LUMBER_CAMP
		camp.cell = spot
		camp.done = true
		sim.buildings.append(camp)
	for kind in [Defs.BUNKHOUSE, Defs.COOK_FIRE]:  # Or nobody would come for a second shift.
		for cell in Tasks.cells_around(sim, sim.buildings[1].rect(), 400):
			if sim.buildings[-1].kind != kind and Construction.placement_problem(sim, kind, cell) == "":
				var near := Building.new()
				near.id = 500 + sim.buildings.size()
				near.kind = kind
				near.cell = cell
				near.done = true
				sim.buildings.append(near)
	return sim


func test_woods_shared() -> void:
	var sim := _two_camps()
	var first := sim.buildings[1]
	var second := sim.buildings[2]
	check(Woodcutting.has_trees(sim, first) and Woodcutting.has_trees(sim, second), "no trees to test with")
	for i in 12:
		sim.settlers[i].site = first.id if i < 6 else second.id
	var shared := Woodcutting.next_trees(sim, first, 12).filter(func(cell: Vector2i) -> bool: return Woodcutting.next_trees(sim, second, 12).has(cell))
	check(not shared.is_empty(), "they have none in common")

	# Each of them takes the closest to their own camp that nobody has taken, whichever camp the others are of.
	var taken: Dictionary[Vector2i, bool] = {}
	for i in 12:
		var one := sim.settlers[(i * 7) % 12]
		var camp := first if one.site == first.id else second
		var closest := Woodcutting.next_trees(sim, camp, 40).filter(func(cell: Vector2i) -> bool: return not taken.has(cell))
		check(Woodcutting.find_camp_work(sim, one, Claims.of(sim), camp), "nothing to do")
		check_eq(one.target, closest[0], "the tree that number %d takes" % i)
		taken[one.target] = true
	check(sim.map.marked.is_empty(), "a camp still has trees of its own")

	sim.buildings[0].stock[B.Good.TIMBER] = 0  # Nobody fells any with plenty to spare.
	for i in 30 * B.TICKS_PER_DAY:
		sim.tick()
	check(sim.trees_felled >= 10, "only %d were felled" % sim.trees_felled)
	check(sim.map.cuts.size() <= 36, "%d trees stand half cut" % sim.map.cuts.size())  # Some 24 people work there.
	var last := WorldMap.distance(first.cell, Woodcutting.next_trees(sim, first, 1)[0])
	print("  felled ", sim.trees_felled, ", half cut ", sim.map.cuts.size(), ", closest now ", last)
	check(sim.map.marked.is_empty(), "camps have taken some for themselves")
	var loaded := Colony.new()
	loaded.from_dict(JSON.parse_string(sim.to_json()))
	for i in B.TICKS_PER_DAY:
		sim.tick()
		loaded.tick()
	check_eq(loaded.to_json() == sim.to_json(), true, "it goes on the same after loading")


func test_woods_run_out() -> void:
	var sim := _two_camps()
	var camp := sim.buildings[2]
	sim.settlers[0].site = camp.id
	check(not Woodcutting.needs_trees(sim, camp), "it asks for trees with woods all round")
	sim.map.trees.clear()
	check(Woodcutting.needs_trees(sim, camp) and Woodcutting.trees_off(sim, camp) == 0.0, "it doesn't say that they are gone")


## What lies across a creek is as far off as the way round it.
func test_woods_across_a_creek() -> void:
	var sim := _two_camps()
	var camp := sim.buildings[1]
	var near := Woodcutting.next_trees(sim, camp, 1000)
	check(near.size() > 20, "only %d trees to test with" % near.size())
	var walks := sim.map.walks(camp.rect(), B.CAMP_REACH)
	var gaps := near.map(func(cell: Vector2i) -> float: return walks[cell])
	check(gaps[0] <= gaps[-1] and gaps[-1] <= B.CAMP_REACH, "not the closest first")
	# A creek right down one side, with a way over it far off.
	var creek: Array[Vector2i] = []
	for along in range(-34, 35):
		for wide in 2:
			var cell := camp.cell + sim.map.inland() * (4 + wide) + sim.map.leftward() * along
			if sim.map.in_bounds(cell):
				creek.append(cell)
	sim.map.set_solid(creek, true)
	var beyond := func(cell: Vector2i) -> bool: return Vector2(cell - camp.cell).dot(Vector2(sim.map.inland())) > 5
	check(near.any(beyond), "there were none over there")
	var left := Woodcutting.next_trees(sim, camp, 1000)
	check(not left.is_empty() and not left.any(beyond), "they would walk round it")
	for cell in near.filter(beyond):  # Nor do they go for lumber that lies there.
		sim.piles[Vector3i(cell.x, cell.y, B.Good.TIMBER)] = 1
	sim.settlers[0].site = camp.id
	check(Woodcutting.find_camp_work(sim, sim.settlers[0], Claims.of(sim), camp), "nothing to do")
	check(not beyond.call(sim.settlers[0].target), "they set off for what lies across it")
	sim.map.set_solid(creek, false)
	check(Woodcutting.next_trees(sim, camp, 1000).any(beyond), "nor once the creek is gone")


## The more homes there are, the more wood is laid in for them before the winter.
func test_woods_for_the_winter() -> void:
	var sim := _two_camps()
	sim.tick_count = 60 * B.TICKS_PER_DAY  # In July.
	var with_none := Choosing.plenty_of_lumber(sim)
	for i in 3:
		var home := Building.new()
		home.id = 700 + i
		home.kind = Defs.BUNKHOUSE
		home.done = true
		sim.buildings.append(home)
		sim.settlers[i].home = home.id
	var more := Choosing.plenty_of_lumber(sim) - with_none
	print("  each bunkhouse adds ", more / 3)
	check(more / 3 >= 90 and more / 3 <= 170, "%d loads for three bunkhouses" % more)
	sim.tick_count = 340 * B.TICKS_PER_DAY  # In April.
	check(Choosing.plenty_of_lumber(sim) < with_none, "as much in spring")
	check_eq(Choosing.most_places(sim.buildings.filter(func(each: Building) -> bool: return each.kind == Defs.LUMBER_CAMP)[0]), 12, "places at a lumber camp")
