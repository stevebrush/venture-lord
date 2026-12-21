extends "res://tests/test_case.gd"

const B := preload("res://scripts/sim/balance.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Construction := preload("res://scripts/sim/construction.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const WorldMap := preload("res://scripts/sim/world_map.gd")


func _map(seed_value: int) -> WorldMap:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var map := WorldMap.new()
	map.generate(rng)
	return map


func test_same_seed_same_land() -> void:
	var first := JSON.stringify(_map(7).to_dict())
	check(first == JSON.stringify(_map(7).to_dict()), "seed 7 differs from itself")
	check(first != JSON.stringify(_map(8).to_dict()), "seeds 7 and 8 are identical")


func test_every_map_is_playable() -> void:
	for seed_value in 60:
		var sim := Colony.new()
		sim.setup(seed_value)
		var landing := sim.buildings[0].rect()
		var start := sim.map.cells_beside(landing)
		check(not start.is_empty(), "seed %d: can't leave the landing place" % seed_value)
		var near := 0
		for cell in sim.map.trees:
			if sim.map.reachable(start[0], cell) and WorldMap.distance(start[0], cell) < 20.0:
				near += 1
		check(near >= 30, "seed %d: only %d trees nearby" % [seed_value, near])
		for settler in sim.settlers:
			if not sim.map.is_walkable(settler.cell()):
				check(false, "seed %d: %s starts in the water" % [seed_value, settler.name])


func test_paths_avoid_water_and_buildings() -> void:
	var map := _map(3)
	var rect := Rect2i(map.landing, Vector2i(2, 2))
	map.block(rect)
	var path := map.find_path(map.landing + Vector2i(-1, 0), map.landing + Vector2i(2, 0))
	check(not path.is_empty(), "no way round the landing place")
	for cell in path:
		check(map.is_walkable(cell), "path crosses blocked cell %s" % cell)


## The quick look round a building must agree with searching the whole map.
func test_the_quick_check_agrees_with_the_slow_one() -> void:
	var quick := 0
	for seed_value in 3:
		var sim := Colony.new()
		sim.setup(seed_value)
		var map := sim.map
		var from := map.landing + Vector2i(-1, 0)
		var rng := RandomNumberGenerator.new()
		rng.seed = seed_value
		var planned: Array[Rect2i] = []
		for i in 60:
			var near_shore := Vector2i(map.landing.x + rng.randi_range(-8, 3), rng.randi_range(2, WorldMap.SIZE - 5))
			var rect := Rect2i(near_shore, Vector2i(rng.randi_range(2, 3), 2))
			if not WorldMap.cells_in(rect).all(map.is_walkable):
				continue
			if planned.any(func(other: Rect2i) -> bool: return other.intersects(rect)):
				continue
			var blocked: Dictionary[Vector2i, bool] = {}
			for other in planned:
				for cell in WorldMap.cells_in(other):
					blocked[cell] = true
			quick += int(map._has_way_round(from, rect, blocked))
			var before := map._count_reachable(from, blocked)
			for cell in WorldMap.cells_in(rect):
				blocked[cell] = true
			var cuts := map._count_reachable(from, blocked) != before - rect.get_area()
			check_eq(map.would_cut_off(from, rect, planned), cuts, "map %d, building at %s" % [seed_value, rect])
			if not cuts:
				planned.append(rect)
	check(quick > 60, "the quick check only settled %d spots" % quick)


func test_spots_that_cut_off_land_are_noticed() -> void:
	var map := WorldMap.new()
	map.terrain.resize(WorldMap.SIZE * WorldMap.SIZE)
	map.terrain.fill(WorldMap.Terrain.SHALLOW)
	# A one-tile-wide strip of land: anything built on it splits it.
	for x in 10:
		map.terrain[5 * WorldMap.SIZE + x] = WorldMap.Terrain.GRASS
	map.rebuild_paths()
	var none: Array[Rect2i] = []
	check(map.would_cut_off(Vector2i(0, 5), Rect2i(4, 5, 2, 1), none), "split not noticed")
	check(not map.would_cut_off(Vector2i(0, 5), Rect2i(8, 5, 2, 1), none), "the end is fine")


## People have to be able to get to every building.
func test_nothing_can_be_walled_in() -> void:
	var sim := Colony.new()
	sim.setup(1)
	sim.apply_command({"type": "dev_reveal"})
	sim.apply_command({"type": "dev_unlock", "on": true})
	sim.map.trees.clear()
	sim.map.terrain.fill(WorldMap.Terrain.GRASS)
	var level := PackedInt32Array()
	level.resize((WorldMap.SIZE + 1) * (WorldMap.SIZE + 1))
	sim.map.set_steps(level)
	sim.map.rebuild_paths()
	var fire := Construction.add_building(sim, Defs.COOK_FIRE, Vector2i(50, 50))
	fire.done = true
	sim.map.block(fire.rect())
	var said := ""
	for cell: Vector2i in [Vector2i(46, 50), Vector2i(52, 50), Vector2i(50, 48), Vector2i(50, 52)]:
		said = Construction.placement_problem(sim, Defs.BUNKHOUSE, cell)
		if said == "":
			var bunkhouse := Construction.add_building(sim, Defs.BUNKHOUSE, cell)
			bunkhouse.done = true
			sim.map.block(bunkhouse.rect())
	check_eq(said, "That would wall in the cook fire.", "building on its last open side")
	check(not sim.map.cells_beside(fire.rect()).is_empty(), "there is no way to it")


## Beach, then marsh, then firm ground, with a dry way through near the landing.
func test_the_shore() -> void:
	for seed_value in 60:
		var sim := Colony.new()
		sim.setup(seed_value)
		var map := sim.map
		var marshy := 0
		var closest := WorldMap.SIZE
		for y in range(5, WorldMap.SIZE - 5):
			var x := WorldMap.SIZE - 1
			while map.terrain_at(Vector2i(x, y)) <= WorldMap.Terrain.SAND:
				x -= 1
			var wet := 0
			for i in 4:
				wet += int(map.terrain_at(Vector2i(x - i, y)) == WorldMap.Terrain.MARSH)
			marshy += int(wet >= 2)
			if wet == 0:
				closest = mini(closest, absi(y - map.landing.y))
		var rows := WorldMap.SIZE - 10
		check(marshy > rows / 2, "seed %d: marsh behind only %d rows of beach out of %d" % [seed_value, marshy, rows])
		check(closest <= 16, "seed %d: the closest dry way is %d rows off" % [seed_value, closest])


## Hills rise inland. Whatever lies level does, and there is a way to everywhere.
func test_hills() -> void:
	for seed_value in 30:
		var map := _map(seed_value)
		var from := map.landing + Vector2i(-1, 0)
		var highest := 0
		var bluffs := 0
		for cell in WorldMap.cells_in(WorldMap.WHOLE):
			highest = maxi(highest, map.step_at(cell))
			var slope := map.slope_at(cell)
			bluffs += int(slope >= B.STEEP)
			if map.is_water(cell) or map.terrain_at(cell) == WorldMap.Terrain.SAND:
				if slope > 0 or map.step_at(cell) > 0:
					check(false, "seed %d: the shore is raised at %s" % [seed_value, cell])
			elif map.terrain_at(cell) == WorldMap.Terrain.MARSH or map.hollows.has(cell) or map.dark.has(cell):
				if slope > 0:
					check(false, "seed %d: %s should be level" % [seed_value, cell])
			if map.is_walkable(cell) and not map.reachable(from, cell):
				check(false, "seed %d: no way to %s" % [seed_value, cell])
			if slope >= B.STEEP and (map.is_walkable(cell) or map.trees.has(cell)):
				check(false, "seed %d: people or trees on the bluff at %s" % [seed_value, cell])
		check(highest >= 6 and highest <= 9, "seed %d: the highest hill is %d up" % [seed_value, highest])
		check(bluffs > 50, "seed %d: only %d cells of bluff" % [seed_value, bluffs])


## A ridge across bare ground, to see what heights do.
func test_slopes_slow_people_and_stop_building() -> void:
	var sim := Colony.new()
	sim.setup(1)
	sim.apply_command({"type": "dev_reveal"})
	var map := sim.map
	map.trees.clear()
	map.terrain.fill(WorldMap.Terrain.GRASS)
	for height: int in [0, 1, 3]:
		var heights := PackedInt32Array()
		for i in (WorldMap.SIZE + 1) * (WorldMap.SIZE + 1):
			heights.append(height if i % (WorldMap.SIZE + 1) >= 40 else 0)
		map.set_steps(heights)
		map.rebuild_paths()
		var ridge := Vector2i(39, 50)
		check_eq(map.slope_at(ridge), height, "the slope")
		check_eq(map.move_cost(ridge), 1.0 + height * B.COST_SLOPE, "the cost of walking up it")
		check_eq(map.is_walkable(ridge), height < B.STEEP, "whether it can be climbed %d steps" % height)
		var said := Construction.placement_problem(sim, Defs.STOREHOUSE, ridge - Vector2i(1, 0))
		check_eq(said, "" if height == 0 else "The ground isn't level.", "building across it")
		check_eq(Construction.placement_problem(sim, Defs.STOREHOUSE, ridge + Vector2i(1, 0)), "", "building on top")
	var loaded := WorldMap.new()
	loaded.from_dict(JSON.parse_string(JSON.stringify(map.to_dict())))
	check(loaded.steps == map.steps and not loaded.is_walkable(Vector2i(39, 50)), "the heights weren't saved")


## Dark earth is inland under oaks, with one open spot in it for a field.
func test_dark_earth() -> void:
	for seed_value in 60:
		var sim := Colony.new()
		sim.setup(seed_value)
		sim.apply_command({"type": "dev_reveal"})
		var map := sim.map
		var nearest := INF
		var oaks := 0
		for cell in map.dark:
			nearest = minf(nearest, WorldMap.distance(cell, map.landing))
			oaks += int(map.trees.get(cell, -1) == WorldMap.OAK)
			if map.terrain_at(cell) != WorldMap.Terrain.GRASS or map.hollows.has(cell):
				check(false, "seed %d: dark earth at %s" % [seed_value, cell])
		check(nearest > 8.0 and nearest < 35.0, "seed %d: the closest dark earth is %.0f away" % [seed_value, nearest])
		check(oaks > map.dark.size() / 4, "seed %d: only %d oaks" % [seed_value, oaks])
		check(map.trees.keys().all(func(cell: Vector2i) -> bool:
			return map.trees[cell] != WorldMap.OAK or map.dark.has(cell)
		), "seed %d: an oak on ordinary ground" % seed_value)
		var open := false
		for cell: Vector2i in map.dark:
			open = open or (
				Construction.placement_problem(sim, Defs.FIELD, cell) == ""
				and Construction.plan_building(sim, Defs.FIELD, cell).crop.soil >= B.GOOD_SOIL
			)
		check(open, "seed %d: nowhere to start a field on dark earth" % seed_value)
