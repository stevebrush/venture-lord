extends RefCounted
## Lumber camps: which trees are theirs, and the work of felling them.

const B := preload("res://scripts/sim/balance.gd")
const Building := preload("res://scripts/sim/building.gd")
const Claims := preload("res://scripts/sim/claims.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Hauling := preload("res://scripts/sim/hauling.gd")
const Morale := preload("res://scripts/sim/morale.gd")
const Settler := preload("res://scripts/sim/settler.gd")
const Tasks := preload("res://scripts/sim/tasks.gd")
const WorldMap := preload("res://scripts/sim/world_map.gd")

## Woodcutters go this much further for timber already lying about than for
## another tree to cut.
const LOOSE_TIMBER_PULL := 10.0


## How many trees a building's people still have to cut.
static func marked_count(sim: Colony, building_id: int) -> int:
	var count := 0
	for cell in sim.map.marked:
		if sim.map.marked[cell] == building_id:
			count += 1
	return count


## How far off the trees are that a camp's people will cut next, or 0 if there are none.
static func trees_off(sim: Colony, camp: Building) -> float:
	var gaps: Array[float] = []
	for cell in sim.map.marked:
		if sim.map.marked[cell] == camp.id:
			gaps.append(WorldMap.distance(camp.cell, cell))
	if gaps.is_empty():
		return 0.0
	gaps.sort()
	var next := gaps.slice(0, camp.workers_full())
	return next.reduce(func(sum: float, gap: float) -> float: return sum + gap, 0.0) / next.size()


## About how many loads of lumber a camp's people bring in, with trees this far off. They
## carry each load in before they cut another.
static func loads_a_week(sim: Colony, camp: Building, far: float) -> int:
	var total := 0.0
	for settler in sim.settlers:
		if settler.site == camp.id and not settler.refuses:
			var labor := B.CUT_TICKS / float(settler.chop_rate()) + far * 2.0 / B.WALK_SPEED
			total += Morale.pace(sim, settler) / 100.0 * 7 * B.TICKS_PER_DAY / labor
	return roundi(total)


## Whether people are standing about at a lumber camp with nothing to cut.
static func needs_trees(sim: Colony, building: Building) -> bool:
	return (
		building.kind == Defs.LUMBER_CAMP
		and marked_count(sim, building.id) == 0
		and not sim.workers_at(building.id).is_empty()
	)


static func has_lumber_camp(sim: Colony) -> bool:
	return sim.buildings.any(func(each: Building) -> bool:
		return each.done and each.kind == Defs.LUMBER_CAMP
	)


## Trees in an area that a lumber camp could cut, leaving out those that another
## camp has or that nobody has seen. Without a camp, all of them.
static func trees_for(sim: Colony, camp: Building, area: Rect2i) -> Array[Vector2i]:
	var found: Array[Vector2i] = []
	for cell in WorldMap.cells_in(area):
		if not sim.map.trees.has(cell):
			continue
		if camp == null or (sim.map.marked.get(cell, camp.id) == camp.id and sim.map.is_explored(cell)):
			found.append(cell)
	return found


## Why a lumber camp can't have any trees in an area, or "" if it can.
static func trees_problem(sim: Colony, camp: Building, area: Rect2i) -> String:
	if not trees_for(sim, camp, area).is_empty():
		return ""
	for cell in WorldMap.cells_in(area):
		if sim.map.marked.has(cell):
			var owner := sim.building_by_id(sim.map.marked[cell])
			return "Those trees are already marked for the %s." % owner.title().to_lower()
	if not WorldMap.cells_in(area).any(sim.map.is_explored):
		return "Nobody has been there yet."
	return "No trees there to mark."


static func mark_trees(sim: Colony, camp_id: int, rect: Rect2i, want_marked: bool) -> String:
	var camp := sim.building_by_id(camp_id)
	if camp == null or camp.kind != Defs.LUMBER_CAMP:
		return "Trees are marked for a lumber camp."
	var cells := trees_for(sim, camp, rect)
	if want_marked:
		if cells.is_empty():
			return trees_problem(sim, camp, rect)
		for cell in cells:
			sim.map.marked[cell] = camp_id
	else:
		cells = cells.filter(func(cell: Vector2i) -> bool: return sim.map.marked.has(cell))
		if cells.is_empty():
			return "None of this camp's trees there."
		for cell in cells:
			sim.map.marked.erase(cell)
	sim.revision += 1
	_stop_wrong_felling(sim)
	return ""


## Stops anyone cutting a tree that is no longer theirs to cut.
static func _stop_wrong_felling(sim: Colony) -> void:
	for settler in sim.settlers:
		if settler.task == Settler.Task.CHOP and sim.map.marked.get(settler.target, 0) != settler.site:
			settler.clear_task()


## Woodcutters bring in timber lying about, then fell more of their camp's
## trees. When both run out, they wait at the camp for more.
static func find_camp_work(sim: Colony, settler: Settler, claims: Claims, camp: Building) -> bool:
	var here := settler.cell()
	var tree := _nearest_tree(sim, settler, claims, camp)
	var pile := Hauling.nearest_pile(sim, settler, claims, B.Good.TIMBER)
	if pile != Colony.NOWHERE:
		var pull := WorldMap.distance(here, pile) - LOOSE_TIMBER_PULL
		if tree == Colony.NOWHERE or pull < WorldMap.distance(here, tree):
			var store := _nearest_camp(sim, pile)
			var key := Vector3i(pile.x, pile.y, B.Good.TIMBER)
			var count: int = sim.piles[key] - claims.piles.get(key, 0)
			return Hauling.start_haul(
				sim, settler, B.Good.TIMBER, count, pile, Settler.FROM_GROUND, store.id
			)
	return _go_and_fell(sim, settler, tree)


## The closest tree marked for this building that nobody is cutting yet, or else the one
## that the fewest are, as several can work on the same tree.
static func _nearest_tree(sim: Colony, settler: Settler, claims: Claims, owner: Building) -> Vector2i:
	var here := settler.cell()
	var best := Colony.NOWHERE
	var best_gap := INF
	for cell in sim.map.marked:
		var others: int = claims.trees.get(cell, 0)
		if sim.map.marked[cell] != owner.id or others >= B.FELL_TOGETHER:
			continue
		var gap := WorldMap.distance(here, cell) + others * WorldMap.SIZE * 2.0
		if gap < best_gap or (gap == best_gap and cell < best):
			if sim.map.reachable(here, cell):
				best = cell
				best_gap = gap
	return best


static func _go_and_fell(sim: Colony, settler: Settler, tree: Vector2i) -> bool:
	if tree == Colony.NOWHERE:
		return false
	settler.clear_task()
	settler.task = Settler.Task.CHOP
	settler.target = tree
	return Tasks.set_off(sim, settler)


static func _nearest_camp(sim: Colony, from: Vector2i) -> Building:
	var best: Building = null
	for camp in sim.buildings:
		if camp.done and camp.kind == Defs.LUMBER_CAMP:
			if best == null or WorldMap.distance(from, camp.cell) < WorldMap.distance(from, best.cell):
				best = camp
	return best


## Cuts away at a tree. Each load that comes off it is carried in before cutting
## the next, and the tree falls with the last.
static func chop(sim: Colony, settler: Settler) -> void:
	if not sim.map.trees.has(settler.target):  # The others have felled it.
		settler.clear_task()
		return
	var before: int = sim.map.cuts.get(settler.target, 0)
	var cuts := before + settler.chop_rate()
	sim.map.cuts[settler.target] = cuts
	var loads := cuts / B.CUT_TICKS - before / B.CUT_TICKS
	if loads == 0:
		return
	if cuts >= B.CHOP_TICKS:
		sim.map.fell_tree(settler.target)
		if sim.building_at(settler.target) != null:  # In a field, or among the tents of an outpost.
			sim.map.stumps.erase(settler.target)
		sim.trees_felled += 1
	Hauling.add_pile(sim, settler.target, B.Good.TIMBER, loads)
	sim.loads_cut += loads
	settler.clear_task()
