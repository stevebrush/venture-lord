extends RefCounted
## Lumber camps: which trees are theirs, and the work of felling them.

const Tally := preload("res://scripts/sim/tally.gd")
const B := preload("res://scripts/sim/balance.gd")
const Building := preload("res://scripts/sim/building.gd")
const Carts := preload("res://scripts/sim/carts.gd")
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
const SLOWER := 2  ## Times the work for each load, where people choose their own.


## Work for one load, for one person without the skill for it.
static func cut_ticks(sim: Colony) -> int:
	return B.CUT_TICKS * (SLOWER if sim.picks_work else 1)


# --- Where people choose their own work, no camp has any trees of its own ------


## Every tree that is a short walk from a camp, the closest to it first. What is across a creek is as far off as the way round it. Camps that stand near each other share them.
static func woods(sim: Colony, camp: Building) -> Array[Vector2i]:
	var gaps := sim.map.walks(camp.rect(), B.CAMP_REACH)
	if camp.woods_had == sim.map.trees.size() and is_same(camp.walks, gaps):
		return camp.woods
	camp.woods.clear()
	for cell: Vector2i in gaps:
		if sim.map.trees.has(cell):
			camp.woods.append(cell)
	camp.woods.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return gaps[a] < gaps[b] or gaps[a] == gaps[b] and a < b)
	camp.woods_had = sim.map.trees.size()
	camp.walks = gaps
	return camp.woods


## The closest few that people have seen and can get to.
static func next_trees(sim: Colony, camp: Building, count: int) -> Array[Vector2i]:
	var found: Array[Vector2i] = []
	var from := Tasks.gathering_cell(sim)
	for cell in woods(sim, camp):
		if found.size() >= count:
			break
		if sim.map.is_explored(cell) and sim.map.reachable(from, cell):
			found.append(cell)
	return found


## The closest one to the camp that nobody is cutting, whoever they work for, or else the closest that the fewest are.
static func _closest_free(sim: Colony, settler: Settler, claims: Claims, camp: Building) -> Vector2i:
	var here := settler.cell()
	var best := Colony.NOWHERE
	var fewest: int = B.FELL_TOGETHER
	for cell in woods(sim, camp):
		var others: int = claims.trees.get(cell, 0)
		if others < fewest and sim.map.is_explored(cell) and sim.map.reachable(here, cell):
			best = cell
			fewest = others
			if others == 0:
				break
	return best


# --- Elsewhere each has some marked for it -----------------------------------


## Whether a camp's people have anything to cut.
static func has_trees(sim: Colony, camp: Building) -> bool:
	return not next_trees(sim, camp, 1).is_empty() if sim.picks_work else marked_count(sim, camp.id) > 0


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
	if sim.picks_work:
		for cell in next_trees(sim, camp, camp.workers_full()):
			gaps.append(sim.map.walks(camp.rect(), B.CAMP_REACH)[cell])
	for cell in sim.map.marked:
		if sim.map.marked[cell] == camp.id:
			gaps.append(WorldMap.distance(camp.cell, cell))
	if gaps.is_empty():
		return 0.0
	gaps.sort()
	var next := gaps.slice(0, camp.workers_full())
	return next.reduce(func(sum: float, gap: float) -> float: return sum + gap, 0.0) / next.size()


## About how many loads of lumber a camp's people bring in, with trees this far off. They
## carry each load in before they cut another, or a cartful at a time.
static func loads_a_week(sim: Colony, camp: Building, far: float, has_carts := true) -> int:
	var total := 0.0
	var trips := 2.0 / B.TIMBER_PER_TREE if camp.carted and has_carts else 1.0  # For each load.
	for settler in sim.settlers:
		if settler.site == camp.id and not settler.refuses:
			var labor := cut_ticks(sim) / float(settler.chop_rate()) + far * 2.0 / B.WALK_SPEED * trips
			total += Morale.pace(sim, settler) / 100.0 * 7 * B.TICKS_PER_DAY / labor
	return roundi(total)


## Whether people are standing about at a lumber camp with nothing to cut, as there is nothing in reach.
static func needs_trees(sim: Colony, building: Building) -> bool:
	return (
		building.kind == Defs.LUMBER_CAMP
		and building.done
		and not sim.workers_at(building.id).is_empty()
		and not has_trees(sim, building)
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


## The closest trees to a camp become its own, a few at a time. Returns whether there were any.
static func find_trees(sim: Colony, camp: Building) -> bool:
	var near: Array[Vector2i] = []
	for cell in trees_for(sim, camp, camp.rect().grow(B.CAMP_REACH)):
		if not sim.map.marked.has(cell) and WorldMap.distance(camp.cell, cell) <= B.CAMP_REACH:
			near.append(cell)
	near.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		var gaps := [WorldMap.distance(camp.cell, a), WorldMap.distance(camp.cell, b)]
		return gaps[0] < gaps[1] or (gaps[0] == gaps[1] and a < b)
	)
	var from := Tasks.gathering_cell(sim)
	var count := 0
	for cell in near:
		if count >= B.TREES_AT_ONCE:
			break
		if sim.map.reachable(from, cell):
			sim.map.marked[cell] = camp.id
			count += 1
	if count > 0:
		sim.revision += 1
	return count > 0


