extends "res://tests/test_cards.gd"
## Where a well can go in Survival, and how good its water is.

const CellsView := preload("res://scripts/view/map/cells_view.gd")
const WaterTable := preload("res://scripts/sim/water_table.gd")


func _runs(method_name: String) -> bool:
	return method_name.begins_with("test_table_")


func test_table_ground() -> void:
	var sim := _survival()
	sim.apply_command({"type": "dev_reveal"})
	sim.unlock_all = true
	var map := sim.map
	var seen: Dictionary[int, int] = {}
	for cell in WorldMap.cells_in(WorldMap.WHOLE.grow(-3)):
		if map.is_water(cell):
			continue
		var ground := WaterTable.at(map, cell)
		seen[ground] = seen.get(ground, 0) + 1
		if ground == WaterTable.Ground.NONE and seen[ground] % 50 == 0:
			check(Construction.placement_problem(sim, Defs.WELL, cell) != "", "a well can go at %s, where there is no water" % cell)
		elif ground == WaterTable.Ground.ORDINARY and seen[ground] % 50 == 0 and Construction.placement_problem(sim, Defs.WELL, cell) == "":
			check(not map.terrain_at(cell) == WorldMap.Terrain.MARSH, "a well in a marsh")
	for ground: int in WaterTable.Ground.values():
		check(seen.get(ground, 0) > 200 and CellsView.GROUND.has(ground), "hardly any ground of kind %d: %d" % [ground, seen.get(ground, 0)])


## A town by the landing place can have a fair well at once, but has to move out for a good one.
func test_table_near_the_landing() -> void:
	for seed_value: int in [1, 5, 42]:
		var sim := _survival(seed_value)
		sim.apply_command({"type": "dev_reveal"})
		var closest: Dictionary[bool, float] = {true: INF, false: INF}
		for cell in WorldMap.cells_in(Rect2i(sim.map.landing, Vector2i.ONE).grow(45)):
			if not sim.map.in_bounds(cell):
				continue
			var problem := Construction.placement_problem(sim, Defs.WELL, cell)
			if problem == "" or problem.contains("in the way. Have"):  # Trees can be cut.
				var is_good := Construction.plan_building(sim, Defs.WELL, cell).sweet
				closest[is_good] = minf(closest[is_good], WorldMap.distance(cell, sim.map.landing))
		check(closest[false] <= 12.0, "on map %d a fair well is %.0f cells off" % [seed_value, closest[false]])
		check(closest[true] >= B.FAR_HOLLOW.x - B.HOLLOW_SIZE - 1.0 and closest[true] <= B.FAR_HOLLOW.y, "on map %d a good well is %.0f cells off" % [seed_value, closest[true]])
