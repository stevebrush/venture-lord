extends RefCounted
## Walls of upright logs, and the gates in them. The player draws a wall from corner to corner,
## as long and with as many corners as they like, and each stretch drawn is one Building with a
## crew of its own. Walls join up with others that they touch, and with water and bluffs. What they shut
## in between them is worked out in forts.gd. The palisade at Jamestown was about fourteen feet
## high, of logs set side by side in a trench, with three sides at first and five by 1609.
##
## A wall has its `corners`, the cells that its `posts` stand in, and its `gates`, by which
## everyone goes in and out. They only ever stand shut in a fight. A gate can be drawn with the wall,
## or cut into one later: that is a site of its own until it is hung, and then part of the wall.

const B := preload("res://scripts/sim/balance.gd")
const Building := preload("res://scripts/sim/building.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Construction := preload("res://scripts/sim/construction.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Forts := preload("res://scripts/sim/forts.gd")
const Settler := preload("res://scripts/sim/settler.gd")
const Tasks := preload("res://scripts/sim/tasks.gd")
const W := preload("res://scripts/sim/war_balance.gd")
const WorldMap := preload("res://scripts/sim/world_map.gd")

const NEEDS_GATE := "Nobody could get in or out. Click on the wall to put a gate in it."


## One cell's worth of a wall.
class Piece:
	var cell := Vector2i.ZERO
	var at := Vector2.ZERO  ## Where the line runs through it.
	var along := Vector2.RIGHT  ## Which way the line goes.
	var long := 1.0  ## In cells. It is more than one where the line is aslant.
	var is_corner := false
	var is_end := false


## A wall drawn through these corners, a piece for each cell. If it comes back to where it
## started, it goes right round.
static func pieces(corners: Array[Vector2i]) -> Array[Piece]:
	var line: Array[Piece] = []
	var seen: Dictionary[Vector2i, bool] = {}
	for i in corners.size() - 1:
		var from := corners[i]
		var way := corners[i + 1] - from
		var count := maxi(absi(way.x), absi(way.y))
		for j in range(0 if i == 0 else 1, count + 1):
			var piece := Piece.new()
			piece.cell = from + Vector2i(floori((2 * way.x * j + count) / float(2 * count)), floori((2 * way.y * j + count) / float(2 * count)))
			if seen.has(piece.cell):
				continue
			seen[piece.cell] = true
			piece.at = Vector2(from) + Vector2(way) * j / count
			piece.along = Vector2(way).normalized()
			piece.long = Vector2(way).length() / count
			piece.is_corner = j == count
			line.append(piece)
	if not line.is_empty():
		var is_round := corners.size() > 2 and corners[0] == corners[-1]
		line[0].is_corner = is_round
		if not is_round:
			line[0].is_end = true
			line[-1].is_end = true
			line[-1].is_corner = false
	return line


## Whether it is a wall, or a gate that is being put into one.
static func is_part(building: Building) -> bool:
	return building.kind in [Defs.PALISADE, Defs.GATE]


## Every wall there is, finished or not.
static func standing(sim: Colony) -> Array[Building]:
	return sim.buildings.filter(func(each: Building) -> bool: return each.kind == Defs.PALISADE)


## The wall that has a post or gate here, or null.
static func wall_at(sim: Colony, cell: Vector2i) -> Building:
	for each in standing(sim):
		if each.posts.has(cell) or each.gates.has(cell):
			return each
	return null


# --- Drawing one -------------------------------------------------------------


## The wall as it would be. It isn't in the colony yet. Leave out `gates` to have some put
## where people would need them, if it would shut anything in.
static func plan(sim: Colony, corners: Array[Vector2i], gates: Variant = null) -> Building:
	var made := Building.new()
	made.kind = Defs.PALISADE
	made.corners = corners.duplicate()
	for piece in pieces(corners):
		if sim.map.in_bounds(piece.cell) and sim.map.is_walkable(piece.cell) and wall_at(sim, piece.cell) == null:
			made.posts.append(piece.cell)
	if gates != null:
		for cell: Vector2i in gates:
			add_gate(made, cell)
	elif not made.posts.is_empty():
		_suggest_gates(sim, made)
	made.cell = made.posts[made.posts.size() / 2] if not made.posts.is_empty() else (corners[0] if not corners.is_empty() else Vector2i.ZERO)
	measure(made)
	return made


static func add_gate(made: Building, cell: Vector2i) -> void:
	if made.posts.has(cell):
		made.posts.erase(cell)
		made.gates.append(cell)


## Puts a gate in a wall that is only drawn, or takes it out again.
static func turn_gate(sim: Colony, made: Building, cell: Vector2i) -> Building:
	var gates := made.gates.duplicate()
	if gates.has(cell):
		gates.erase(cell)
	else:
		gates.append(cell)
	return plan(sim, made.corners, gates)


## What it costs goes by how long it is.
static func measure(made: Building) -> void:
	var there := length(made)
	made.own = Defs.DEFS[Defs.PALISADE].duplicate()
	made.own["timber"] = maxi(1, ceili(there / W.CELLS_A_LOAD))
	made.own["work"] = maxi(1, roundi(there * W.WALL_WORK))


## In cells, with its gates.
static func length(made: Building) -> float:
	var total := 0.0
	for piece in pieces(made.corners):
		if made.posts.has(piece.cell) or made.gates.has(piece.cell):
			total += piece.long
	return total


## Whether a gate could be hung in this cell of a wall: with somewhere to walk on both sides,
## and not at a corner or beside another gate.
static func takes_gate(sim: Colony, made: Building, cell: Vector2i) -> bool:
	for other in made.gates:
		if other != cell and maxi(absi(other.x - cell.x), absi(other.y - cell.y)) <= 1:
			return false
	for piece in pieces(made.corners):
		if piece.cell == cell:
			return not piece.is_corner and not piece.is_end and not _side(sim, made, piece, 1).is_empty() and not _side(sim, made, piece, -1).is_empty()
	return false


## The cells right beside a piece, on one side of the line, that can be walked on.
static func _side(sim: Colony, made: Building, piece: Piece, side: int) -> Array[Vector2i]:
	var found: Array[Vector2i] = []
	for step in WorldMap.ORTHOGONAL:
		var spot := piece.cell + step
		var far := (Vector2(spot) - piece.at).dot(piece.along.orthogonal()) * side
		if far > 0.3 and sim.map.is_walkable(spot) and not made.posts.has(spot) and sim.building_at(spot) == null:
			found.append(spot)
	return found


## Gates where the ways that people go now would run into the wall, if it would shut anything
## in or out.
static func _suggest_gates(sim: Colony, made: Building) -> void:
	if not seals(sim, made):
		_join_yards(sim, made)
		return
	var from := Tasks.gathering_cell(sim)
	var goals: Array[Vector2i] = [sim.map.town, sim.map.landing]
	for each in sim.buildings:
		if not is_part(each):
			var beside := sim.map.cells_beside(each.rect())
			if not beside.is_empty():
				goals.append(beside[0])
		if each.kind == Defs.LUMBER_CAMP:  # Woodcutters go out more than anyone.
			var trees := sim.map.marked.keys().filter(func(cell: Vector2i) -> bool: return sim.map.marked[cell] == each.id)
			if not trees.is_empty():
				trees.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
					return (a - each.cell).length_squared() < (b - each.cell).length_squared())
				goals.append(trees[-1])
	var fits := made.posts.filter(func(cell: Vector2i) -> bool: return takes_gate(sim, made, cell))
	for goal in goals:
		if made.gates.size() >= W.GATES_MOST:
			break
		for cell in sim.map.find_path(from, goal):
			if made.gates.has(cell):
				break
			if made.posts.has(cell):
				_gate_near(made, fits, cell)
				break
	for attempt in W.GATES_MOST:  # There may be nothing in it that anyone goes to yet.
		var lost: Dictionary[Vector2i, bool] = {}
		for cell in _cut_off(sim, made):
			lost[cell] = true
		var between := fits.filter(func(cell: Vector2i) -> bool:  # Not all of it need be one place.
			var beside := WorldMap.ORTHOGONAL.map(func(step: Vector2i) -> bool: return lost.has(cell + step))
			return made.posts.has(cell) and beside.has(true) and takes_gate(sim, made, cell)
		)
		if between.is_empty() or made.gates.size() >= W.GATES_MOST:
			break
		_gate_near(made, between, from, true)
	while made.gates.size() < W.GATES_MOST:  # And so that nobody has far to go round, whatever side he works on.
		var best := Colony.NOWHERE
		var most := W.GATES_APART
		for cell: Vector2i in fits:
			var gap := made.gates.map(func(gate: Vector2i) -> float: return WorldMap.distance(gate, cell)).min() as float
			if made.posts.has(cell) and gap > most:
				most = gap
				best = cell
		if best == Colony.NOWHERE:
			return
		add_gate(made, best)


