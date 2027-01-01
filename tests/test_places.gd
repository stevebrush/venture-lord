extends "res://tests/test_colony.gd"
## The sea on any side, or several: the land is as good, and everything that depends
## on the shore still works. Shares the helpers of the other colony tests, but only
## runs its own.

const Expedition := preload("res://scripts/sim/expedition.gd")
const Exploring := preload("res://scripts/sim/exploring.gd")
const Neighbors := preload("res://scripts/sim/neighbors.gd")
const Place := preload("res://scripts/sim/place.gd")

const PLACES: Array[String] = ["south", "west", "north", "east,south", "north,south", "west,north,east", "south,west,north,east"]


func _runs(method_name: String) -> bool:
	return method_name.begins_with("test_places_")


func _at(sea: String, seed_value: int) -> Colony:
	var sim := Colony.new()
	sim.setup(seed_value, Place.by_the_sea(sea))
	return sim


func test_places_are_what_was_asked_for() -> void:
	check_eq(Place.by_the_sea("west,nonsense,west,north").sea, [Place.Coast.WEST, Place.Coast.NORTH], "where the sea is")
	check_eq(Place.by_the_sea("").sea, Place.new().sea, "the sea if nothing is said")
	var middle := WorldMap.SIZE / 2
	var last := WorldMap.SIZE - 1
	var edges := {"east": Vector2i(last, middle), "south": Vector2i(middle, last), "west": Vector2i(0, middle), "north": Vector2i(middle, 0)}
	for sea in PLACES:
		var map := _at(sea, 3).map
		for side: String in edges:
			check_eq(map.is_water(edges[side]), sea.contains(side), "%s: water in the %s" % [sea, side])


## With one coast, it is the same land whichever way it faces.
func test_places_can_face_any_way() -> void:
	for seed_value in 3:
		var turned := _at("east", seed_value).map
		for sea: String in ["south", "west", "north"]:
			var before := turned
			turned = _at(sea, seed_value).map
			var last := WorldMap.SIZE - 1
			var wrong := 0
			for cell in WorldMap.cells_in(WorldMap.WHOLE):
				var to := Vector2i(last - cell.y, cell.x)
				var is_same := before.terrain_at(cell) == turned.terrain_at(to) and before.slope_at(cell) == turned.slope_at(to)
				is_same = is_same and before.trees.get(cell, -1) == turned.trees.get(to, -1)
				is_same = is_same and before.hollows.has(cell) == turned.hollows.has(to) and before.dark.has(cell) == turned.dark.has(to)
				wrong += int(not is_same)
			check_eq(wrong, 0, "map %d, cells that differ with the sea in the %s" % [seed_value, sea])


func test_places_are_fit_to_live_in() -> void:
	for sea in PLACES:
		for seed_value in 6:
			var sim := _at(sea, seed_value)
			var map := sim.map
			var where := "%s, map %d" % [sea, seed_value]
			check(map.is_walkable(map.start) and WorldMap.distance(map.start, map.landing) < 3.0, "%s: no way ashore" % where)
			check(map.is_water(map.water_out_from(map.landing)), "%s: no sea to sail in from" % where)
			var trees := 0
			for cell in map.trees:
				trees += int(WorldMap.distance(cell, map.landing) < 20.0 and map.reachable(map.start, cell))
			check(trees >= 30, "%s: only %d trees nearby" % [where, trees])
			check(not map.hollows.is_empty() and not map.dark.is_empty(), "%s: no hollow or dark earth" % where)
			for cell in WorldMap.cells_in(WorldMap.WHOLE):
				if map.is_walkable(cell) and not map.reachable(map.start, cell):
					check(false, "%s: no way to %s" % [where, cell])
					break
			var near := map.fish.keys().filter(func(spot: Vector2i) -> bool: return WorldMap.distance(spot, map.landing) <= B.NEAR_SHORE).size()
			check(near >= 2 and map.fish.size() >= 5, "%s: %d fishing spots, %d of them near" % [where, map.fish.size(), near])


