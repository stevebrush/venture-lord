extends RefCounted
## How good the water is at the shore and in the wells, and where people get it.

const B := preload("res://scripts/sim/balance.gd")
const Building := preload("res://scripts/sim/building.gd")
const Calendar := preload("res://scripts/sim/calendar.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Tasks := preload("res://scripts/sim/tasks.gd")
const WorldMap := preload("res://scripts/sim/world_map.gd")


## The month from 0 for January, to look things up by.
static func _month(sim: Colony) -> int:
	return int(Calendar.date(sim.day())["month"]) - 1


## How good the water is along the shore at this time of year.
static func shore_water(sim: Colony) -> B.Water:
	return B.SHORE_WATER[_month(sim)]


## Whether the shore will be worse next month (more than 0), better or the same.
static func shore_water_change(sim: Colony) -> int:
	return B.SHORE_WATER[(_month(sim) + 1) % 12] - shore_water(sim)


static func well_water(sim: Colony, well: Building) -> B.Water:
	return B.Water.SWEET if well.sweet else B.WELL_WATER[_month(sim)]


static func wells(sim: Colony) -> Array[Building]:
	return sim.buildings.filter(func(each: Building) -> bool: return each.done and each.kind == Defs.WELL)


## Where a kitchen's water comes from now: the "well", or null for the shore, with
## its "cell", how "far" that is and how good the "water" is. The worse the closest
## water is, the further cooks will go for better.
static func water_for(sim: Colony, kitchen: Building) -> Dictionary:
	var shore := _shore_by(sim, kitchen)
	var best := {}
	var best_score := INF
	if shore != Colony.NOWHERE:
		best = {"well": null, "cell": shore, "water": shore_water(sim)}
		best["far"] = WorldMap.distance(kitchen.cell, shore)
		best_score = best["far"] + B.WATER_MINDED[shore_water(sim)]
	for well in wells(sim):
		var far := WorldMap.distance(kitchen.cell, well.cell)
		var score := far + B.WATER_MINDED[well_water(sim, well)]
		if score <= best_score:
			best = {"well": well, "cell": well.cell, "water": well_water(sim, well), "far": far}
			best_score = score
	return best


## What people drink with cold food: a well if there is one close by, or the shore.
static func water_near(sim: Colony, store: Building) -> B.Water:
	var best := shore_water(sim)
	for well in wells(sim):
		if WorldMap.distance(store.cell, well.cell) <= B.WELL_REACH:
			best = mini(best, well_water(sim, well)) as B.Water
	return best


## The closest place to a building where someone can fill a bucket from the shore.
## The land doesn't change, so it only has to be worked out again if it is built on.
static func _shore_by(sim: Colony, building: Building) -> Vector2i:
	var known: Vector2i = sim.shores.get(building.cell, Colony.NOWHERE)
	var from := Tasks.gathering_cell(sim)
	if known != Colony.NOWHERE and sim.map.reachable(from, known):
		return known
	var best := Colony.NOWHERE
	var best_gap := INF
	for cell in WorldMap.cells_in(Rect2i(0, 0, WorldMap.SIZE, WorldMap.SIZE)):
		var gap := WorldMap.distance(building.cell, cell)
		if gap >= best_gap or not sim.map.is_walkable(cell) or not sim.map.reachable(from, cell):
			continue
		for step in WorldMap.ORTHOGONAL:
			if sim.map.in_bounds(cell + step) and sim.map.is_water(cell + step):
				best = cell
				best_gap = gap
	sim.shores[building.cell] = best
	return best