## A gate between two yards that this wall would make out of one, so that people can fall back
## from the larger to the smaller.
static func _join_yards(sim: Colony, made: Building) -> void:
	var land := Forts.lay_with(sim, made)
	if land.yards.size() < 2:
		return
	for piece in pieces(made.corners):
		var sides: Array[int] = []
		for side: int in [1, -1]:
			for cell in _side(sim, made, piece, side):
				sides.append(land.yard_at(cell))
				break
		if sides.size() == 2 and sides[0] != sides[1] and not sides.has(Forts.OUTSIDE) and takes_gate(sim, made, piece.cell):
			add_gate(made, piece.cell)
			return


static func _gate_near(made: Building, fits: Array, cell: Vector2i, whatever := false) -> void:
	var best := Colony.NOWHERE
	for each: Vector2i in fits:
		if made.posts.has(each) and (best == Colony.NOWHERE or WorldMap.distance(each, cell) < WorldMap.distance(best, cell)):
			best = each
	if best == Colony.NOWHERE:
		return
	if whatever or not made.gates.any(func(other: Vector2i) -> bool: return WorldMap.distance(other, best) < W.GATES_APART):
		add_gate(made, best)


## Whether it would leave people with no way to somewhere that they can get to now.
static func seals(sim: Colony, made: Building) -> bool:
	return not _cut_off(sim, made).is_empty()


