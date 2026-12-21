extends "res://tests/test_colony.gd"
## Rivers: how they run, fords, fresh water, fish and going up one. Shares the helpers of
## the other colony tests, but only runs its own.

const Expedition := preload("res://scripts/sim/expedition.gd")
const Exploring := preload("res://scripts/sim/exploring.gd")
const Place := preload("res://scripts/sim/place.gd")
const Water := preload("res://scripts/sim/water.gd")


func _runs(method_name: String) -> bool:
	return method_name.begins_with("test_river_")


func _landed(seed_value: int, sea := "east") -> Colony:
	var sim := Colony.new()
	sim.setup(seed_value, Place.by_the_sea(sea))
	return sim


func test_river_runs_to_the_sea() -> void:
	for sea: String in ["east", "north", "east,south", "north,south", "south,west,north,east"]:
		for seed_value in 4:
			var map := _landed(seed_value, sea).map
			var where := "%s %d" % [sea, seed_value]
			if map.course.is_empty():
				check(sea.contains(","), "%s: no river" % where)
				continue
			check(map.course.size() > 25, "%s: a river %d cells long" % [where, map.course.size()])
			# Water all the way, from the sea up, and salt before it is fresh.
			var was_fresh := false
			var fords := 0
			var was_ford := false
			for i in map.course.size():
				var cell := map.course[i]
				if not map.is_water(cell):
					check(false, "%s: dry land in the middle of it at %s" % [where, cell])
				if map.river.has(cell):
					check(map.river[cell] or not was_fresh, "%s: salt again above fresh water" % where)
					was_fresh = map.river[cell]
				var is_ford := map.terrain_at(cell) == WorldMap.Terrain.FORD
				fords += int(is_ford and not was_ford)
				was_ford = is_ford
			check(fords >= 1, "%s: nowhere to cross" % where)
			check(sea != "east" or (was_fresh and fords >= 3), "%s: fresh %s, %d fords" % [where, was_fresh, fords])
			for cell in map.river:
				if map.step_at(cell) != 0 or map.slope_at(cell) != 0:
					check(false, "%s: the river runs uphill at %s" % [where, cell])
					break
			# It keeps off the landing place, and cuts nothing off.
			for cell in map.river:
				if WorldMap.distance(cell, map.landing) < 14.0:
					check(false, "%s: the river is at the landing place" % where)
					break
			for cell in WorldMap.cells_in(WorldMap.WHOLE):
				if map.is_walkable(cell) and not map.reachable(map.start, cell):
					check(false, "%s: no way to %s" % [where, cell])
					break


func test_river_can_be_left_out() -> void:
	var place := Place.new()
	place.has_river = false
	var sim := Colony.new()
	sim.setup(1, place)
	check(sim.map.river.is_empty() and sim.map.course.is_empty(), "there is a river")
	check(Exploring.has_explored(sim, Expedition.Goal.RIVER), "it can be explored")


func test_river_is_crossed_at_fords() -> void:
	var sim := _landed(1)
	var map := sim.map
	var across := Colony.NOWHERE
	var way := map.leftward() * (1 if map.is_left(map.course[10]) else -1)
	for far in range(14, 40):  # The far bank, a little way in from the mouth.
		var cell := map.course[10] + way * far
		if across == Colony.NOWHERE and map.is_walkable(cell):
			across = cell
	var path := map.find_path(map.start, across)
	var waded := path.filter(func(cell: Vector2i) -> bool: return map.is_water(cell))
	check(not waded.is_empty(), "they got to %s with dry feet" % across)
	check(waded.all(func(cell: Vector2i) -> bool: return map.terrain_at(cell) == WorldMap.Terrain.FORD), "they swam")
	check(map.move_cost(waded[0]) > B.COST_MARSH, "wading is as quick as walking")
	for cell: Vector2i in waded:
		check(Construction.placement_problem(sim, Defs.COOK_FIRE, cell, true) != "", "a cook fire in a ford")


