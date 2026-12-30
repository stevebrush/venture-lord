extends RefCounted
## On trial, in Survival (`sim.picks_work`): what water lies under the ground, which is all that a well there goes by. In a green hollow it
## is close to the top, and sweet. On most ground it is good enough for a while. By a marsh or the sea it is foul or salt, and
## under a hilltop it is too deep to reach. The land doesn't change, so nor does this, and nothing of it is saved.

const WorldMap := preload("res://scripts/sim/world_map.gd")

enum Ground { NONE, ORDINARY, GOOD }

const SEEPS := 2  ## Cells that salt water and marsh water come through the ground.
const TOO_HIGH := 5  ## Steps above the sea from which nobody can dig deep enough.


static func at(map: WorldMap, cell: Vector2i) -> Ground:
	if map.hollows.has(cell):
		return Ground.GOOD
	return Ground.ORDINARY if problem(map, cell) == "" else Ground.NONE


## Why there is no water worth digging for in a cell, or "".
static func problem(map: WorldMap, cell: Vector2i) -> String:
	if map.hollows.has(cell):
		return ""
	if map.step_at(cell) >= TOO_HIGH:
		return "The water is too deep to reach from up here."
	for y in range(cell.y - SEEPS, cell.y + SEEPS + 1):
		for x in range(cell.x - SEEPS, cell.x + SEEPS + 1):
			var near := Vector2i(x, y)
			if not map.in_bounds(near):
				continue
			if map.terrain_at(near) == WorldMap.Terrain.MARSH:
				return "Too close to a marsh. The water isn't fit to drink."
			if map.terrain_at(near) == WorldMap.Terrain.SAND or map.is_water(near) and not map.river.get(near, false):
				return "Too close to the sea. The water is salt."
	return ""
