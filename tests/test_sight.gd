extends "res://tests/test_colony.gd"
## What people have seen of the country, and what that lets the player do. Shares the
## helpers of the other colony tests, but only runs its own.

const Expedition := preload("res://scripts/sim/expedition.gd")
const Place := preload("res://scripts/sim/place.gd")
const Sight := preload("res://scripts/sim/sight.gd")


func _runs(method_name: String) -> bool:
	return method_name.begins_with("test_sight_")


## A colony just landed, that knows only what it has seen.
func _landed(seed_value := 1, sea := "east") -> Colony:
	var sim := Colony.new()
	sim.setup(seed_value, Place.by_the_sea(sea))
	sim.apply_command({"type": "dev_weather", "hold": Weather.Hold.DRY})
	sim.apply_command({"type": "dev_needs", "on": false})
	return sim


func test_sight_at_the_start() -> void:
	for sea: String in ["east", "north", "south,west"]:
		for seed_value in 4:
			var sim := _landed(seed_value, sea)
			var map := sim.map
			var where := "%s, map %d" % [sea, seed_value]
			check_eq(map.explored_count, map.explored.count(1), "%s: cells counted" % where)
			var part := map.explored_count / float(WorldMap.SIZE * WorldMap.SIZE)
			check(part > 0.02 and part < 0.12, "%s: %.0f%% of it known at the start" % [where, part * 100])
			for settler in sim.settlers:
				if not map.is_explored(settler.cell()):
					check(false, "%s: %s stands in the unknown" % [where, settler.name])
			var trees := map.trees.keys().filter(map.is_explored).size()
			check(trees >= 20, "%s: only %d trees in sight" % [where, trees])
			check(not map.is_explored(map.landing + map.inland() * 40), "%s: they know what is inland" % where)
			check(map.is_explored(map.landing + map.seaward * 9), "%s: they can't see the sea" % where)


func test_sight_moves_with_people() -> void:
	var sim := _landed()
	var walker := sim.settlers[0]
	var far := sim.map.landing + sim.map.inland() * 45
	while not sim.map.is_walkable(far):
		far += Vector2i(0, 1)
	check(not sim.map.is_explored(far) and not Sight.can_see(sim, far), "it is known already")
	var before := sim.map.explored_count
	walker.pos = Vector2(far)
	sim.tick()
	check(sim.map.is_explored(far + Vector2i(B.SIGHT, 0)) and Sight.can_see(sim, far), "nothing seen there")
	check(sim.map.explored_count > before + 100, "only %d cells more" % (sim.map.explored_count - before))
	walker.pos = Vector2(sim.map.start)
	sim.tick()
	check(sim.map.is_explored(far) and not Sight.can_see(sim, far), "it is forgotten, or still in sight")
	var loaded := Colony.new()
	loaded.from_dict(JSON.parse_string(sim.to_json()))
	check(loaded.map.explored == sim.map.explored and loaded.map.explored_count == sim.map.explored_count, "it wasn't saved")
	_run(sim, 3)
	_run(loaded, 3)
	check(loaded.to_json() == sim.to_json(), "drifts after loading")


func test_sight_is_further_from_a_hill() -> void:
	var sim := _landed()
	var low := sim.map.landing
	var high := low
	for cell in WorldMap.cells_in(WorldMap.WHOLE):
		if sim.map.step_at(cell) > sim.map.step_at(high):
			high = cell
	check_eq(Sight.reach_from(sim.map, low), B.SIGHT, "from the beach")
	check(Sight.reach_from(sim.map, high) >= B.SIGHT + 3, "from the highest hill, only %d" % Sight.reach_from(sim.map, high))


func test_sight_limits_what_can_be_done() -> void:
	var sim := _landed()
	sim.apply_command({"type": "dev_unlock", "on": true})
	var hidden := Vector2i.ZERO
	for cell in WorldMap.cells_in(WorldMap.WHOLE):
		if Construction.placement_problem(sim, Defs.BUNKHOUSE, cell, true) == "" and not sim.map.is_explored(cell):
			hidden = cell
			break
	check_eq(Construction.placement_problem(sim, Defs.BUNKHOUSE, hidden), "Nobody has been there yet.", "building in the unknown")
	var plan := Construction.plan_building(sim, Defs.LUMBER_CAMP, sim.map.start)
	for cell in Woodcutting.trees_for(sim, plan, WorldMap.WHOLE):
		if not sim.map.is_explored(cell):
			check(false, "a tree at %s that nobody has seen" % cell)
	var unknown := Rect2i(hidden, Vector2i(2, 2))
	check_eq(Woodcutting.trees_problem(sim, plan, unknown), "Nobody has been there yet.", "marking trees there")
	sim.apply_command({"type": "dev_reveal"})
	check_eq(sim.map.explored_count, WorldMap.SIZE * WorldMap.SIZE, "cells known once it is all revealed")
	check_eq(Construction.placement_problem(sim, Defs.BUNKHOUSE, hidden), "", "building there now")


## They know a little more than they can see from where they are.
func test_sight_past_the_landing_place() -> void:
	for seed_value in 4:
		var sim := _landed(seed_value, "east")
		var dim := 0
		for cell in WorldMap.cells_in(WorldMap.WHOLE):
			if sim.map.is_explored(cell) and not sim.map.is_water(cell):
				dim += int(not Sight.can_see(sim, cell))
				if WorldMap.distance(cell, sim.map.landing) > B.SEEN_ROUND * 1.5:
					check(false, "map %d: %s is known, far from the landing place" % [seed_value, cell])
					break
		check(dim > 60, "map %d: only %d cells known and out of sight" % [seed_value, dim])


func test_sight_of_explorers() -> void:
	for sea: String in ["east", "west"]:
		for goal: Expedition.Goal in Expedition.Goal.values():
			if Expedition.is_far(goal) or goal == Expedition.Goal.SPRING:  # Only to trade, by a way that is known, or to what is known there already.
				continue
			var sim := _landed(3, sea)
			sim.apply_command({"type": "dev_boat"})
			var before := sim.map.explored_count
			if goal == Expedition.Goal.RIVER:
				sim.map.explore(sim.map.course[0], 8)
			before = sim.map.explored_count
			check_eq(sim.apply_command({"type": "explore", "goal": goal}), "", "sending them")
			sim.apply_command({"type": "dev_return"})
			check(sim.map.explored_count > before + 150, "%s: a party to %d saw only %d cells" % [sea, goal, sim.map.explored_count - before])
			for spot in sim.map.known_fish:
				check(sim.map.is_explored(spot), "%s: fish at %s that can't be seen" % [sea, spot])
			if goal == Expedition.Goal.TOWN:
				check(sim.map.is_explored(sim.map.town), "%s: they didn't see the town" % sea)
