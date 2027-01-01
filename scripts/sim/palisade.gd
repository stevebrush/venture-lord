extends RefCounted
## Palisades: logs set on end in a trench, in a line through as many corners as the player likes. A
## wall can go right round, or only across a gap. A corner can have a bulwark on it, a round
## platform that stands out from the wall, and men there with matchlocks keep anyone from climbing
## the wall for some way along it on both sides: see cover(). Gates go anywhere between corners.
##
## The people building one take whatever lumber there is to spare, and put it up a cell at
## a time, so it can be planned long before it can be paid for. What is up is kept cell by cell
## (Building.up), and changing a wall is no more than changing what is wanted: what no longer
## belongs is pulled down first, and then what is missing goes up.

const Approach := preload("res://scripts/sim/approach.gd")
const B := preload("res://scripts/sim/balance.gd")
const Building := preload("res://scripts/sim/building.gd")
const Claims := preload("res://scripts/sim/claims.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Construction := preload("res://scripts/sim/construction.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Hauling := preload("res://scripts/sim/hauling.gd")
const Hogs := preload("res://scripts/sim/hogs.gd")
const Settler := preload("res://scripts/sim/settler.gd")
const Tasks := preload("res://scripts/sim/tasks.gd")
const W := preload("res://scripts/sim/war_balance.gd")
const Winter := preload("res://scripts/sim/winter.gd")
const WorldMap := preload("res://scripts/sim/world_map.gd")

## What a cell of a wall is.
enum Part { NONE, POST, GATE, BULWARK }
## What is in each entry of Building.up. Places are in hundredths of a cell, and the angle in degrees.
enum Up { PART, X, Y, ANGLE, LONG, IS_CORNER }

const NEEDS_GATE := "Nobody could get in or out. Click on the wall to put a gate in it."
const NEEDS_ANOTHER := "There is still ground that nobody could get to. Click on the wall to add a gate that leads there."


## One cell's worth of a wall.
class Piece:
	var cell := Vector2i.ZERO
	var at := Vector2.ZERO  ## Where the line runs through it.
	var along := Vector2.RIGHT  ## Which way the line goes.
	var long := 1.0  ## In cells. It is more than one where the line is aslant.
	var side := 0  ## Which stretch between two corners it is in, from 0.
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
			piece.side = i
			piece.is_corner = j == count
			line.append(piece)
	if not line.is_empty():
		line[0].is_corner = true
		if not is_round(corners):
			line[0].is_end = true
			line[-1].is_end = true
	return line


static func is_round(corners: Array[Vector2i]) -> bool:
	return corners.size() > 3 and corners[0] == corners[-1]


## Whether it belongs to a wall.
static func is_part(building: Building) -> bool:
	return building.kind in [Defs.PALISADE, Defs.BULWARK]


## Every wall there is, finished or not.
static func standing(sim: Colony) -> Array[Building]:
	return sim.buildings.filter(func(each: Building) -> bool: return each.kind == Defs.PALISADE)


## The wall that this cell is part of, or will be, or null. Leaves out the one with the id `besides`.
static func wall_at(sim: Colony, cell: Vector2i, besides := 0) -> Building:
	for each in standing(sim):
		if each.id != besides and (each.up.has(cell) or part_at(each, cell) != Part.NONE):
			return each
	return null


## What a cell is meant to be.
static func part_at(made: Building, cell: Vector2i) -> Part:
	if made.bulwarks.has(cell):
		return Part.BULWARK
	if made.gates.has(cell):
		return Part.GATE
	return Part.POST if made.posts.has(cell) else Part.NONE


static func is_up(made: Building, cell: Vector2i, part := Part.NONE) -> bool:
	return made.up.has(cell) and (part == Part.NONE or made.up[cell][Up.PART] == part)


## Everything that is meant to be there.
static func cells(made: Building) -> Array[Vector2i]:
	return made.posts + made.gates + made.bulwarks


## The bulwark that stands here, or null. The wall itself also counts as being at its first corner.
static func bulwark_at(sim: Colony, cell: Vector2i) -> Building:
	for each in sim.buildings:
		if each.kind == Defs.BULWARK and each.cell == cell:
			return each
	return null


# --- Drawing one -------------------------------------------------------------


## The wall as it would be. It isn't in the colony yet. `edits` is the id of the one that it would
## change, or 0.
static func plan(sim: Colony, corners: Array[Vector2i], gates: Array[Vector2i] = [], bulwarks: Array[Vector2i] = [], edits := 0) -> Building:
	var made := Building.new()
	made.kind = Defs.PALISADE
	made.corners = corners.duplicate()
	made.edits = edits
	var old := sim.building_by_id(edits)
	if old != null:
		made.number = old.number
		made.up = old.up.duplicate(true)
		made.delivered = old.delivered
		made.halves = old.halves
	for piece in pieces(corners):
		if not sim.map.in_bounds(piece.cell) or wall_at(sim, piece.cell, edits) != null:
			continue
		if piece.is_corner and bulwarks.has(piece.cell):
			made.bulwarks.append(piece.cell)
		else:
			made.posts.append(piece.cell)
	for cell in gates:
		if takes_gate(sim, made, cell):
			made.posts.erase(cell)
			made.gates.append(cell)
	made.cell = made.posts[made.posts.size() / 2] if not made.posts.is_empty() else (corners[0] if not corners.is_empty() else Vector2i.ZERO)
	measure(made)
	return made


## Works out what is still to be done, and what that costs.
static func measure(made: Building) -> void:
	made.falling.clear()
	made.rising.clear()
	for cell in made.up:
		if part_at(made, cell) != made.up[cell][Up.PART]:
			made.falling.append(cell)
	var halves := 0
	var work := 0
	for cell in made.falling:
		work += W.WALL_WORK[made.up[cell][Up.PART]] / B.TEARS_DOWN
	for piece in pieces(made.corners):
		var part := part_at(made, piece.cell)
		if part != Part.NONE and not is_up(made, piece.cell, part):
			made.rising.append(piece.cell)
			halves += W.HALF_LOADS[part]
			work += W.WALL_WORK[part]
	made.own = Defs.DEFS[Defs.PALISADE].duplicate()
	made.own["timber"] = maxi(0, ceili((halves - made.halves) / 2.0))
	made.own["work"] = maxi(1, work)


## In cells.
static func length(made: Building) -> float:
	var total := 0.0
	for piece in pieces(made.corners):
		if part_at(made, piece.cell) != Part.NONE:
			total += piece.long
	return total


## How much of it is as it should be, from 0 to 1.
static func progress(made: Building) -> float:
	var there := made.up.size() - made.falling.size()
	return there / float(maxi(1, there + made.falling.size() + made.rising.size()))


## Whether a gate could be hung in this cell of a wall: with somewhere to walk on both sides,
## and not beside another gate, or so close to a corner that there is no room for a bulwark.
static func takes_gate(sim: Colony, made: Building, cell: Vector2i) -> bool:
	if part_at(made, cell) not in [Part.POST, Part.GATE]:
		return false
	for other in made.gates:
		if other != cell and maxi(absi(other.x - cell.x), absi(other.y - cell.y)) <= 1:
			return false
	var line := pieces(made.corners)
	for i in line.size():
		if line[i].cell == cell:
			var piece := line[i]
			for j in line.size():
				var gap := absi(j - i)
				if is_round(made.corners):
					gap = mini(gap, line.size() - gap)
				if gap < W.GATE_CLEAR and line[j].is_corner:
					return false
			return not _side(sim, made, piece, 1).is_empty() and not _side(sim, made, piece, -1).is_empty()
	return false


## The cells right beside a piece, on one side of the line, that can be walked on.
static func _side(sim: Colony, made: Building, piece: Piece, side: int) -> Array[Vector2i]:
	var found: Array[Vector2i] = []
	for step in WorldMap.ORTHOGONAL:
		var spot := piece.cell + step
		var far := (Vector2(spot) - piece.at).dot(piece.along.orthogonal()) * side
		if far > 0.3 and _is_ground(sim, spot) and part_at(made, spot) == Part.NONE and sim.building_at(spot) == null:
			found.append(spot)
	return found


## Whether it could be walked on if there were no wall there.
static func _is_ground(sim: Colony, cell: Vector2i) -> bool:
	return sim.map.is_walkable(cell) or wall_at(sim, cell) != null


## The part of a wall that someone means by pointing here where a gate would fit, or NOWHERE.
static func gate_near(sim: Colony, made: Building, cell: Vector2i, within := 2.3) -> Vector2i:
	var best := Colony.NOWHERE
	var least := within
	for part: Vector2i in made.posts:
		var gap := WorldMap.distance(part, cell)
		if gap < least and takes_gate(sim, made, part):
			least = gap
			best = part
	return best


## The place for a gate that is nearest to here, of those that would open a way to the most ground that
## the wall now cuts off. NOWHERE if there is none, or if it cuts off nothing.
static func gate_through(sim: Colony, made: Building, cell: Vector2i) -> Vector2i:
	var most := 0
	var best := Colony.NOWHERE
	var line := pieces(made.corners)
	var home := sim.map.reached_from(Tasks.gathering_cell(sim), _solid(sim, made))
	for part in shut_off(sim, made):
		if part.size() < most:
			continue
		var least := INF
		for piece in line:
			if not made.posts.has(piece.cell):
				continue
			var sides: Array[Array] = [_side(sim, made, piece, 1), _side(sim, made, piece, -1)]
			for i in 2:
				if not sides[i].any(func(each: Vector2i) -> bool: return part.has(WorldMap.index_of(each))) or not sides[1 - i].any(func(each: Vector2i) -> bool: return home[WorldMap.index_of(each)] == 0):
					continue
				if (part.size() > most or WorldMap.distance(piece.cell, cell) < least) and takes_gate(sim, made, piece.cell):
					most = part.size()
					least = WorldMap.distance(piece.cell, cell)
					best = piece.cell
	return best


## Everything that nobody could walk through with this wall up, gates left out.
static func _solid(sim: Colony, made: Building) -> Array[Vector2i]:
	return _others(sim, made) + made.posts + made.bulwarks


static func _others(sim: Colony, made: Building) -> Array[Vector2i]:
	var others: Array[Vector2i] = []
	for each in standing(sim):
		if not each.dismantling and each.id != made.edits:
			others.append_array(each.posts + each.bulwarks)
	return others


## Each piece of ground that people can get to now and couldn't with this wall up, as its cells by index.
## Bits of bank with nothing on them don't count.
static func shut_off(sim: Colony, made: Building) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	var from := Tasks.gathering_cell(sim)
	var solid := _solid(sim, made)
	var before := sim.map.reached_from(from, _others(sim, made))
	var after := sim.map.reached_from(from, solid)
	for cell in solid:
		after[WorldMap.index_of(cell)] = 0
	for i in before.size():
		if before[i] != 0 or after[i] == 0:
			continue
		var there := sim.map.reached_from(Vector2i(i % WorldMap.SIZE, i / WorldMap.SIZE), solid)
		var part := {}
		for j in range(i, there.size()):
			if there[j] == 0:
				part[j] = true
				after[j] = 0
		if part.size() >= W.SCRAP or sim.buildings.any(func(each: Building) -> bool:
			return not is_part(each) and sim.map.cells_beside(each.rect()).any(func(cell: Vector2i) -> bool: return part.has(WorldMap.index_of(cell)))
		):
			found.append(part)
	return found


## Whether it would leave people with no way to somewhere that they can get to now.
static func seals(sim: Colony, made: Building) -> bool:
	return not shut_off(sim, made).is_empty()


## The parts of it that can't be where they are, with why.
static func wrong(sim: Colony, made: Building) -> Dictionary[Vector2i, String]:
	var found: Dictionary[Vector2i, String] = {}
	var camp := Tasks.gathering_cell(sim)
	var kept := sim.buildings.filter(func(each: Building) -> bool: return not is_part(each) and each.def()["covered"])
	for piece in pieces(made.corners):
		var cell := piece.cell
		if not sim.map.in_bounds(cell):
			found[cell] = "That's off the edge of the map."
			continue
		if made.up.has(cell):  # It has been good enough so far.
			continue
		var there := sim.building_at(cell)
		var beside := kept.filter(func(each: Building) -> bool: return each.rect().grow(1).has_point(cell) if made.bulwarks.has(cell) else made.gates.has(cell) and is_beside(each.rect(), cell))
		if not sim.map.is_explored(cell):
			found[cell] = "Nobody has been there yet."
		elif sim.map.is_water(cell):
			found[cell] = "It can't stand in the water."
		elif sim.map.slope_at(cell) >= B.STEEP:
			found[cell] = "It can't go up a bluff."
		elif there != null and not is_part(there):
			found[cell] = "It would run through the %s." % there.title().to_lower()
		elif Hogs.at_work_in(sim, Rect2i(cell, Vector2i.ONE)) != null:
			found[cell] = "The hogs are still at work here."
		elif not beside.is_empty():
			found[cell] = "Leave room to walk round the %s." % beside[0].title().to_lower()
		elif WorldMap.distance(sim.map.town, cell) < B.TOWN_KEEPS:
			found[cell] = "This is your neighbors' land."
		elif cell == camp and made.posts.has(cell):
			found[cell] = "It would run through your camp."
	for i in made.corners.size() - 1:
		for j in range(i + 2, made.corners.size() - 1):
			if i == 0 and j == made.corners.size() - 2 and is_round(made.corners):
				continue
			var meets: Variant = Geometry2D.segment_intersects_segment(made.corners[i], made.corners[i + 1], made.corners[j], made.corners[j + 1])
			if meets != null:
				found[Vector2i((meets as Vector2).round())] = "It would run through itself."
	return found


## The parts still to be put up that have a tree in the way. It is cut down when they begin, and its
## lumber is lost: see _clear_way().
static func in_trees(sim: Colony, made: Building) -> Array[Vector2i]:
	return made.rising.filter(func(cell: Vector2i) -> bool: return sim.map.trees.has(cell))


## The next cell of it to be put up, or NOWHERE.
static func next_up(made: Building) -> Vector2i:
	return Colony.NOWHERE if made.rising.is_empty() else made.rising[0]


## Why it can't go here, or "" if it can.
static func problem(sim: Colony, made: Building) -> String:
	if made.corners.size() < 2 or cells(made).size() < 2:
		return "Click where it should go to, and on from there."
	if cells(made).size() > W.WALL_MOST:
		return "That is more wall than anyone could ever build."
	var bad := wrong(sim, made)
	if not bad.is_empty():
		return bad.values()[0]
	return "" if not seals(sim, made) else NEEDS_GATE if made.gates.is_empty() else NEEDS_ANOTHER


# --- Who keeps people off it -------------------------------------------------


## The parts of a wall that nobody can climb, as men at a bulwark would shoot them. `reaches` gives
## how far along the wall that is, in cells each way, for the cell of each bulwark.
static func cover(made: Building, reaches: Callable) -> Dictionary[Vector2i, bool]:
	var line := pieces(made.corners)
	var places: Array[float] = []
	var far := 0.0
	for piece in line:
		places.append(far)
		far += piece.long
	var found: Dictionary[Vector2i, bool] = {}
	for i in line.size():
		if not made.bulwarks.has(line[i].cell):
			continue
		var reach: float = reaches.call(line[i].cell)
		if reach <= 0.0:
			continue
		for j in line.size():
			var gap := absf(places[j] - places[i])
			if is_round(made.corners):
				gap = minf(gap, far - gap)
			if gap <= reach:
				found[line[j].cell] = true
	return found


## The parts of a wall that nobody could climb even with no bulwark near, as there is nowhere to stand on one side of
## it: it runs along the water, or leaves only a scrap of bank there. `land` is how it lies with this wall up.
static func beyond_reach(sim: Colony, made: Building, land: Approach.Lay) -> Dictionary[Vector2i, bool]:
	var found: Dictionary[Vector2i, bool] = {}
	for piece in pieces(made.corners):
		if part_at(made, piece.cell) == Part.NONE:
			continue
		var stands := [false, false]
		for step in Approach.ROUND:
			var spot := piece.cell + step
			var far := (Vector2(spot) - piece.at).dot(piece.along.orthogonal())
			if absf(far) > 0.3 and WorldMap.WHOLE.has_point(spot) and sim.map.is_ground(spot) and part_at(made, spot) == Part.NONE and not land.is_scrap(spot):
				stands[int(far > 0.0)] = true
		if not (stands[0] and stands[1]):
			found[piece.cell] = true
	return found


## With as many at each bulwark as it takes.
static func full_cover(made: Building) -> Dictionary[Vector2i, bool]:
	return cover(made, func(_cell: Vector2i) -> float: return W.BULWARK_REACH)


## With those who have been sent there, and are fit for it, and where nobody could climb it anyway.
static func cover_now(sim: Colony, made: Building) -> Dictionary[Vector2i, bool]:
	return cover(made, func(cell: Vector2i) -> float:
		return reach_of(preload("res://scripts/sim/militia.gd").guards_at(sim, cell).size()) if is_up(made, cell, Part.BULWARK) else 0.0
	).merged(beyond_reach(sim, made, Approach.lay(sim) if made.done else Approach.lay_with(sim, null)))


static func reach_of(men: int) -> float:
	return W.BULWARK_REACH * minf(1.0, men / float(W.MEN_TO_COVER))


## The stretches of a wall, each of them between two corners and either all "covered" or all bare, with the
## "cells" in it and its "middle".
static func stretches(made: Building, covered: Dictionary[Vector2i, bool]) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	var run: Array[Piece] = []
	var line := pieces(made.corners).filter(func(piece: Piece) -> bool: return part_at(made, piece.cell) not in [Part.NONE, Part.BULWARK])
	for i in line.size():
		run.append(line[i])
		if i + 1 < line.size() and line[i + 1].side == line[i].side and covered.has(line[i + 1].cell) == covered.has(line[i].cell):
			continue
		found.append({
			"cells": run.map(func(piece: Piece) -> Vector2i: return piece.cell), "covered": covered.has(line[i].cell),
			"middle": (run[0].at + run[-1].at) / 2.0,
		})
		run = []
	return found


## Every part of any wall that is up and that anyone could climb, or force if it is a gate.
static func bare(sim: Colony) -> Array[Vector2i]:
	var found: Array[Vector2i] = []
	for made in standing(sim):
		var covered := cover_now(sim, made)
		for cell in made.up:
			if not covered.has(cell) and not is_up(made, cell, Part.BULWARK):
				found.append(cell)
	return found


# --- Building it -------------------------------------------------------------


## About how long it would take so many people, moving along it as it goes up and carrying the lumber,
## if there is enough.
static func days_left(made: Building, count: float) -> float:
	return Construction.days_for(made, count) * W.WALL_MOVING + made.timber_missing() / float(W.CARRIED_A_DAY)


## Starts on it, whether or not there is lumber for it yet.
static func raise(sim: Colony, corners: Array[Vector2i], gates: Array[Vector2i], bulwarks: Array[Vector2i], workers: Array[int]) -> String:
	var made := plan(sim, corners, gates, bulwarks)
	var why := problem(sim, made)
	if why == "" and Construction.waits_for(sim, Defs.PALISADE) != Defs.Unlock.NONE:
		why = "That can't be built yet."
	if why == "":
		why = Construction.start_problem(sim, made, workers, [] as Array[Vector2i])
	if why != "":
		return why
	return _put_to(sim, _begin(sim, made).id, workers)


## Begins one without asking whether it can be, for the fort that stands half built as Jamestown opens.
static func start(sim: Colony, corners: Array[Vector2i], gates: Array[Vector2i], bulwarks: Array[Vector2i]) -> Building:
	return _begin(sim, plan(sim, corners, gates, bulwarks))


static func _begin(sim: Colony, made: Building) -> Building:
	made.id = sim.next_building_id
	sim.next_building_id += 1
	for other in standing(sim):
		made.number = maxi(made.number, other.number + 1)
	sim.buildings.append(made)
	_clear_way(sim, made)
	sim.revision += 1
	return made


## Changes one that is there already, or partly there.
static func _put_to(sim: Colony, id: int, workers: Array[int]) -> String:
	if sim.picks_work:
		preload("res://scripts/sim/choosing.gd").look_round(sim)
		return ""
	return preload("res://scripts/sim/crews.gd").send_workers(sim, id, workers)


static func modify(sim: Colony, id: int, corners: Array[Vector2i], gates: Array[Vector2i], bulwarks: Array[Vector2i], workers: Array[int]) -> String:
	var wall := sim.building_by_id(id)
	if wall == null or wall.kind != Defs.PALISADE or wall.dismantling:
		return "There is no palisade there."
	var made := plan(sim, corners, gates, bulwarks, id)
	var why := problem(sim, made)
	if why != "":
		return why
	for key: String in ["corners", "gates", "bulwarks", "posts"]:
		wall.set(key, made.get(key))
	wall.cell = made.cell
	wall.work = 0
	wall.ruined = false
	for piece in pieces(wall.corners):  # What stays may face another way a little.
		if wall.up.has(piece.cell):
			wall.up[piece.cell] = _set_down(piece, wall.up[piece.cell][Up.PART])
	measure(wall)
	_clear_way(sim, wall)
	sim.revision += 1
	if wall.falling.is_empty() and wall.rising.is_empty():
		wall.done = true
		return ""
	wall.done = false
	return "" if workers.is_empty() and not sim.picks_work else _put_to(sim, id, workers)


## Cuts down whatever stands in the way at once, so that nobody has to wait for a lumber camp. The wood is
## wasted, which is what it costs.
static func _clear_way(sim: Colony, made: Building) -> void:
	for cell in cells(made):
		if sim.map.trees.has(cell):
			sim.map.fell_tree(cell)
		sim.map.clear_stumps(Rect2i(cell, Vector2i.ONE))


## The logs and gates near something that burned go with it. The bulwarks are mostly earth, and stand, with their cannon. What
## is left is a ruin until the player has it built up again on the same lines. Returns how many cells are gone.
static func burn(sim: Colony, rect: Rect2i) -> int:
	var gone := 0
	for made in standing(sim):
		if made.dismantling:
			continue
		var near := rect.grow(B.GREAT_FIRE_TO_WALL)
		var lit: Array[Vector2i] = (made.posts + made.gates).filter(func(cell: Vector2i) -> bool: return made.up.has(cell) and near.has_point(cell))
		for cell in lit:
			_take_out(sim, made, cell)
		if lit.is_empty():
			continue
		gone += lit.size()
		made.halves = 0
		made.delivered = 0
		made.work = 0
		if made.done:
			made.ruined = true
		made.done = false
		made.by_fire = true
		measure(made)
		sim.revision += 1
	return gone


## Lumber that isn't wanted for anything else, nor to keep homes warm.
static func lumber_free(sim: Colony) -> int:
	return Construction.lumber_to_spare(sim, true) - Winter.until_spring(sim)


## Whether there is something to do there now, with what lumber there is.
static func can_work(sim: Colony, made: Building) -> bool:
	if not made.falling.is_empty():
		return true
	var next := next_up(made)
	return next != Colony.NOWHERE and _in_hand(made) >= W.HALF_LOADS[part_at(made, next)]


static func _in_hand(made: Building) -> int:
	return made.delivered * 2 + made.halves


## Whether people are there and have nothing to build with.
static func lacks_lumber(sim: Colony, made: Building) -> bool:
	return (
		made.kind == Defs.PALISADE and not made.done and not made.dismantling and not can_work(sim, made)
		and not sim.workers_at(made.id).is_empty() and sim.on_the_way(made, B.Good.TIMBER) == 0 and lumber_free(sim) <= 0
	)


## They fetch enough to be going on with, and then build.
static func find_work(sim: Colony, settler: Settler, claims: Claims, made: Building) -> bool:
	var coming: int = claims.inbound.get(Vector2i(made.id, B.Good.TIMBER), 0)
	var wanted := mini(made.timber_missing(), maxi(W.AT_HAND, sim.workers_at(made.id).size()) - made.delivered) - coming
	if wanted > 0:
		wanted = mini(wanted, lumber_free(sim))
		if wanted > 0 and Hauling.fetch_timber(sim, settler, claims, made, wanted):
			return true
	return can_work(sim, made) and Tasks.start_at(sim, settler, Settler.Task.BUILD, made.id)


## One tick of it, on whichever cell they are at now.
static func build(sim: Colony, settler: Settler, made: Building) -> void:
	if not can_work(sim, made):
		settler.clear_task()
		return
	made.work += settler.build_rate()
	if not made.falling.is_empty():
		var cell := made.falling[0]
		if made.work * B.TEARS_DOWN >= W.WALL_WORK[made.up[cell][Up.PART]]:
			made.work = 0
			_take_out(sim, made, cell)
			_finish_if_done(sim, made)
	else:
		var cell := next_up(made)
		if made.work >= W.WALL_WORK[part_at(made, cell)]:
			made.work = 0
			_put_up(sim, made, cell)
			_finish_if_done(sim, made)
	if settler.task == Settler.Task.BUILD:  # On to where it is going up now.
		Tasks.end_stint(settler, W.WALL_STINT)


static func _finish_if_done(sim: Colony, made: Building) -> void:
	if not made.falling.is_empty() or not made.rising.is_empty():
		return
	made.done = true
	made.built_on = sim.day()
	var left := made.delivered + made.halves / 2
	made.delivered = 0
	made.halves = 0
	if left > 0:
		Hauling.add_pile(sim, _free_cell(sim, made.cell, Tasks.gathering_cell(sim)), B.Good.TIMBER, left)
	preload("res://scripts/sim/crews.gd").release(sim, made)
	preload("res://scripts/sim/fort.gd").wall_done(sim, made)
	sim.revision += 1


static func _set_down(piece: Piece, part: int) -> Array[int]:
	return [part, roundi(piece.at.x * 100), roundi(piece.at.y * 100), roundi(rad_to_deg(piece.along.angle())), roundi(piece.long * 100), int(piece.is_corner)]


static func _put_up(sim: Colony, made: Building, cell: Vector2i) -> void:
	var part := part_at(made, cell)
	var left: int = made.halves - W.HALF_LOADS[part]
	while left < 0:  # Another load is cut up.
		made.delivered -= 1
		left += 2
	made.halves = left
	sim.map.clear_stumps(Rect2i(cell, Vector2i.ONE))
	for piece in pieces(made.corners):
		if piece.cell == cell:
			made.up[cell] = _set_down(piece, part)
	if part == Part.BULWARK:
		var bulwark := Construction.add_building(sim, Defs.BULWARK, cell)
		bulwark.done = true
	if part != Part.GATE:
		_shut_off(sim, cell)
	_changed(sim, made)


## Takes one cell of a wall down. Half of what went into it can be used again.
static func _take_out(sim: Colony, made: Building, cell: Vector2i) -> void:
	var part: int = made.up[cell][Up.PART]
	var worth: int = W.HALF_LOADS[part]
	made.halves += worth / 2 if worth > 1 else made.up.size() % 2
	made.up.erase(cell)
	if part == Part.BULWARK:
		var bulwark := bulwark_at(sim, cell)
		if bulwark != null:
			preload("res://scripts/sim/crews.gd").release(sim, bulwark)
			sim.buildings.erase(bulwark)
	sim.map.set_solid([cell] as Array[Vector2i], false)
	_changed(sim, made)


static func _changed(sim: Colony, made: Building) -> void:
	measure(made)
	sim.war.lay = null
	sim.revision += 1


## Nobody walks through a post once it is up. Whoever stands in the way, or would be left in
## some corner with no way out, steps to where they can get about.
static func _shut_off(sim: Colony, cell: Vector2i) -> void:
	var camp := Tasks.gathering_cell(sim)
	var free := sim.settlers.filter(func(each: Settler) -> bool: return each.site >= 0 and sim.map.reachable(camp, each.cell()))
	sim.map.set_solid([cell] as Array[Vector2i], true)
	for settler: Settler in free:
		if not sim.map.reachable(camp, settler.cell()):
			settler.pos = Vector2(_free_cell(sim, settler.cell(), camp))
			settler.path.clear()
			Tasks.replan(sim, settler)
		elif settler.path.has(cell):
			Tasks.replan(sim, settler)
	if sim.neighbors.path.has(cell):
		preload("res://scripts/sim/trading.gd").send_party(sim, sim.neighbors.path.back())
	preload("res://scripts/sim/exploring.gd").mend_ways(sim)


static func _free_cell(sim: Colony, from: Vector2i, camp: Vector2i) -> Vector2i:
	for reach in range(1, 9):
		for cell in WorldMap.cells_in(Rect2i(from, Vector2i.ONE).grow(reach)):
			if sim.map.is_walkable(cell) and sim.map.reachable(camp, cell):
				return cell
	return camp


## So much of it at once, in percent, with lumber that comes from nowhere.
static func put_up_some(sim: Colony, made: Building, percent: int) -> void:
	var count := cells(made).size() * percent / 100
	while made.up.size() < count:
		var cell := made.rising[0]
		while _in_hand(made) < W.HALF_LOADS[part_at(made, cell)]:
			made.delivered += 1
		_put_up(sim, made, cell)


## All of it at once, for testing.
static func finish_now(sim: Colony, made: Building) -> void:
	while not made.falling.is_empty():
		_take_out(sim, made, made.falling[0])
	made.delivered += made.timber_missing()
	while not made.rising.is_empty():
		_put_up(sim, made, made.rising[0])
	made.work = 0
	_finish_if_done(sim, made)


## Why nothing can be built here, or "" if this wall doesn't mind. Buildings can stand right against it, but not where people
## go through a gate or up to a bulwark.
static func in_the_way(made: Building, rect: Rect2i) -> String:
	if made.dismantling:
		return ""
	if cells(made).any(rect.has_point):
		return "The palisade is in the way."
	if made.gates.any(func(gate: Vector2i) -> bool: return is_beside(rect, gate)):
		return "That would block a gate."
	if made.bulwarks.any(rect.grow(1).has_point):
		return "Leave room round the bulwark."
	return ""


## Whether a cell shares an edge with it.
static func is_beside(rect: Rect2i, cell: Vector2i) -> bool:
	return WorldMap.ORTHOGONAL.any(func(step: Vector2i) -> bool: return rect.has_point(cell + step))


## Where a builder stands: by the part of it that is going up now, on the side toward the camp.
static func work_cell(sim: Colony, settler: Settler, made: Building) -> Vector2i:
	var those: Array[Vector2i] = made.falling if not made.falling.is_empty() else made.rising
	if made.dismantling:
		those = Array(made.up.keys(), TYPE_VECTOR2I, "", null)
		those.reverse()
	if those.is_empty():
		return Colony.NOWHERE
	var part := those[mini(maxi(0, sim.workers_at(made.id).find(settler.id)) / 2, those.size() - 1)]
	var camp := Tasks.gathering_cell(sim)
	var here := settler.cell()
	var best := Colony.NOWHERE
	for step in Approach.ROUND:
		var spot := part + step
		if sim.map.is_walkable(spot) and sim.map.reachable(here, spot) and part_at(made, spot) == Part.NONE:
			if best == Colony.NOWHERE or WorldMap.distance(spot, camp) < WorldMap.distance(best, camp):
				best = spot
	return best


# --- Taking it down ----------------------------------------------------------


## Gets a wall ready to be taken down altogether, whether or not all of it is up. See dismantling.gd.
static func give_up(made: Building) -> void:
	for key: String in ["gates", "bulwarks", "posts"]:
		made.get(key).clear()
	if made.delivered + made.halves / 2 > 0:
		made.add(B.Good.TIMBER, made.delivered + made.halves / 2)
	made.delivered = 0
	made.halves = 0
	measure(made)
	made.work = _standing_work(made)
	made.own["work"] = maxi(1, made.work)


static func _standing_work(made: Building) -> int:
	var total := 0
	for cell in made.up:
		total += W.WALL_WORK[made.up[cell][Up.PART]]
	return total


## Loads that will come of it.
static func lumber_back(made: Building) -> int:
	var halves := 0
	for cell in made.up:
		halves += W.HALF_LOADS[made.up[cell][Up.PART]]
	return halves * B.DISMANTLE_RETURNS / 200


## One tick of pulling all of it down, from the end that went up last. Returns the loads that come free.
static func tear_down(sim: Colony, made: Building, rate: int) -> int:
	made.work = maxi(0, made.work - rate)
	var whole: int = made.own["work"]
	while not made.up.is_empty():
		var last: Vector2i = made.up.keys()[-1]
		if made.work > _standing_work(made) - W.WALL_WORK[made.up[last][Up.PART]]:
			break
		_take_out(sim, made, last)
	made.own["work"] = whole
	var loads := made.halves / 2
	made.halves %= 2
	return loads


## Whether there is a gate up anywhere to be shut.
static func has_gate(sim: Colony) -> bool:
	return standing(sim).any(func(wall: Building) -> bool: return wall.gates.any(func(gate: Vector2i) -> bool: return is_up(wall, gate)))


## Shuts gates, or opens them again.
static func shut(sim: Colony, gates: Array[Vector2i], is_shut: bool) -> void:
	sim.map.set_solid(gates, is_shut)
	sim.revision += 1
