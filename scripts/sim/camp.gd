extends RefCounted
## The tents of everyone who has no roof, and where people go when they have nothing to
## do: into their tent, or their bunkhouse. Tents are pitched round the landing place or
## the storehouses, wherever their people gather, and take no room: anything can be built
## there, and they are pitched somewhere else. Those who work too far from their beds to
## go home to them pitch theirs by their work, but not where people choose their own work: there
## tents only mean that there are too few beds, and all stand in one place. See beds.gd.

const Homesteads := preload("res://scripts/sim/homesteads.gd")
const Building := preload("res://scripts/sim/building.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Fort := preload("res://scripts/sim/fort.gd")
const Housing := preload("res://scripts/sim/housing.gd")
const Kitchens := preload("res://scripts/sim/kitchens.gd")
const Needs := preload("res://scripts/sim/needs.gd")
const Reach := preload("res://scripts/sim/reach.gd")
const Settler := preload("res://scripts/sim/settler.gd")
const Story := preload("res://scripts/sim/story.gd")
const Tasks := preload("res://scripts/sim/tasks.gd")
const WorldMap := preload("res://scripts/sim/world_map.gd")

const PER_TENT := 5
const APART := 2  ## Cells from one tent to the next.
const FARTHEST := 600  ## Cells looked at before giving up on finding room.


## Where someone sleeps, by its id: at their bunkhouse or house, or by their work if that is
## further off than they would come to eat. It is 0 for a tent in the middle of things.
static func sleeps_at(sim: Colony, settler: Settler) -> int:
	if sim.picks_work:  # People sleep between shifts there, and never at their work.
		return settler.home
	var work := Housing.work_of(sim, settler)
	if work == null or work.job() == Defs.Job.MOVE or work.kind == Defs.LANDING:  # Only for a while.
		return settler.home
	var usual := sim.building_by_id(settler.home if settler.home != 0 else settler.gathers_at)
	var from := Vector2(Tasks.gathering_cell(sim)) if usual == null else Kitchens.middle(usual.rect())
	return work.id if Kitchens.middle(work.rect()).distance_to(from) > Reach.daily(sim) else settler.home


## Whether someone keeps a bed, or a place among the tents, and sleeps by their work instead.
static func sleeps_out(sim: Colony, settler: Settler) -> bool:
	return sleeps_at(sim, settler) != settler.home


## Who sleeps in each tent, by its cell.
static func tents(sim: Colony) -> Dictionary[Vector2i, Array]:
	var groups: Dictionary[int, Array] = {}  # By where they gather.
	var middle := _main_store(sim) if sim.picks_work else 0
	for settler in sim.settlers:
		var sleeps := sleeps_at(sim, settler)
		if settler.home == 0 or sleeps != settler.home:
			var place := sleeps if sleeps != 0 else settler.gathers_at
			if sim.picks_work:
				place = middle
			if sim.building_by_id(place) == null:
				place = 0
			if not groups.has(place):
				groups[place] = []
			groups[place].append(settler.id)
	var pitched: Dictionary[Vector2i, Array] = {}
	var kept_clear := _kept_clear(sim)
	for place: int in groups:
		var people: Array = groups[place]
		var around := Rect2i(_middle(sim), Vector2i.ONE)
		if place != 0:
			around = sim.building_by_id(place).rect()
		var spots := _spots(sim, around, ceili(people.size() / float(PER_TENT)), pitched, kept_clear)
		for i in spots.size():
			pitched[spots[i]] = people.slice(i * PER_TENT, (i + 1) * PER_TENT)
	return pitched


## Where the tents are before there is a storehouse: at the landing place, or inside the fort at Jamestown.
static func _middle(sim: Colony) -> Vector2i:
	if Story.is_told(sim) and not sim.map.fort.is_empty():
		return Vector2i(Fort.middle_of(sim).round())
	return Tasks.gathering_cell(sim)


## The storehouse closest to where they landed, by its id, or 0 if there is none yet.
static func _main_store(sim: Colony) -> int:
	var best: Building = null
	for building in sim.buildings:
		if building.done and building.kind == Defs.STOREHOUSE and (best == null or WorldMap.distance(building.cell, sim.map.start) < WorldMap.distance(best.cell, sim.map.start)):
			best = building
	return best.id if best != null else 0


## Where someone stays when they have nothing to do, or NOWHERE if there is no place
## for them that they can get to.
static func bed(sim: Colony, settler: Settler) -> Vector2i:
	var home := sim.building_by_id(settler.home)
	if home != null:
		var beside := sim.map.cells_beside(home.rect())
		return Colony.NOWHERE if beside.is_empty() else beside[settler.id % beside.size()]
	var all := tents(sim)
	for cell in all:
		if all[cell].has(settler.id):
			return cell
	return Colony.NOWHERE


## Whether someone is out of sight, in their tent or bunkhouse. `pitched` is what
## tents() gives.
static func is_inside(sim: Colony, settler: Settler, pitched: Dictionary[Vector2i, Array]) -> bool:
	if Needs.is_indoors(sim, settler):
		return true
	if settler.site != 0 and not Homesteads.is_settled(sim, settler) or settler.is_busy() or not settler.path.is_empty() or settler.refuses:
		return false
	var home := sim.building_by_id(settler.home)
	if home != null:
		return home.rect().grow(1).has_point(settler.cell())
	return pitched.has(settler.cell())


## Cells that are built on, or right beside something that is, and burned ground.
static func _kept_clear(sim: Colony) -> Dictionary[Vector2i, bool]:
	var cells: Dictionary[Vector2i, bool] = {}
	for building in sim.buildings:
		for cell in WorldMap.cells_in(building.rect().grow(1)):
			cells[cell] = true
		for cell in building.ground():
			cells[cell] = true
		for gate in building.gates:  # Nor in anyone's way.
			for cell in WorldMap.cells_in(Rect2i(gate, Vector2i.ONE).grow(2)):
				cells[cell] = true
	for burned in sim.ashes:
		for cell in WorldMap.cells_in(Rect2i(burned[0], burned[1], burned[2], burned[3])):
			cells[cell] = true
	cells.merge(sim.map.roads)
	for cell in sim.map.road_plan:
		cells[cell] = true
	return cells


## Open, level ground for `count` tents, the closest first, in rows with paths between.
## None are pitched across water.
static func _spots(
	sim: Colony, around: Rect2i, count: int, pitched: Dictionary[Vector2i, Array], kept_clear: Dictionary[Vector2i, bool]
) -> Array[Vector2i]:
	var found: Array[Vector2i] = []
	var queue := sim.map.cells_beside(around)
	var seen: Dictionary[Vector2i, bool] = {}
	for cell in queue:
		seen[cell] = true
	var next := 0
	while found.size() < count and next < queue.size() and next < FARTHEST:
		var cell := queue[next]
		next += 1
		if cell.x % APART == 0 and cell.y % APART == 0 and not kept_clear.has(cell) and not pitched.has(cell):
			if sim.map.slope_at(cell) == 0 and not sim.map.is_water(cell):
				found.append(cell)
		for step in WorldMap.ORTHOGONAL:
			var beside := cell + step
			if not seen.has(beside) and sim.map.is_walkable(beside) and not sim.map.is_water(beside):
				seen[beside] = true
				queue.append(beside)
	return found
