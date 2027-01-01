extends "res://tests/test_cards.gd"
## Roads: drawing, clearing and removing them, and how far services reach along one.

const JobRating := preload("res://scripts/sim/job_rating.gd")
const Reach := preload("res://scripts/sim/reach.gd")
const Tasks := preload("res://scripts/sim/tasks.gd")
const Choosing := preload("res://scripts/sim/choosing.gd")
const Trails := preload("res://scripts/sim/trails.gd")
const Roads := preload("res://scripts/sim/roads.gd")

const LONG := Vector2i(34, 9)


func _runs(method: String) -> bool:
	return method.begins_with("test_roads_")


## The corner of a level, empty strip of land with no trees on it, the closest to the landing place.
func _strip(sim: Colony) -> Vector2i:
	sim.apply_command({"type": "dev_reveal"})
	var best := Colony.NOWHERE
	for at in WorldMap.cells_in(WorldMap.WHOLE):
		if not WorldMap.WHOLE.encloses(Rect2i(at, LONG)) or not sim.map.reachable(sim.map.start, at):
			continue
		if best != Colony.NOWHERE and WorldMap.distance(at, sim.map.landing) >= WorldMap.distance(best, sim.map.landing):
			continue
		var fits := true
		for cell in WorldMap.cells_in(Rect2i(at, LONG)):
			if not sim.map.is_ground(cell) or sim.map.slope_at(cell) > 0 or sim.building_at(cell) != null:
				fits = false
				break
		if fits:
			best = at
	for cell in WorldMap.cells_in(Rect2i(best, LONG)):
		sim.map.trees.erase(cell)
	sim.map.rebuild_paths()
	return best


func _stand(sim: Colony, kind: String, at: Vector2i) -> Building:
	var made := Construction.add_building(sim, kind, at - Vector2i(0, Defs.size_of(kind).y), 0)
	made.delivered = int(made.def()["timber"])
	Construction.finish(sim, made)
	return made


func test_roads_from_the_start() -> void:
	var sim := _survival(3)
	var at := _strip(sim)
	var cells := Roads.line(at + Vector2i(0, 4), at + Vector2i(9, 4))
	check_eq(sim.apply_command({"type": "plan_road", "cells": cells}), "", "a road before anything is built")
	check_eq(sim.map.road_plan.size(), 10, "cells that are planned")
	var days := 0
	while not sim.map.road_plan.is_empty() and days < 15:
		_run(sim, 1)
		days += 1
	check_eq(sim.map.roads.size(), 10, "cells of road after %d days" % days)
	check(Construction.placement_problem(sim, Defs.COOK_FIRE, at + Vector2i(2, 3)) != "", "something can be built on a road")
	var first: Array[Vector2i] = [cells[0]]
	sim.apply_command({"type": "take_up_road", "cells": first})
	check_eq(sim.map.roads.size(), 9, "cells of road once one is taken up")
	sim.apply_command({"type": "plan_road", "cells": first})
	sim.apply_command({"type": "take_up_road", "cells": first})
	check(sim.map.road_plan.is_empty(), "a road that is only planned can't be called off")


## The neighbors live far enough off for a town to grow.
func test_roads_neighbors_are_far() -> void:
	for seed_value in 6:
		var sim := _survival(seed_value)
		check(WorldMap.distance(sim.map.town, sim.map.landing) >= 48.0, "they live %d cells off on map %d" % [WorldMap.distance(sim.map.town, sim.map.landing), seed_value])


## A road is something being built like any other, so a town where there is work for everyone finishes one too.
func test_roads_in_a_busy_town() -> void:
	var sim := _survival(3)
	sim.needs_off = false
	var at := _strip(sim)
	sim.apply_command({"type": "dev_stock", "good": B.Good.TIMBER, "count": 200})
	for i in 8:
		var camp := Building.new()
		camp.id = 800 + i
		camp.kind = Defs.LUMBER_CAMP
		camp.cell = at + Vector2i(i * 2, 10)
		camp.done = true
		sim.buildings.append(camp)
	sim.revision += 1
	sim.unlock_all = true
	_run(sim, 4)
	check_eq(sim.apply_command({"type": "plan_road", "cells": Roads.line(at + Vector2i(0, 4), at + Vector2i(9, 4))}), "", "a road")
	_run(sim, 14)
	check(sim.map.road_plan.is_empty(), "%d cells aren't done" % sim.map.road_plan.size())


func test_roads_reach() -> void:
	var sim := _survival(3)
	var at := _strip(sim) + Vector2i(0, 4)
	var fire := _stand(sim, Defs.COOK_FIRE, at + Vector2i(7, 0))
	var pen := _stand(sim, Defs.HOG_PEN, at + Vector2i(16, 0))
	var camp := _stand(sim, Defs.LUMBER_CAMP, at + Vector2i(31, 0))
	check(not JobRating.parts(sim, camp.rect()).has(JobRating.Part.FOOD), "a camp too far off has food near")
	var near := Reach.cells(pen.rect(), 5.0).size()
	sim.apply_command({"type": "plan_road", "cells": Roads.line(at, at + Vector2i(33, 0))})
	sim.apply_command({"type": "dev_finish", "id": 0})
	check(JobRating.parts(sim, camp.rect()).has(JobRating.Part.FOOD), "a camp along the road has no food near")
	check(Reach.gap(fire.rect(), camp.rect(), sim.map) < Reach.gap(fire.rect(), camp.rect()), "the road is no shorter")
	check(Reach.gap(fire.rect(), camp.rect(), sim.map) >= Reach.gap(fire.rect(), camp.rect()) / 2.0 - 1.0, "the road is worth more than twice as far")
	check_eq(Reach.cells(pen.rect(), 5.0).size(), near, "how far the harm from a hog pen goes")
	var gap: Array[Vector2i] = [at + Vector2i(20, 0)]
	sim.apply_command({"type": "take_up_road", "cells": gap})
	check(not JobRating.parts(sim, camp.rect()).has(JobRating.Part.FOOD), "a road with a gap in it still reaches the camp")


