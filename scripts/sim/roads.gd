extends RefCounted
## On trial, in Survival (`sim.picks_work`): roads. The player draws one, and up to CREW people clear the ground for it, as for anything else that is being built,
## the part nearest the town first. On dry land it takes only work: trees are cut down, stumps dug up and the earth trodden hard. A marsh
## takes logs as well, taken as each cell is laid, so that a road can be drawn with no lumber for it. People walk twice as fast on a road, and snow doesn't slow them there. Nothing can be built on one.
##
## Where they are is kept in the map (`map.roads`, `map.road_plan`), as path-finding goes by it.

const B := preload("res://scripts/sim/balance.gd")
const Building := preload("res://scripts/sim/building.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Construction := preload("res://scripts/sim/construction.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Exports := preload("res://scripts/sim/exports.gd")
const Hogs := preload("res://scripts/sim/hogs.gd")
const Palisade := preload("res://scripts/sim/palisade.gd")
const Settler := preload("res://scripts/sim/settler.gd")
const Tasks := preload("res://scripts/sim/tasks.gd")
const Town := preload("res://scripts/sim/town.gd")
const WorldMap := preload("res://scripts/sim/world_map.gd")

const CREW := 8  ## People at it at once, one to a cell,
const TOGETHER := 3  ## or up to so many where there are no more cells than people.
const FELL := 4 * B.TICKS_PER_DAY  ## Work for one person to cut a tree down and drag it off. Its wood is lost, as with a palisade.
const DIG := 2 * B.TICKS_PER_DAY  ## To get a stump out,
const LAY := 2 * B.TICKS_PER_DAY  ## and to level a cell and tread it down.
const AS_MEASURED := 2  ## Days that it really takes for each day of work, with the walking, meals and nights between.
const LOGS := 1  ## Loads of lumber for a cell of marsh.


## Whether anyone lays them yet: from the start, but at Jamestown only once the first ship from England has come.
static func are_known(sim: Colony) -> bool:
	if not sim.picks_work:
		return false
	return sim.unlock_all or not sim.ship.is_real or not sim.ship.landings.is_empty()


# --- Planning ------------------------------------------------------------------


## The cells of a road from one place to another, with one corner in it, `wide` cells across.
static func line(from: Vector2i, to: Vector2i, wide := 1) -> Array[Vector2i]:
	var found: Dictionary[Vector2i, bool] = {}
	var gap := to - from
	var along := Vector2i(signi(gap.x), signi(gap.y))
	var is_across := absi(gap.x) >= absi(gap.y)  # The longer way first.
	var corner := Vector2i(to.x, from.y) if is_across else Vector2i(from.x, to.y)
	var cell := from
	var way: Array[Vector2i] = [from]
	while cell != corner:
		cell += Vector2i(along.x, 0) if is_across else Vector2i(0, along.y)
		way.append(cell)
	while cell != to:
		cell += Vector2i(0, along.y) if is_across else Vector2i(along.x, 0)
		way.append(cell)
	for each in way:
		for spot in WorldMap.cells_in(Rect2i(each, Vector2i.ONE * wide)):
			found[spot] = true
	return found.keys()


## Why there can't be a road in a cell, or "".
static func problem(sim: Colony, cell: Vector2i) -> String:
	if not sim.map.in_bounds(cell):
		return "That's off the edge of the map."
	if not sim.map.is_explored(cell):
		return "Nobody has been there yet."
	if sim.map.is_water(cell):
		return "A road can't cross water."
	if not sim.map.is_ground(cell):
		return "It's too steep for a road."
	if cell == sim.map.spring or sim.map.rill.has(cell):
		return "That would foul the spring."
	if not Town.is_gone(sim) and WorldMap.distance(sim.map.town, cell) < B.TOWN_KEEPS:
		return "This is your neighbors' land."
	var here := Rect2i(cell, Vector2i.ONE)
	for building in sim.buildings:
		if building.kind == Defs.PALISADE:
			if Palisade.cells(building).has(cell) and not building.gates.has(cell):
				return "The palisade is in the way. Put a gate in it."
		elif building.rect().has_point(cell):
			return "The %s is in the way." % building.title().to_lower()
	if Hogs.at_work_in(sim, here) != null:
		return "The hogs are still at work here."
	return ""


## Those of some cells where there could be a road and isn't.
static func can_have(sim: Colony, cells: Array[Vector2i]) -> Array[Vector2i]:
	return cells.filter(func(cell: Vector2i) -> bool:
		return not sim.map.roads.has(cell) and not sim.map.road_plan.has(cell) and problem(sim, cell) == "")


## The lumber that a road through these cells would take.
static func lumber_for(sim: Colony, cells: Array[Vector2i]) -> int:
	return cells.filter(func(cell: Vector2i) -> bool: return sim.map.terrain_at(cell) == WorldMap.Terrain.MARSH).size() * LOGS


## The player has drawn one. Whatever is in its way is left out.
static func plan(sim: Colony, cells: Array[Vector2i]) -> String:
	if not are_known(sim):
		return "Nobody lays roads for a camp." if sim.picks_work else "There are no roads here."
	var fit := can_have(sim, cells)
	if fit.is_empty():
		for cell in cells:
			if problem(sim, cell) != "":
				return problem(sim, cell)
		return "There is a road here already."
	sim.map.plan_road(fit)
	for settler in sim.settlers:
		if settler.is_idle():
			settler.wait = 0
	sim.revision += 1
	return ""


## Takes up a road, or gives up the plan for one.
static func take_up(sim: Colony, cells: Array[Vector2i]) -> String:
	var count := 0
	for cell in cells:
		count += int(sim.map.road_plan.has(cell) or sim.map.roads.has(cell))
		sim.map.drop_road(cell)
	if count == 0:
		return "There is no road there."
	sim.revision += 1
	return ""


# --- Laying it -----------------------------------------------------------------


## Work left in a cell, for the news of how long a road will take.
static func work_in(sim: Colony, cell: Vector2i) -> int:
	return LAY + (FELL + DIG if sim.map.trees.has(cell) else DIG if sim.map.stumps.has(cell) else 0)


## About how many days a crew takes over these.
static func days_for(sim: Colony, cells: Array[Vector2i]) -> int:
	var work := 0
	for cell in cells:
		work += work_in(sim, cell)
	return maxi(1, ceili(AS_MEASURED * work / float(clampi(sim.idle_count(), 1, CREW) * B.TICKS_PER_DAY)))


## Whether a planned cell can't be worked on for want of logs, given how many cells of marsh people are at already.
static func _lacks_logs(sim: Colony, cell: Vector2i, under_way: int) -> bool:
	if sim.map.terrain_at(cell) != WorldMap.Terrain.MARSH:
		return false
	var spare: int = sim.once(&"logs for roads", func() -> int: return Construction.lumber_to_spare(sim))
	return spare < (under_way + 1) * LOGS


## For those with nothing to do, and whoever choosing.gd sends.
static func find_work(sim: Colony, settler: Settler) -> bool:
	if sim.map.road_plan.is_empty() or settler.site != 0 or settler.sick > 0:
		return false
	var taken: Dictionary[Vector2i, int] = {}
	var crew := 0
	for each in sim.settlers:
		if each.task == Settler.Task.ROAD:
			taken[each.target] = taken.get(each.target, 0) + 1
			crew += 1
	if crew >= CREW:
		return false
	var in_marsh := taken.keys().filter(func(cell: Vector2i) -> bool: return sim.map.terrain_at(cell) == WorldMap.Terrain.MARSH).size()
	var town := Tasks.gathering_cell(sim)
	var here := settler.cell()
	var best := Colony.NOWHERE
	var fewest := TOGETHER
	for cell in sim.map.road_plan:
		var there: int = taken.get(cell, 0)
		if there > fewest or there == TOGETHER or _lacks_logs(sim, cell, in_marsh) or not sim.map.reachable(here, cell):
			continue
		if best == Colony.NOWHERE or there < fewest or WorldMap.distance(town, cell) < WorldMap.distance(town, best):
			best = cell
			fewest = there
	if best == Colony.NOWHERE:
		return false
	settler.clear_task()
	settler.wait = 0
	settler.task = Settler.Task.ROAD
	settler.target = best
	return Tasks.set_off(sim, settler)


## One tick of it: first the tree, then its stump, then the ground.
static func lay(sim: Colony, settler: Settler) -> void:
	var cell := settler.target
	if not sim.map.road_plan.has(cell):  # The player has changed their mind.
		settler.clear_task()
		return
	var has_tree := sim.map.trees.has(cell)
	var has_stump := sim.map.stumps.has(cell)
	sim.map.road_plan[cell] += 1
	if sim.map.road_plan[cell] < (FELL if has_tree else DIG if has_stump else LAY):
		return
	if not has_tree and not has_stump and sim.map.terrain_at(cell) == WorldMap.Terrain.MARSH:
		if Construction.lumber_to_spare(sim) < LOGS:  # It has gone on something else meanwhile. The work isn't lost.
			sim.map.road_plan[cell] = LAY - 1
			settler.clear_task()
			return
		Construction.take_lumber(sim, LOGS)
	sim.map.road_plan[cell] = 0
	sim.revision += 1
	if has_tree:
		sim.map.fell_tree(cell)
		sim.trees_felled += 1
	elif has_stump:
		sim.map.cuts.erase(cell)
		sim.map.stumps.erase(cell)
		_send_to_kiln(sim, settler)
	else:
		sim.map.lay_road(cell)
		settler.clear_task()


## A stump goes to a kiln, if there is one near that wants it.
static func _send_to_kiln(sim: Colony, settler: Settler) -> void:
	for kiln in sim.buildings:
		if kiln.job() == Defs.Job.TAR and kiln.done and not kiln.is_shut() and not kiln.dismantling and not Exports.has_enough(sim) and WorldMap.distance(kiln.cell, settler.target) <= Exports.REACH:
			settler.load = 1
			settler.carrying = B.Good.STUMP
			Exports.carry_in(sim, settler, kiln)
			return