func test_river_water() -> void:
	var sim := _colony(1)
	var fresh := Colony.NOWHERE
	var salt := Colony.NOWHERE
	for i in sim.map.course.size():
		for reach in range(2, 9):
			for way: Vector2i in WorldMap.ORTHOGONAL:
				var cell := sim.map.course[i] + way * reach
				if sim.map.in_bounds(cell) and Construction.placement_problem(sim, Defs.COOK_FIRE, cell) == "":
					if sim.map.river.get(sim.map.course[i], false):
						fresh = cell if fresh == Colony.NOWHERE and i > B.TIDE_REACHES + 12 else fresh
					elif i > 5 and salt == Colony.NOWHERE:
						salt = cell
	check(fresh != Colony.NOWHERE and salt != Colony.NOWHERE, "nowhere to cook by the river")
	for spot: Vector2i in [fresh, salt]:
		var fire := _place(sim, spot, Defs.COOK_FIRE)
		var source := Water.water_for(sim, fire)
		check_eq(source["is_river"], spot == fresh, "where the water comes from by %s" % spot)
		check_eq(source["water"], B.Water.SWEET if spot == fresh else Water.shore_water(sim), "how good it is")
		check(sim.map.is_walkable(source["cell"]), "nobody can stand there")
		check_eq(Water.water_at(sim, source["cell"]), source["water"], "what they find there")
	# But nobody walks for ever with a bucket, however bad the shore is.
	var home := _place(sim, sim.map.landing - Vector2i(6, 0), Defs.COOK_FIRE)
	sim.tick_count = 75 * B.TICKS_PER_DAY
	check_eq(Water.shore_water(sim), B.Water.UNBEARABLE, "the shore in July")
	check(not Water.water_for(sim, home)["is_river"], "cooks walk %.0f tiles to the river" % Water.water_for(sim, home)["far"])
	for day: int in [0, 75, 100, 180]:
		sim.tick_count = day * B.TICKS_PER_DAY
		check(Water.river_water(sim) <= Water.shore_water(sim), "the river is worse than the shore on day %d" % day)


func test_river_fish() -> void:
	var up_river := 0
	for seed_value in 6:
		var map := _landed(seed_value).map
		var here := map.fish.keys().filter(func(spot: Vector2i) -> bool: return map.river.has(spot))
		up_river += here.size()
		check(here.size() <= B.RIVER_SPOTS and map.fish.size() - here.size() >= 5, "map %d: %d of %d spots in the river" % [seed_value, here.size(), map.fish.size()])
		for spot: Vector2i in here:
			check(map.terrain_at(spot) != WorldMap.Terrain.FORD, "map %d: fish in a ford" % seed_value)
	check(up_river >= 12, "fishing spots in 6 rivers: %d" % up_river)


func test_river_expedition() -> void:
	for sea: String in ["east", "south"]:
		var sim := _landed(2, sea)
		sim.apply_command({"type": "dev_stock", "good": B.Good.FOOD, "count": 200})
		sim.learned.append(3)
		check(sim.apply_command({"type": "explore", "goal": Expedition.Goal.RIVER, "party": 2, "food": 40}).contains("knows of a river"), "%s: they went up a river nobody has seen" % sea)
		sim.map.explore(sim.map.course[0], 8)
		check(not Exploring.knows_fresh_water(sim), "%s: they know where it is fresh" % sea)
		var before := Exploring.way_to(sim, Expedition.Goal.RIVER)
		check(before.size() > 100, "%s: the way is only %d cells" % [sea, before.size()])
		check(before.all(func(cell: Vector2i) -> bool: return sim.map.is_walkable(cell)), "%s: the way goes through something" % sea)
		check_eq(sim.apply_command({"type": "explore", "goal": Expedition.Goal.RIVER, "party": 2, "food": 40}), "", "setting out")
		sim.apply_command({"type": "dev_return"})
		check(sim.reports[0]["fresh"] and Exploring.knows_fresh_water(sim), "%s: they didn't get to fresh water" % sea)
		check(sim.reports[0]["fish"] >= 1, "%s: they saw no fish" % sea)
		var loaded := Colony.new()
		loaded.from_dict(JSON.parse_string(sim.to_json()))
		check(loaded.map.river == sim.map.river and loaded.map.course == sim.map.course and loaded.to_json() == sim.to_json(), "%s: differs on loading" % sea)
