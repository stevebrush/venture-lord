extends RefCounted
## The tents of everyone who has no roof, and where people go when they have nothing to
## do: into their tent, or their bunkhouse. Tents are pitched round the landing place or
## the storehouses, wherever their people gather, and take no room: anything can be built
## there, and they are pitched somewhere else.

const Building := preload("res://scripts/sim/building.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Settler := preload("res://scripts/sim/settler.gd")
const Tasks := preload("res://scripts/sim/tasks.gd")
const WorldMap := preload("res://scripts/sim/world_map.gd")

const PER_TENT := 5
const APART := 2  ## Cells from one tent to the next.
const FARTHEST := 600  ## Cells looked at before giving up on finding room.


## Who sleeps in each tent, by its cell.
static func tents(sim: Colony) -> Dictionary[Vector2i, Array]:
	var groups: Dictionary[int, Array] = {}  # By where they gather.
	for settler in sim.settlers:
		if settler.home == 0:
			var place := settler.gathers_at if sim.building_by_id(settler.gathers_at) != null else 0
			if not groups.has(place):
				groups[place] = []
			groups[place].append(settler.id)
	var pitched: Dictionary[Vector2i, Array] = {}
	var kept_clear := _kept_clear(sim)
	for place: int in groups:
		var people: Array = groups[place]
		var around := Rect2i(Tasks.gathering_cell(sim), Vector2i.ONE)
		if place != 0:
			around = sim.building_by_id(place).rect()
		var spots := _spots(sim, around, ceili(people.size() / float(PER_TENT)), pitched, kept_clear)
		for i in spots.size():
			pitched[spots[i]] = people.slice(i * PER_TENT, (i + 1) * PER_TENT)
	return pitched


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
	if settler.site != 0 or settler.is_busy() or not settler.path.is_empty() or settler.refuses:
		return false
	var home := sim.building_by_id(settler.home)
	if home != null:
		return home.rect().grow(1).has_point(settler.cell())
	return pitched.has(settler.cell())


## Cells that are built on, or right beside something that is.
static func _kept_clear(sim: Colony) -> Dictionary[Vector2i, bool]:
	var cells: Dictionary[Vector2i, bool] = {}
	for building in sim.buildings:
		for cell in WorldMap.cells_in(building.rect().grow(1)):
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
