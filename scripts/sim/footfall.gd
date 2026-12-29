extends RefCounted
## On trial, in Survival (`sim.picks_work`): where people have walked in the last ten days or so, for the player to see while
## placing a building. Nothing in the simulation goes by it.

const Colony := preload("res://scripts/sim/colony.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const WorldMap := preload("res://scripts/sim/world_map.gd")

const STEP := 100  ## What one person walking over a cell counts for,
const STAYS := 90  ## and the percent of it that is left a day later.
const FEW := 3.0  ## Times a day, below which a cell shows nothing.
const ROUND := 14  ## Cells round a building that people would look for another way in.
const MANY := 3  ## Trips a day, from which it is worth telling,
const FARTHER := 2  ## and cells longer that each gets.


static func tread(sim: Colony, cell: Vector2i) -> void:
	var at := WorldMap.index_of(cell)
	sim.trod[at] = sim.trod.get(at, 0) + STEP


static func new_day(sim: Colony) -> void:
	for at: int in sim.trod.keys():
		sim.trod[at] = sim.trod[at] * STAYS / 100
		if sim.trod[at] < STEP / 4:
			sim.trod.erase(at)


## About how many times a day people cross a cell. In the first days there has been less time to count.
static func a_day(sim: Colony, cell: Vector2i) -> float:
	return sim.trod.get(WorldMap.index_of(cell), 0) / _counted(sim)


## What one trip a day comes to by now.
static func _counted(sim: Colony) -> float:
	return STEP * (1.0 - pow(STAYS / 100.0, clampi(sim.day() + 1, 1, 60))) / (1.0 - STAYS / 100.0)


## The cells that enough people cross to show, with how many times a day.
static func tracks(sim: Colony) -> Dictionary[Vector2i, float]:
	var found: Dictionary[Vector2i, float] = {}
	var one := _counted(sim)
	for at: int in sim.trod:
		if sim.trod[at] >= one * FEW:
			found[Vector2i(at % WorldMap.SIZE, at / WorldMap.SIZE)] = sim.trod[at] / one
	return found


## Whether people can't walk through a kind of building.
static func blocks(kind: String) -> bool:
	return kind == Defs.GRAVEYARD or not Defs.DEFS[kind].get("open", false)


## How many trips a day go through where a building would stand, and how many cells farther each would be: {"trips", "farther"},
## with -1 for the second if they would have to go right round the outside of what is looked at.
static func detour(sim: Colony, rect: Rect2i) -> Dictionary:
	var across := _through(sim, rect, true)
	var down := _through(sim, rect, false)
	var trips := maxf(across, down)
	if trips < MANY:
		return {"trips": 0, "farther": 0}
	var ends := _ends(sim, rect, across >= down)
	if ends.is_empty():
		return {"trips": 0, "farther": 0}
	var grid := AStarGrid2D.new()
	grid.region = rect.grow(ROUND).intersection(WorldMap.WHOLE)
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	grid.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	grid.update()
	for cell in WorldMap.cells_in(grid.region):
		grid.set_point_solid(cell, not sim.map.is_walkable(cell))
	var now := _long(grid.get_id_path(ends[0], ends[1]))
	grid.fill_solid_region(rect)
	var then := _long(grid.get_id_path(ends[0], ends[1]))
	return {"trips": roundi(trips), "farther": -1 if then == 0.0 else maxi(0, roundi(then - now))}


## Whether what detour() found is worth telling.
static func is_in_the_way(found: Dictionary) -> bool:
	return found["trips"] > 0 and (found["farther"] < 0 or found["farther"] >= FARTHER)


## The way that most people go over a cell: along one of the sides of cells, or from corner to corner.
static func heading(cells: Dictionary[Vector2i, float], cell: Vector2i) -> Vector2:
	var best := Vector2i.RIGHT
	var most := -1.0
	for way: Vector2i in [Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(1, -1)]:
		var there: float = cells.get(cell + way, 0.0) + cells.get(cell - way, 0.0)
		if there > most:
			most = there
			best = way
	return Vector2(best).normalized()


## How many go through it from side to side, or from top to bottom. Whoever does crosses every line of cells on the way, so it is as many as cross the quietest.
static func _through(sim: Colony, rect: Rect2i, is_across: bool) -> float:
	var fewest := INF
	for line in rect.size.x if is_across else rect.size.y:
		var crossed := 0.0
		for along in rect.size.y if is_across else rect.size.x:
			crossed += a_day(sim, rect.position + (Vector2i(line, along) if is_across else Vector2i(along, line)))
		fewest = minf(fewest, crossed)
	return fewest


## The busiest open cell just outside each of the two sides that people go in and out by.
static func _ends(sim: Colony, rect: Rect2i, is_across: bool) -> Array[Vector2i]:
	var found: Array[Vector2i] = []
	for far: bool in [false, true]:
		var side := Rect2i(rect.position.x - 1, rect.position.y, 1, rect.size.y) if is_across else Rect2i(rect.position.x, rect.position.y - 1, rect.size.x, 1)
		if far:
			side.position += Vector2i(rect.size.x + 1, 0) if is_across else Vector2i(0, rect.size.y + 1)
		var best := Colony.NOWHERE
		for cell in WorldMap.cells_in(side):
			if WorldMap.WHOLE.has_point(cell) and sim.map.is_walkable(cell) and (best == Colony.NOWHERE or a_day(sim, cell) > a_day(sim, best)):
				best = cell
		if best == Colony.NOWHERE:
			return []
		found.append(best)
	return found


static func _long(path: Array[Vector2i]) -> float:
	var total := 0.0
	for i in path.size() - 1:
		total += Vector2(path[i]).distance_to(path[i + 1])
	return total
