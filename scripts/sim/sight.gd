extends RefCounted
## What the colony has seen of the country. People see what is around them, and further
## from high ground. What has been seen once stays on the map, though nobody may be
## there to see what goes on.

const B := preload("res://scripts/sim/balance.gd")
const Building := preload("res://scripts/sim/building.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Expedition := preload("res://scripts/sim/expedition.gd")
const Settler := preload("res://scripts/sim/settler.gd")
const WorldMap := preload("res://scripts/sim/world_map.gd")

const STRIDE := 4  ## Cells between looks along a way that is seen all at once.


## How far someone sees from a cell.
static func reach_from(map: WorldMap, cell: Vector2i) -> int:
	return B.SIGHT + map.step_at(cell) / B.STEPS_TO_SEE_FURTHER


## What they saw on the way in: the landing place, with enough trees to start on, and the
## water the ship came by.
static func look_from_the_ship(sim: Colony) -> void:
	var map := sim.map
	var reach := B.SEEN_ASHORE
	map.explore(map.landing, reach)
	while reach < B.SEEN_ASHORE * 2 and map.trees.keys().filter(map.is_explored).size() < B.TREES_IN_SIGHT:
		reach += 1
		map.explore(map.landing, reach)
	for far in range(0, B.SEEN_AT_SEA.x, STRIDE):
		var aside := far * B.SEEN_AT_SEA.y / B.SEEN_AT_SEA.x
		map.explore(map.landing + map.seaward * far + map.leftward() * aside, B.SEEN_ASHORE)


## Everyone who has moved looks round.
static func update(sim: Colony) -> void:
	for settler in sim.settlers:
		var cell := settler.cell()
		if cell != settler.looked_from:
			settler.looked_from = cell
			sim.map.explore(cell, reach_from(sim.map, cell))


## Whether anyone can see a cell now, from where they are or from a building.
static func can_see(sim: Colony, cell: Vector2i) -> bool:
	for settler in sim.settlers:
		var from := settler.cell()
		if (cell - from).length_squared() <= pow(reach_from(sim.map, from), 2):
			return true
	return sim.buildings.any(func(each: Building) -> bool:
		return (cell - each.cell).length_squared() <= pow(B.SIGHT, 2)
	)


## What a party saw on its way: the shore as far as `furthest`, or the country inland.
static func report(sim: Colony, goal: Expedition.Goal, furthest: int) -> void:
	var map := sim.map
	for far in range(0, furthest + STRIDE, STRIDE):
		var cell := map.start + map.inland() * far
		if Expedition.is_shore(goal):
			var along := map.leftward() * (far if goal == Expedition.Goal.LEFT else -far)
			cell = map.water_out_from(map.landing + along)
		map.explore(cell, B.SIGHT + 1)