## Fishing, exploring both ways, visitors and the ship, in each sort of place.
func test_places_can_be_played_in() -> void:
	for sea in PLACES:
		var sim := _at(sea, 4)
		sim.apply_command({"type": "dev_weather", "hold": Weather.Hold.DRY})
		sim.apply_command({"type": "dev_needs", "on": false})
		_lend(sim, 300)
		sim.apply_command({"type": "dev_boat"})
		for goal: Expedition.Goal in [Expedition.Goal.LEFT, Expedition.Goal.RIGHT, Expedition.Goal.TOWN]:
			var way := Exploring.way_to(sim, goal)
			check(way.size() > 25, "%s: explorers would only go %d cells" % [sea, way.size()])
			if Expedition.is_shore(goal):
				check_eq(sim.map.is_left(way[20]), goal == Expedition.Goal.LEFT, "%s: which way they would go" % sea)
			check_eq(sim.apply_command({"type": "explore", "goal": goal}), "", "%s: exploring" % sea)
			sim.apply_command({"type": "dev_return"})
			check(sim.parties.is_empty(), "%s: explorers never came back" % sea)
		check(sim.map.known_fish.size() >= 3, "%s: explorers found %d fishing spots" % [sea, sim.map.known_fish.size()])

		sim.apply_command({"type": "dev_unlock", "on": true})
		sim.apply_command({"type": "dev_reveal"})
		var dock := _place_by_the_water(sim)
		if dock != null:
			sim.apply_command({"type": "dev_finish", "id": dock.id})
			_staff(sim, dock, 6)
			_run(sim, 12)
			check(sim.barrels_caught > 0, "%s: nothing was caught" % sea)

		var post := _place(sim, sim.map.landing + sim.map.inland() * 7, Defs.STOREHOUSE)
		sim.apply_command({"type": "dev_finish", "id": post.id})
		sim.neighbors.visit = Neighbors.Visit.AWAY  # They may be on their way already.
		sim.neighbors.path.clear()
		check_eq(sim.apply_command({"type": "dev_visit"}), "", "%s: a visit" % sea)
		check(WorldMap.distance(Vector2i(sim.neighbors.pos), post.cell) > 8.0, "%s: visitors come from nowhere" % sea)
		_run_until(sim, func() -> bool: return sim.neighbors.visit == 2, 20)
		check_eq(sim.neighbors.visit, 2, "%s: visitors arriving" % sea)

		var loaded := Colony.new()
		loaded.from_dict(JSON.parse_string(sim.to_json()))
		check(loaded.map.seaward == sim.map.seaward and loaded.to_json() == sim.to_json(), "%s: differs on loading" % sea)
		_run(loaded, 2)
		_run(sim, 2)
		check(loaded.to_json() == sim.to_json(), "%s: drifts after loading" % sea)


func _place_by_the_water(sim: Colony) -> Building:
	for cell in WorldMap.cells_in(Rect2i(sim.map.landing - Vector2i(24, 24), Vector2i(48, 48))):
		if Construction.placement_problem(sim, Defs.FISHING_STAGE, cell) == "":
			return _place_at(sim, Defs.FISHING_STAGE, cell)
	check(false, "nowhere for a fishing stage")
	return null


## The land of the scenario is the same in every game, and the rest isn't.
func test_places_jamestown() -> void:
	var games: Array[Colony] = []
	for seed_value: int in [5, 77]:
		var sim := Colony.new()
		sim.setup(seed_value, Place.jamestown())
		games.append(sim)
	var first := games[0].map
	var second := games[1].map
	check(first.terrain == second.terrain and first.steps == second.steps and first.trees == second.trees, "the land differs from game to game")
	check(first.fish == second.fish and first.town == second.town and first.course == second.course, "the fish, the town or the river differ")
	check(games[0].settlers[0].name != games[1].settlers[0].name or games[0].settlers[1].name != games[1].settlers[1].name, "the same people every time")
	# On the north bank, with a river and the town to the west, and room between them.
	check_eq(first.seaward, Vector2i.DOWN, "which way the James is")
	check(first.town.x < first.landing.x - 20 and first.course[0].x < first.town.x, "the town at %s, the mouth at %s" % [first.town, first.course[0]])
	check(WorldMap.distance(first.landing, first.town) > 50 and WorldMap.distance(first.landing, first.town) < 75, "the town is %.0f from the fort" % WorldMap.distance(first.landing, first.town))
	check(Place.new().map_seed < 0, "other places are always the same")
	# Nearly an island: the only way off without a boat is the neck, which is wading.
	var island := {first.landing: true}
	var queue: Array[Vector2i] = [first.landing]
	var marsh := 0
	while not queue.is_empty():
		var cell: Vector2i = queue.pop_back()
		marsh += int(first.terrain_at(cell) == WorldMap.Terrain.MARSH)
		for step in WorldMap.ORTHOGONAL:
			var next: Vector2i = cell + step
			if first.in_bounds(next) and not island.has(next) and not first.is_water(next):
				island[next] = true
				queue.append(next)
	check(island.size() > 3000 and island.size() < 4500, "an island of %d cells" % island.size())
	check(not island.has(first.town) and first.reachable(first.start, first.town), "the town is on the island, or can't be reached")
	check(marsh * 100 > island.size() * 38,  # Less by what is dry for the fort.
		 "only %d of %d cells of the island are marsh" % [marsh, island.size()])
	check(first.greens.all(func(cell: Vector2i) -> bool: return not island.has(cell)), "a spring on the island")
	check(first.fish.keys().all(func(cell: Vector2i) -> bool: return not first.creek.has(cell)), "fish in the creek")
	var neck := first.creek.keys().filter(func(cell: Vector2i) -> bool:
		return first.terrain_at(cell) == WorldMap.Terrain.FORD and WorldMap.ORTHOGONAL.any(func(step: Vector2i) -> bool: return island.has(cell + step)))
	check(neck.size() >= 3, "no neck")
	check(neck.all(func(cell: Vector2i) -> bool: return WorldMap.distance(cell, first.landing) < 40), "the neck isn't by the fort")
	# Across the James is land that nobody can get to, a little of which they saw coming in.
	var far := Vector2i(first.landing.x, WorldMap.SIZE - 1)
	check(first.is_walkable(far) and not first.reachable(first.start, far), "the far bank at %s" % far)
	var seen := WorldMap.cells_in(WorldMap.WHOLE).filter(func(cell: Vector2i) -> bool:
		return cell.y > first.landing.y + 30 and WorldMap.cells_in(Rect2i(cell, Defs.DEFS[Defs.WELL]["size"])).all(func(spot: Vector2i) -> bool:
			return first.in_bounds(spot) and first.terrain_at(spot) == WorldMap.Terrain.GRASS and not first.trees.has(spot) and first.is_explored(spot)))
	check(not seen.is_empty(), "they didn't see the far bank")
	check(range(first.landing.y, seen[0].y).all(func(y: int) -> bool: return first.is_explored(Vector2i(first.landing.x, y))), "the far bank is cut off by mist")
	var dry := seen.filter(func(cell: Vector2i) -> bool:
		return WorldMap.cells_in(Rect2i(cell, Defs.DEFS[Defs.WELL]["size"]).grow(1)).all(func(spot: Vector2i) -> bool: return first.in_bounds(spot) and not first.is_water(spot)))
	check_eq(Construction.placement_problem(games[0], Defs.WELL, dry[0]), "Nobody can get there.", "building across the James")
	for cell in WorldMap.cells_in(Rect2i(0, 0, WorldMap.SIZE, first.landing.y + 10)):
		if first.is_walkable(cell) and not first.reachable(first.start, cell):
			check(false, "%s can't be got to" % cell)
			break
	var loaded := WorldMap.new()
	loaded.from_dict(first.to_dict())
	check(loaded.creek == first.creek, "the creek is lost on loading")
	var deep := 0
	for out in range(1, 6):
		deep += int(first.terrain_at(first.landing + first.seaward * out) == WorldMap.Terrain.DEEP)
	check(deep >= 1, "ships can't lie close in")


