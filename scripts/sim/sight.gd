extends RefCounted
## What the colony has seen of the country. People see what is around them, and further
## from high ground. What has been seen once stays on the map, though nobody may be
## there to see what goes on.

const Fort := preload("res://scripts/sim/fort.gd")
const B := preload("res://scripts/sim/balance.gd")
const Building := preload("res://scripts/sim/building.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Exploring := preload("res://scripts/sim/exploring.gd")
const Settler := preload("res://scripts/sim/settler.gd")
const WorldMap := preload("res://scripts/sim/world_map.gd")
const Story := preload("res://scripts/sim/story.gd")

const FOUND := 3  ## Cells from a place that someone was told of.
const STRIDE := 4  ## Cells between looks along a way that is seen all at once.
## At Jamestown, what they had seen of the country by the time they began the palisade, in cells to either side.
const FROM_THE_RIVER := 6  ## Of the bank, and of the river along it, which the ships came up, and Newport's boat to the falls.
const FROM_THE_PATH := 5  ## Of the way to the Paspahegh, which George Percy and a few others walked in May.
const ROUND_A_TOWN := 3  ## More than the town itself.


## How far someone sees from a cell.
static func reach_from(map: WorldMap, cell: Vector2i) -> int:
	return B.SIGHT + map.step_at(cell) / B.STEPS_TO_SEE_FURTHER


## How far someone sees from where they are. An exploring party spreads out.
static func reach_of(sim: Colony, settler: Settler) -> int:
	var party := Exploring.party_of(sim, settler)
	return reach_from(sim.map, settler.cell()) + (party.sees() if party != null else 0)


## What they saw on the way in: the landing place, with enough trees to start on, the
## water the ship came by, and the far bank of it, if it has one.
static func look_from_the_ship(sim: Colony) -> void:
	var map := sim.map
	var reach := B.SEEN_ROUND
	map.explore(map.landing, reach)
	while reach < B.SEEN_ROUND * 2 and map.trees.keys().filter(map.is_explored).size() < B.TREES_IN_SIGHT:
		reach += 1
		map.explore(map.landing, reach)
	for far in range(0, B.SEEN_AT_SEA.x, STRIDE):
		var aside := far * B.SEEN_AT_SEA.y / B.SEEN_AT_SEA.x
		map.explore(map.landing + map.seaward * far + map.leftward() * aside, B.SEEN_ASHORE)
	if sim.picks_work and not map.fort.is_empty():  # The open ground, where the fort was.
		map.explore((map.fort[0] + map.fort[1] + map.fort[2]) / 3, Fort.SEEN)
	if Story.is_told(sim):
		_recall_may(sim)
		return
	# And right across to the far bank, where the water they came up is a river.
	var shore := map.landing
	while map.in_bounds(shore) and not map.is_sea(shore):
		shore += map.seaward
	var across := shore
	while map.in_bounds(across) and (map.is_water(across) or map.reachable(map.start, across)):  # Not a point on their own side.
		across += map.seaward
	if map.in_bounds(across):
		across += map.seaward * B.SEEN_ASHORE / 2
		for far in range(0, roundi(WorldMap.distance(shore, across)), STRIDE):
			map.explore(shore + map.seaward * far, B.SEEN_ASHORE)
		map.explore(across, B.SEEN_ASHORE)


## What they had seen at Jamestown by 28 May 1607: their own bank of the James, and the path to the closest town. Nobody had been
## round the back of the island or up its creeks, as far as is known. The far bank had been seen too, but is left out, as it only
## draws the eye to where nobody can go.
static func _recall_may(sim: Colony) -> void:
	var map := sim.map
	for cell in WorldMap.cells_in(WorldMap.WHOLE):
		if map.is_sea(cell) or not map.reachable(map.start, cell):
			continue
		for step in WorldMap.ORTHOGONAL:
			if WorldMap.WHOLE.has_point(cell + step) and map.is_sea(cell + step):
				map.explore(cell, FROM_THE_RIVER)
				map.explore(cell + map.seaward * FROM_THE_RIVER, FROM_THE_RIVER)
				break
	for cell in map.find_path(map.start, map.town):
		map.explore(cell, FROM_THE_PATH)
	map.explore(map.town, B.TOWN_SIZE + ROUND_A_TOWN)


## Everyone who has moved looks round.
static func update(sim: Colony) -> void:
	for settler in sim.settlers:
		var cell := settler.cell()
		if cell != settler.looked_from:
			settler.looked_from = cell
			sim.map.explore(cell, reach_of(sim, settler))
			for spot: Vector2i in sim.map.told.keys():  # They have found what they were told of.
				if (spot - cell).length_squared() <= FOUND * FOUND:
					sim.map.told.erase(spot)


## Every cell that anyone can see now, for asking about many of them.
static func all_seen(sim: Colony) -> Dictionary[Vector2i, bool]:
	var seen: Dictionary[Vector2i, bool] = {}
	var eyes: Dictionary[Vector2i, int] = {}
	for settler in sim.settlers:
		eyes[settler.cell()] = maxi(eyes.get(settler.cell(), 0), reach_of(sim, settler))
	for building in sim.buildings:
		eyes[building.cell] = maxi(eyes.get(building.cell, 0), B.SIGHT)
	for eye in eyes:
		var reach := eyes[eye]
		for y in range(-reach, reach + 1):
			for x in range(-reach, reach + 1):
				if x * x + y * y <= reach * reach:
					seen[eye + Vector2i(x, y)] = true
	return seen


## Whether anyone can see a cell now, from where they are or from a building.
static func can_see(sim: Colony, cell: Vector2i) -> bool:
	for settler in sim.settlers:
		if (cell - settler.cell()).length_squared() <= pow(reach_of(sim, settler), 2):
			return true
	return sim.buildings.any(func(each: Building) -> bool:
		return (cell - each.cell).length_squared() <= pow(B.SIGHT, 2)
	)
