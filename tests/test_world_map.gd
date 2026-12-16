extends "res://tests/test_case.gd"

const Colony := preload("res://scripts/sim/colony.gd")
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
		check(near >= 60, "seed %d: only %d trees nearby" % [seed_value, near])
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