## Once a day, a camp with nothing left to cut looks for more, so that it can ask for people if it has none.
static func new_day(sim: Colony) -> void:
	if sim.picks_work:
		return
	for camp in sim.buildings:
		if camp.kind == Defs.LUMBER_CAMP and camp.done and not camp.dismantling and marked_count(sim, camp.id) == 0:
			find_trees(sim, camp)


static func mark_trees(sim: Colony, camp_id: int, rect: Rect2i, want_marked: bool) -> String:
	var camp := sim.building_by_id(camp_id)
	if camp == null or camp.kind != Defs.LUMBER_CAMP:
		return "Trees are marked for a lumber camp."
	if sim.picks_work:
		return "Woodcutters choose their own trees."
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
## trees: those the player chose, and then the closest. With none in reach, they wait at the camp.
static func find_camp_work(sim: Colony, settler: Settler, claims: Claims, camp: Building) -> bool:
	var here := settler.cell()
	var tree := _nearest_tree(sim, settler, claims, camp)
	if tree == Colony.NOWHERE and not sim.picks_work and marked_count(sim, camp.id) == 0 and find_trees(sim, camp):
		tree = _nearest_tree(sim, settler, claims, camp)
	var waiting: Dictionary[Vector2i, bool] = {}
	if tree != Colony.NOWHERE:
		waiting = Carts.not_yet_full(sim, claims, camp)
	if sim.picks_work:  # Nor do they go for any that is a long walk off.
		var near := sim.map.walks(camp.rect(), B.CAMP_REACH)
		for key in sim.piles:
			if key.z == B.Good.TIMBER and not near.has(Vector2i(key.x, key.y)):
				waiting[Vector2i(key.x, key.y)] = true
	var pile := Hauling.nearest_pile(sim, settler, claims, B.Good.TIMBER, waiting)
	if pile != Colony.NOWHERE:
		var pull := WorldMap.distance(here, pile) - LOOSE_TIMBER_PULL
		if tree == Colony.NOWHERE or pull < WorldMap.distance(here, tree):
			var store := camp if sim.picks_work else _nearest_camp(sim, pile)
			var key := Vector3i(pile.x, pile.y, B.Good.TIMBER)
			var count: int = sim.piles[key] - claims.piles.get(key, 0)
			return Hauling.start_haul(
				sim, settler, B.Good.TIMBER, count, pile, Settler.FROM_GROUND, store.id
			)
	return _go_and_fell(sim, settler, tree)


## The closest tree marked for this building that nobody is cutting yet, or else the one
## that the fewest are, as several can work on the same tree.
static func _nearest_tree(sim: Colony, settler: Settler, claims: Claims, owner: Building) -> Vector2i:
	if sim.picks_work:
		return _closest_free(sim, settler, claims, owner)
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


## The lumber camp that someone fells trees for, or null.
static func _camp_of(sim: Colony, settler: Settler) -> Building:
	var camp := sim.building_by_id(settler.site)
	return camp if camp != null and camp.kind == Defs.LUMBER_CAMP else null


## Cuts away at a tree. Each load that comes off it is carried in before cutting
## the next, or each cartful, and the tree falls with the last.
static func chop(sim: Colony, settler: Settler) -> void:
	if not sim.map.trees.has(settler.target):  # The others have felled it.
		settler.clear_task()
		return
	var before: int = sim.map.cuts.get(settler.target, 0)
	var cuts := before + settler.chop_rate()
	sim.map.cuts[settler.target] = cuts
	var loads := cuts / cut_ticks(sim) - before / cut_ticks(sim)
	if loads == 0:
		return
	if cuts >= cut_ticks(sim) * B.TIMBER_PER_TREE:
		sim.map.fell_tree(settler.target)
		if sim.building_at(settler.target) != null:  # In a field, or among the tents of an outpost.
			sim.map.stumps.erase(settler.target)
		sim.trees_felled += 1
		Tally.add(_camp_of(sim, settler), Tally.What.TREES)
	Hauling.add_pile(sim, settler.target, B.Good.TIMBER, loads)
	sim.loads_cut += loads
	Tally.add(_camp_of(sim, settler), Tally.What.LUMBER, loads)
	if Carts.has_one(sim, settler) and sim.map.trees.has(settler.target):
		if sim.piles.get(Vector3i(settler.target.x, settler.target.y, B.Good.TIMBER), 0) < Carts.HOLDS:
			return  # Not a cartful yet.
	settler.clear_task()