## Ground that nobody could get to any more, or none if it is only a scrap of it.
static func _cut_off(sim: Colony, made: Building) -> Array[Vector2i]:
	var others: Array[Vector2i] = []
	for each in standing(sim):
		if not each.done and not each.dismantling:
			others.append_array(each.posts)
	var from := Tasks.gathering_cell(sim)
	var before := sim.map.reached_from(from, others)
	var after := sim.map.reached_from(from, others + made.posts)
	var lost: Array[Vector2i] = []
	for i in before.size():
		if before[i] == 0 and after[i] != 0:
			var cell := Vector2i(i % WorldMap.SIZE, i / WorldMap.SIZE)
			if not made.posts.has(cell):
				lost.append(cell)
	if lost.size() >= W.YARD_LEAST:
		return lost
	for building in sim.buildings:
		var beside := sim.map.cells_beside(building.rect())
		if beside.any(func(cell: Vector2i) -> bool: return before[WorldMap.index_of(cell)] == 0) and beside.all(func(cell: Vector2i) -> bool: return after[WorldMap.index_of(cell)] != 0):
			return beside
	return [] as Array[Vector2i]


## Why it can't go here, or "" if it can.
static func problem(sim: Colony, made: Building) -> String:
	if made.posts.size() + made.gates.size() < 2:
		return "Click where it should go to, and on from there."
	if made.posts.size() > W.WALL_MOST:
		return "That is too much for one crew. Build it in shorter stretches."
	for piece in pieces(made.corners):
		if not sim.map.in_bounds(piece.cell):
			return "That's off the edge of the map."
		if not sim.map.is_explored(piece.cell):
			return "Nobody has been there yet."
		var there := sim.building_at(piece.cell)
		if there != null and not is_part(there):
			return "It would run through the %s." % there.title().to_lower()
		if WorldMap.distance(sim.map.town, piece.cell) < B.TOWN_KEEPS:
			return "This is your neighbors' land."
	if made.posts.has(Tasks.gathering_cell(sim)):
		return "It would run through your camp."
	return NEEDS_GATE if seals(sim, made) else ""


# --- Building it -------------------------------------------------------------


## Starts on it. Any trees along the line are felled, and go into the wall.
static func raise(sim: Colony, corners: Array[Vector2i], gates: Array[Vector2i], workers: Array[int]) -> String:
	var made := plan(sim, corners, gates)
	var wrong := problem(sim, made)
	if wrong == "" and not gates.all(func(cell: Vector2i) -> bool: return made.gates.has(cell) and takes_gate(sim, made, cell)):
		wrong = "A gate won't fit there."
	if wrong == "" and Construction.waits_for(sim, Defs.PALISADE) != Defs.Unlock.NONE:
		wrong = "That can't be built yet."
	if wrong == "":
		wrong = Construction.start_problem(sim, made, workers, [] as Array[Vector2i])
	if wrong != "":
		return wrong
	made.id = sim.next_building_id
	sim.next_building_id += 1
	for other in standing(sim):
		made.number = maxi(made.number, other.number + 1)
	sim.buildings.append(made)
	for cell in made.posts + made.gates:
		if sim.map.trees.has(cell):
			sim.map.fell_tree(cell)
		sim.map.clear_stumps(Rect2i(cell, Vector2i.ONE))
	sim.revision += 1
	return preload("res://scripts/sim/crews.gd").send_workers(sim, made.id, workers)


