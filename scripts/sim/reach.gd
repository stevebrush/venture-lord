extends RefCounted
## On trial, in Survival (`sim.picks_work`): how far buildings reach, in whole cells. A building reaches the cells within so far of its
## middle, and any other that stands on one of them is near enough. The map lights those cells, so what counts can be seen.
## What stands beside a road is also near enough to whatever else stands along it, up to twice as far. That goes for what helps others, and
## not for what harms them, nor for a watch.

const B := preload("res://scripts/sim/balance.gd")
const Building := preload("res://scripts/sim/building.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Housing := preload("res://scripts/sim/housing.gd")
const Settler := preload("res://scripts/sim/settler.gd")
const WorldMap := preload("res://scripts/sim/world_map.gd")


## How far from their work people will sleep.
static func daily(sim: Colony) -> float:
	return B.NEEDS_WITHIN if sim.picks_work else B.EATS_WITHIN


static func middle(rect: Rect2i) -> Vector2:
	return Vector2(rect.position) + Vector2(rect.size - Vector2i.ONE) / 2.0


## How far the closest cell of `to` is from the middle of `from`. With `map`, it is less for what stands along the same road: see by_road().
static func gap(from: Rect2i, to: Rect2i, map: WorldMap = null) -> float:
	var at := middle(from)
	var straight := at.distance_to(Vector2(Vector2i(at.round()).clamp(to.position, to.end - Vector2i.ONE)))
	return straight if map == null else minf(straight, by_road(map, from, to))


static func touches(from: Rect2i, within: float, to: Rect2i, map: WorldMap = null) -> bool:
	return gap(from, to) <= within or map != null and by_road(map, from, to) <= within


static func cells(from: Rect2i, within: float, map: WorldMap = null) -> Array[Vector2i]:
	var found: Array[Vector2i] = []
	var at := middle(from)
	var far := ceili(within)
	for y in range(floori(at.y) - far, ceili(at.y) + far + 1):
		for x in range(floori(at.x) - far, ceili(at.x) + far + 1):
			if at.distance_to(Vector2(x, y)) <= within:
				found.append(Vector2i(x, y))
	if map == null or map.roads.is_empty():
		return found
	var there: Dictionary[Vector2i, bool] = {}
	for cell in found:
		there[cell] = true
	var road := along_road(map, from)
	for cell in road:
		if road[cell] <= within:
			there[cell] = true
			for step in WorldMap.ORTHOGONAL:
				there[cell + step] = true
	found.assign(there.keys())
	return found


# --- Along roads ---------------------------------------------------------------


## How far `to` is from `from` for someone who goes by road, if both stand right beside the same one, or INF. Each cell of road is worth
## half a cell, as people walk twice as fast there, so that a building reaches up to twice as far along it.
static func by_road(map: WorldMap, from: Rect2i, to: Rect2i) -> float:
	if map.roads.is_empty():
		return INF
	var road := along_road(map, from)
	var best := INF
	if not road.is_empty():
		for cell in _beside(to):
			best = minf(best, road.get(cell, INF))
	return best


## How far every cell of the road that a building stands beside is from it, by that road. The map keeps it until the roads change.
static func along_road(map: WorldMap, from: Rect2i) -> Dictionary[Vector2i, float]:
	if map.road_reach.has(from):
		return map.road_reach[from]
	var far: Dictionary[Vector2i, float] = {}
	var queue: Array[Vector2i] = []
	for cell in _beside(from):
		if map.roads.has(cell):
			far[cell] = middle(from).distance_to(Vector2(cell))
			queue.append(cell)
	var next := 0
	while next < queue.size():
		var cell := queue[next]
		next += 1
		for step in WorldMap.ORTHOGONAL:
			var on := cell + step
			var gone := far[cell] + B.COST_ROAD
			if map.roads.has(on) and gone < far.get(on, INF):
				far[on] = gone
				queue.append(on)
	map.road_reach[from] = far
	return far


## The cells along the sides of an area, but for those at its corners.
static func _beside(rect: Rect2i) -> Array[Vector2i]:
	var found: Array[Vector2i] = []
	for x in range(rect.position.x, rect.end.x):
		found.append(Vector2i(x, rect.position.y - 1))
		found.append(Vector2i(x, rect.end.y))
	for y in range(rect.position.y, rect.end.y):
		found.append(Vector2i(rect.position.x - 1, y))
		found.append(Vector2i(rect.end.x, y))
	return found


## How far a place is for someone who wants something there. If the place that they work at has it by road, so have they, wherever
## its work has taken them.
static func for_someone(sim: Colony, settler: Settler, place: Building) -> float:
	var straight := middle(place.rect()).distance_to(Vector2(settler.cell()))
	if sim.map.roads.is_empty():
		return straight
	var work := Housing.usual_work(sim, settler)
	return straight if work == null else minf(straight, by_road(sim.map, place.rect(), work.rect()))