## There is somewhere to begin building without cutting any trees.
func test_places_have_room_to_begin() -> void:
	for sea: String in ["east", "north,west"]:
		for seed_value in 5:
			var sim := _at(sea, seed_value)
			sim.apply_command({"type": "dev_reveal"})
			var spots := 0
			for cell in WorldMap.cells_in(Rect2i(sim.map.landing, Vector2i.ONE).grow(20)):
				spots += int(Construction.placement_problem(sim, Defs.STOREHOUSE, cell) == "")
			check(spots >= 90, "%s, map %d: only %d places for a storehouse" % [sea, seed_value, spots])


## Only a fishing stage or diggings can stand right at the edge of the water.
func test_places_keep_off_the_water() -> void:
	var sim := Colony.new()
	sim.setup(1, Place.jamestown())
	sim.apply_command({"type": "dev_reveal"})
	var close := 0
	for cell in WorldMap.cells_in(Rect2i(sim.map.landing, Vector2i.ONE).grow(25)):
		var rect := Rect2i(cell, Defs.size_of(Defs.STOREHOUSE, 0))
		var is_close := WorldMap.cells_in(rect.grow(1)).any(func(each: Vector2i) -> bool: return sim.map.in_bounds(each) and sim.map.is_water(each))
		if is_close:
			close += 1
			check(Construction.placement_problem(sim, Defs.STOREHOUSE, cell) != "", "a storehouse at the water's edge at %s" % cell)
	check(close > 20, "only %d places by the water were tried" % close)


## A run of Survival is the same for the same seed, and starts with what it says.
func test_places_survival() -> void:
	var first: Place = Place.survival(42)
	var again: Place = Place.survival(42)
	check(first.sea == again.sea and first.qualities == again.qualities and first.food == again.food, "the same seed gave another run")
	var kinds := {}
	for seed_value in 60:
		var run: Place = Place.survival(seed_value)
		kinds[str(run.sea)] = true
		for quality in run.qualities:
			kinds[quality] = true
		if run.settlers != B.START_SETTLERS and run.food != B.START_FOOD:
			var sim := Colony.new()
			sim.setup(seed_value, run)
			check_eq(sim.settlers.size(), run.settlers, "settlers")
			check_eq(sim.total_food(), run.food, "food")
	check(kinds.size() >= 12, "only %d kinds of run in sixty: %s" % [kinds.size(), kinds.keys()])