## Where to put a building goes by the roads that are planned too, and asking changes nothing.
func test_roads_planned_count() -> void:
	var sim := _survival(3)
	var at := _strip(sim) + Vector2i(0, 4)
	_stand(sim, Defs.COOK_FIRE, at + Vector2i(7, 0))
	var camp := _stand(sim, Defs.LUMBER_CAMP, at + Vector2i(31, 0))
	var shop := _stand(sim, Defs.WORKSHOP, at + Vector2i(24, 0))
	var longest := func(walks: Dictionary) -> float: return walks["trips"].max()
	var far: float = longest.call(Trails.of(sim, shop))
	var with_food := func() -> bool: return JobRating.parts(sim, camp.rect()).has(JobRating.Part.FOOD)
	sim.apply_command({"type": "plan_road", "cells": Roads.line(at, at + Vector2i(33, 0))})
	var before := JSON.stringify(sim.to_dict())
	var way := sim.map.find_path(at + Vector2i(0, 2), at + Vector2i(33, 2))
	check(not with_food.call(), "a road that is only planned brings food near already")
	check(sim.map.as_if_laid(with_food), "a planned road doesn't count for where to build")
	var planned: float = longest.call(Trails.planned(sim, shop))
	check(planned < far * 0.75, "the walk takes %.2f days by a planned road, and %.2f without" % [planned, far])
	check_eq(longest.call(Trails.of(sim, shop)), far, "the walk now")
	check(not with_food.call() and JSON.stringify(sim.to_dict()) == before, "asking changed something")
	check_eq(sim.map.find_path(at + Vector2i(0, 2), at + Vector2i(33, 2)), way, "the way people go now")
	sim.apply_command({"type": "dev_finish", "id": 0})
	check_eq(longest.call(Trails.of(sim, shop)), planned, "the walk once it is laid")


func test_roads_saved() -> void:
	var sim := _survival(3)
	var at := _strip(sim) + Vector2i(0, 4)
	sim.apply_command({"type": "plan_road", "cells": Roads.line(at, at + Vector2i(5, 0))})
	sim.apply_command({"type": "dev_finish", "id": 0})
	sim.apply_command({"type": "plan_road", "cells": Roads.line(at + Vector2i(6, 0), at + Vector2i(12, 0))})
	var again := Colony.new()
	again.from_dict(JSON.parse_string(sim.to_json()))
	check_eq([again.map.roads.size(), again.map.road_plan.size()], [6, 7], "roads and plans after loading")


func test_roads_in_marsh_wait_for_lumber() -> void:
	var sim := _survival(3)
	sim.apply_command({"type": "dev_reveal"})
	var cells: Array[Vector2i] = []
	for cell in Tasks.cells_around(sim, Rect2i(sim.map.landing, Vector2i.ONE), 4000):
		if cells.size() < 3 and sim.map.terrain_at(cell) == WorldMap.Terrain.MARSH and Roads.problem(sim, cell) == "" and sim.map.reachable(sim.map.start, cell):
			cells.append(cell)
	check_eq(cells.size(), 3, "marsh to test with")
	Construction.take_lumber(sim, 10000)
	check_eq(sim.apply_command({"type": "plan_road", "cells": cells}), "", "drawing one with no lumber")
	_run(sim, 12)
	check(sim.map.roads.is_empty() and sim.map.road_plan.size() == 3, "it was laid with no logs")
	sim.buildings[0].add(B.Good.TIMBER, 2)
	_run(sim, 12)
	check_eq(sim.map.roads.size(), 2, "cells laid with two loads")
	check_eq(sim.total_stored(B.Good.TIMBER), 0, "lumber left")
	sim.buildings[0].add(B.Good.TIMBER, 5)
	_run(sim, 12)
	check_eq(sim.map.roads.size(), 3, "cells laid with plenty")
	check_eq(sim.total_stored(B.Good.TIMBER), 4, "lumber left over")


## Whoever is on a road goes at once when a lumber camp needs them.
func test_roads_let_people_go() -> void:
	var sim := _survival(3)
	var someone := sim.settlers[0]
	someone.task = Settler.Task.ROAD
	someone.target = sim.map.landing
	var camp := _stand(sim, Defs.LUMBER_CAMP, sim.map.landing + sim.map.inland() * 8)
	Choosing._go(sim, someone, {"building": camp, "there": 0, "names": {}})
	check(someone.task != Settler.Task.ROAD, "they finish the road first")
