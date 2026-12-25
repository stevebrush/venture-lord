extends RefCounted
## The palisade: a wall of upright logs that the player draws round whatever is worth keeping.
## The one at Jamestown was about fourteen feet high, of logs set side by side in a trench.
##
## It is a Building, whose own cell is the first gate, with the area it goes round in its
## `ring`. Water and bluffs are as good as a wall, so it leaves those out. Everyone goes in and
## out by the gates, which only ever stand shut in a fight.

const B := preload("res://scripts/sim/balance.gd")
const Building := preload("res://scripts/sim/building.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Construction := preload("res://scripts/sim/construction.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Settler := preload("res://scripts/sim/settler.gd")
const Tasks := preload("res://scripts/sim/tasks.gd")
const W := preload("res://scripts/sim/war_balance.gd")
const WorldMap := preload("res://scripts/sim/world_map.gd")


## The edge of an area, in order round it.
static func edge(ring: Rect2i) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	var low := ring.position
	var high := ring.end - Vector2i.ONE
	for x in range(low.x, high.x):
		cells.append(Vector2i(x, low.y))
	for y in range(low.y, high.y):
		cells.append(Vector2i(high.x, y))
	for x in range(high.x, low.x, -1):
		cells.append(Vector2i(x, high.y))
	for y in range(high.y, low.y, -1):
		cells.append(Vector2i(low.x, y))
	return cells


## Which way is out, from a cell on the edge.
static func outward(ring: Rect2i, cell: Vector2i) -> Vector2i:
	if cell.y == ring.position.y:
		return Vector2i.UP
	if cell.x == ring.end.x - 1:
		return Vector2i.RIGHT
	return Vector2i.DOWN if cell.y == ring.end.y - 1 else Vector2i.LEFT


static func is_corner(ring: Rect2i, cell: Vector2i) -> bool:
	return cell.x in [ring.position.x, ring.end.x - 1] and cell.y in [ring.position.y, ring.end.y - 1]


## A gate for each side that people can get through, as near to the middle of it as can be.
static func _gates_for(sim: Colony, ring: Rect2i) -> Array[Vector2i]:
	var best: Dictionary[Vector2i, Vector2i] = {}
	var middle := Vector2(ring.position) + Vector2(ring.size - Vector2i.ONE) / 2.0
	for cell in edge(ring):
		if is_corner(ring, cell):
			continue
		var out := outward(ring, cell)
		if not [cell, cell + out, cell - out].all(func(spot: Vector2i) -> bool: return sim.map.is_walkable(spot) and sim.building_at(spot) == null):
			continue
		if not best.has(out) or Vector2(cell).distance_to(middle) < Vector2(best[out]).distance_to(middle):
			best[out] = cell
	var gates: Array[Vector2i] = []
	for out: Vector2i in [sim.map.inland(), Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]:
		if best.has(out) and not gates.has(best[out]):
			gates.append(best[out])
	return gates


## The palisade as it would be round an area. It isn't in the colony yet.
static func plan(sim: Colony, ring: Rect2i) -> Building:
	var made := Building.new()
	made.kind = Defs.PALISADE
	made.ring = ring
	made.gates = _gates_for(sim, ring)
	made.cell = made.gates[0] if not made.gates.is_empty() else ring.position
	var line := edge(ring)
	var start := maxi(0, line.find(made.cell))
	for i in line.size():
		var cell := line[(start + i) % line.size()]
		if sim.map.is_walkable(cell) and not made.gates.has(cell):
			made.posts.append(cell)
	measure(made)
	return made


## What it costs goes by how long it is.
static func measure(made: Building) -> void:
	made.own = Defs.DEFS[Defs.PALISADE].duplicate()
	made.own["timber"] = maxi(1, ceili(made.posts.size() / float(W.CELLS_A_LOAD)))
	made.own["work"] = maxi(1, made.posts.size() * W.WALL_WORK)


## Why it can't go here, or "" if it can.
static func problem(sim: Colony, ring: Rect2i) -> String:
	if not standing(sim).is_empty():
		return "You have a palisade already."
	if mini(ring.size.x, ring.size.y) < W.WALL_LEAST:
		return "That is too small. Drag right round what you want to keep safe."
	if maxi(ring.size.x, ring.size.y) > W.WALL_MOST:
		return "That is too long to build, or to hold."
	for cell in edge(ring):
		if not sim.map.is_explored(cell):
			return "Nobody has been there yet."
		var there := sim.building_at(cell)
		if there != null:
			return "It would run through the %s." % there.title().to_lower()
	if WorldMap.distance(sim.map.town, ring.get_center()) < B.TOWN_KEEPS + W.WALL_LEAST:
		return "This is your neighbors' land."
	var made := plan(sim, ring)
	if made.gates.is_empty():
		return "There is no good place for a gate."
	# Everything has to be somewhere people can still get to.
	var from := Tasks.gathering_cell(sim)
	if made.posts.has(from):
		return "It would run through your camp."
	var before := sim.map.reached_from(from, [] as Array[Vector2i])
	var after := sim.map.reached_from(from, made.posts)
	for building in sim.buildings:
		var beside := sim.map.cells_beside(building.rect())
		var was := beside.any(func(cell: Vector2i) -> bool: return before[WorldMap.index_of(cell)] == 0)
		if was and beside.all(func(cell: Vector2i) -> bool: return after[WorldMap.index_of(cell)] != 0):
			return "It would cut off the %s." % building.title().to_lower()
	if before[WorldMap.index_of(sim.map.town)] == 0 and after[WorldMap.index_of(sim.map.town)] != 0:
		return "There would be no way out into the country."
	return ""


## Starts on it. Any trees along the line are felled, and go into the wall.
static func raise(sim: Colony, ring: Rect2i, workers: Array[int]) -> String:
	var wrong := problem(sim, ring)
	if wrong == "" and Construction.waits_for(sim, Defs.PALISADE) != Defs.Unlock.NONE:
		wrong = "That can't be built yet."
	if wrong == "":
		wrong = Construction.start_problem(sim, plan(sim, ring), workers, [] as Array[Vector2i])
	if wrong != "":
		return wrong
	var made := plan(sim, ring)
	made.id = sim.next_building_id
	sim.next_building_id += 1
	sim.buildings.append(made)
	for cell in made.posts + made.gates:
		if sim.map.trees.has(cell):
			sim.map.fell_tree(cell)
		sim.map.clear_stumps(Rect2i(cell, Vector2i.ONE))
	sim.revision += 1
	return preload("res://scripts/sim/crews.gd").send_workers(sim, made.id, workers)


## Those there are, finished or not: none, or one.
static func standing(sim: Colony) -> Array[Building]:
	return sim.buildings.filter(func(each: Building) -> bool: return each.kind == Defs.PALISADE)


## The one that keeps people out, or null.
static func finished(sim: Colony) -> Building:
	for each in standing(sim):
		if each.done:
			return each
	return null


## How many of its posts are up.
static func posts_up(made: Building) -> int:
	return made.posts.size() if made.done else int(made.progress() * made.posts.size())


## Whether something built here would stand in the way of the wall, or block a gate.
static func is_in_the_way(made: Building, rect: Rect2i) -> bool:
	if made.dismantling:
		return false
	if made.posts.any(func(cell: Vector2i) -> bool: return rect.has_point(cell)):
		return true
	return made.gates.any(func(cell: Vector2i) -> bool:
		var out := outward(made.ring, cell)
		return rect.has_point(cell) or rect.has_point(cell + out) or rect.has_point(cell - out)
	)


## Whether someone is inside it. The wall itself is not.
static func holds(made: Building, cell: Vector2i) -> bool:
	return made.ring.grow(-1).has_point(cell)


## The ground inside that people can get to.
static func ground(sim: Colony, made: Building) -> Array[Vector2i]:
	var into := made.gates[0] - outward(made.ring, made.gates[0])
	return WorldMap.cells_in(made.ring.grow(-1)).filter(func(cell: Vector2i) -> bool: return sim.map.is_walkable(cell) and sim.map.reachable(into, cell))


## Where a builder stands: by the part of it that is going up now, on the inside if they can.
static func work_cell(sim: Colony, settler: Settler, made: Building) -> Vector2i:
	var place := maxi(0, sim.workers_at(made.id).find(settler.id))
	var part := made.posts[clampi(int(made.progress() * made.posts.size()) + place / 2, 0, made.posts.size() - 1)]
	var out := outward(made.ring, part)
	for spot: Vector2i in [part - out, part + out, part - out * 2, part]:
		if sim.map.is_walkable(spot) and sim.map.reachable(settler.cell(), spot):
			return spot
	for spot in sim.map.cells_beside(Rect2i(part, Vector2i.ONE)):
		if sim.map.reachable(settler.cell(), spot):
			return spot
	return Colony.NOWHERE


## Nobody walks through it once it is up. Whoever stands in the way steps inside.
static func close(sim: Colony, made: Building) -> void:
	sim.map.set_solid(made.posts, true)
	for settler in sim.settlers:
		if made.posts.has(settler.cell()):
			settler.pos = Vector2(_beside(sim, made, settler.cell()))
			settler.path.clear()
			Tasks.replan(sim, settler)


static func _beside(sim: Colony, made: Building, cell: Vector2i) -> Vector2i:
	for reach in range(1, 6):
		for way: Vector2i in [-outward(made.ring, cell), outward(made.ring, cell)]:
			if sim.map.is_walkable(cell + way * reach):
				return cell + way * reach
	return made.gates[0]


## When it is taken down.
static func open_up(sim: Colony, made: Building) -> void:
	sim.map.set_solid(made.posts + made.gates, false)


static func shut_gates(sim: Colony, made: Building, is_shut: bool) -> void:
	sim.map.set_solid(made.gates, is_shut)
	sim.revision += 1


## The ledge inside the wall, where people can stand to shoot over it.
static func firing_steps(sim: Colony, made: Building) -> Array[Vector2i]:
	var found: Array[Vector2i] = []
	for cell in made.posts:
		var spot := cell - outward(made.ring, cell)
		if holds(made, spot) and sim.map.is_walkable(spot) and not found.has(spot):
			found.append(spot)
	return found


## What an area would hold, for the player to weigh up before it is built.
static func inside(sim: Colony, ring: Rect2i) -> Array[Building]:
	return sim.buildings.filter(func(each: Building) -> bool: return each.kind != Defs.PALISADE and ring.encloses(each.rect()))


static func outside(sim: Colony, ring: Rect2i) -> Array[Building]:
	return sim.buildings.filter(func(each: Building) -> bool: return each.kind != Defs.PALISADE and not ring.encloses(each.rect()))