## How many of its posts are up.
static func posts_up(made: Building) -> int:
	return made.posts.size() if made.done else int(made.progress() * made.posts.size())


## Whether something built here would stand in the way of the wall, or block a gate.
static func is_in_the_way(made: Building, rect: Rect2i) -> bool:
	if made.dismantling:
		return false
	return made.posts.any(rect.has_point) or made.gates.any(rect.grow(1).has_point)


## Where a builder stands: by the part of it that is going up now, on the side toward the camp.
static func work_cell(sim: Colony, settler: Settler, made: Building) -> Vector2i:
	var place := maxi(0, sim.workers_at(made.id).find(settler.id))
	var part := made.posts[clampi(int(made.progress() * made.posts.size()) + place / 2, 0, made.posts.size() - 1)]
	var camp := Tasks.gathering_cell(sim)
	var here := settler.cell()
	var best := Colony.NOWHERE
	for step in Forts.ROUND:
		var spot := part + step
		if sim.map.is_walkable(spot) and sim.map.reachable(here, spot) and not made.posts.has(spot):
			if best == Colony.NOWHERE or WorldMap.distance(spot, camp) < WorldMap.distance(best, camp):
				best = spot
	return best


## Nobody walks through it once it is up. Whoever is in the way, or would be left in some
## corner with no way out, steps to where they can get about.
static func close(sim: Colony, made: Building) -> void:
	var camp := Tasks.gathering_cell(sim)
	var free := sim.settlers.filter(func(each: Settler) -> bool: return each.site >= 0 and sim.map.reachable(camp, each.cell()))
	sim.map.set_solid(made.posts, true)
	sim.war.lay = null
	for settler: Settler in free:
		if not sim.map.reachable(camp, settler.cell()):
			settler.pos = Vector2(_free_cell(sim, settler.cell(), camp))
			settler.path.clear()
			Tasks.replan(sim, settler)


static func _free_cell(sim: Colony, from: Vector2i, camp: Vector2i) -> Vector2i:
	for reach in range(1, 9):
		for cell in WorldMap.cells_in(Rect2i(from, Vector2i.ONE).grow(reach)):
			if sim.map.is_walkable(cell) and sim.map.reachable(camp, cell):
				return cell
	return camp


## When it is taken down. A gate that was to go into it is given up.
static func open_up(sim: Colony, made: Building) -> void:
	for site: Building in sim.buildings.duplicate():
		if site.kind == Defs.GATE and made.posts.has(site.cell):
			preload("res://scripts/sim/crews.gd").release(sim, site)
			sim.buildings.erase(site)
	sim.map.set_solid(made.posts + made.gates, false)
	sim.war.lay = null


## Shuts gates, or opens them again.
static func shut(sim: Colony, gates: Array[Vector2i], is_shut: bool) -> void:
	sim.map.set_solid(gates, is_shut)
	sim.revision += 1


# --- Gates in a wall that stands already -------------------------------------


## The post that someone means by pointing here, if there is one close by.
static func post_near(sim: Colony, cell: Vector2i) -> Vector2i:
	var best := cell
	var least := 2.3
	for each in standing(sim):
		for post in each.posts:
			var gap := WorldMap.distance(post, cell)
			if gap < least and takes_gate(sim, each, post):
				least = gap
				best = post
	return best


static func gate_problem(sim: Colony, cell: Vector2i) -> String:
	var wall := wall_at(sim, cell)
	if wall == null or wall.dismantling:
		return "A gate goes in a palisade."
	if wall.gates.has(cell) or sim.building_at(cell) != null and sim.building_at(cell).kind == Defs.GATE:
		return "There is a gate there already."
	return "" if takes_gate(sim, wall, cell) else "A gate won't fit there."


## The gate is hung, and is part of the wall from now on.
static func hang_gate(sim: Colony, wall: Building, cell: Vector2i) -> void:
	add_gate(wall, cell)
	if wall.done:
		sim.map.set_solid([cell] as Array[Vector2i], false)
		sim.war.lay = null
	sim.revision += 1
