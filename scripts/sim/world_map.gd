extends RefCounted
## The land: terrain, heights, trees, what blocks the way, and finding a path across
## it. It is made by map_maker.gd.
##
## The sea can be on any side, or several. Nothing should take it to be in the east:
## ask seaward, inland(), leftward() or is_water().

const B := preload("res://scripts/sim/balance.gd")
const MapMaker := preload("res://scripts/sim/map_maker.gd")
const Place := preload("res://scripts/sim/place.gd")

enum Terrain { DEEP, SHALLOW, FORD, SAND, GRASS, MARSH }

const SIZE := 160
const WHOLE := Rect2i(0, 0, SIZE, SIZE)
const NEARBY := 5  ## How far to look first for a way round a new building.
const TREE_KINDS := 3
const OAK := 3  ## The kind that grows on dark earth, and nowhere else.
const ORTHOGONAL: Array[Vector2i] = [
	Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1),
]
const CUT_OFF := -1

const WALKS_KEPT := 24  ## Places.
const FAR_OFF := 1 << 30

var terrain := PackedByteArray()
## How high the ground is, in steps, at each corner of a cell. There is one more of
## them each way than there are cells.
var steps := PackedByteArray()
var trees: Dictionary[Vector2i, int] = {}  ## Cell to kind of tree.
var girdled: Dictionary[Vector2i, bool] = {}  ## Those that are dead on their feet. They can still be felled.
## Trees to be cut, and the id of the lumber camp whose people are to do it.
var marked: Dictionary[Vector2i, int] = {}
var cuts: Dictionary[Vector2i, int] = {}  ## Ticks of chopping done on a tree.
var stumps: Dictionary[Vector2i, bool] = {}
var solid: Dictionary[Vector2i, bool] = {}  ## Cells under finished buildings.
var landing := Vector2i.ZERO  ## Where the landing place goes.
var seaward := Vector2i.RIGHT  ## The way out to sea from there.
var start := Vector2i.ZERO  ## The cell just inland of it, where people set out from.
## Damp green ground where a spring is close below. A well here is always sweet.
var hollows: Dictionary[Vector2i, bool] = {}
## Rich black soil under big oaks, the best there is for corn.
var dark: Dictionary[Vector2i, bool] = {}
## Water that is part of a river and not the sea, and whether it is fresh: above the reach
## of the tide. The course is down the middle of it, from the mouth to as far up as it goes.
var river: Dictionary[Vector2i, bool] = {}
var course: Array[Vector2i] = []
## A salt creek that cuts the land behind the landing place off, but for a neck. It is
## counted as river too, but nobody fishes it or goes up it.
var creek: Dictionary[Vector2i, bool] = {}
## The neighbors' town: its middle, which is open ground, and what each house covers.
var town := Vector2i(-1, -1)
var houses: Array[Rect2i] = []
## The middles of the patches of dark earth and of the hollows, and which of them the
## neighbors have told the colony of and nobody has been to yet.
var fields: Array[Vector2i] = []
var greens: Array[Vector2i] = []
var told: Dictionary[Vector2i, bool] = {}
## Where the one spring comes up, far off, and the cells that its water runs down before the ground drinks it.
var spring := Vector2i(-1, -1)
var rill: Array[Vector2i] = []
var fort: Array[Vector2i] = []  ## The corners of ground that is marked out for one, or none. See fort.gd.
var glade := Vector2i(-1, -1)  ## Open ground behind the landing place. Only while the map is made.
var explored := PackedByteArray()  ## 1 for each cell that anyone has ever seen.
var explored_count := 0  ## Goes up as more is, so a view can tell when to look again.
var fish: Dictionary[Vector2i, int] = {}  ## Fishing spots. See Balance.FISH.
var known_fish: Dictionary[Vector2i, bool] = {}  ## Those explorers have found.
var deer: Dictionary[Vector2i, int] = {}  ## In each square of the map. See hunting.gd.

## Names, for the water off the shore if it is a great river, and the river that runs into
## it, or "". See Place.
var water := ""
var upstream := Vector2i.ZERO
var river_name := ""

var walled: Dictionary[Vector2i, bool] = {}  ## Inside a graveyard. People go round it. Not saved.

## On trial, in Survival: roads, and those that are only planned, with the work done so far on each cell. See roads.gd.
var roads: Dictionary[Vector2i, bool] = {}
var road_plan: Dictionary[Vector2i, int] = {}
var road_changes := 0  ## Goes up with each change to either, so that a view can tell when to look again. Not saved.

var _planned_reach: Dictionary[Rect2i, Dictionary] = {}  ## The same as if all that is planned were laid, and
var _planned_for := -1  ## the `road_changes` that it was worked out for.
var road_reach: Dictionary[Rect2i, Dictionary] = {}  ## How far each building is from the cells of its road. See reach.gd. Not saved.

var _astar := AStarGrid2D.new()
var _water: AStarGrid2D = null  ## The same for a boat. Made when it is first wanted.
var _slopes := PackedByteArray()  ## See slope_at().
var _walks: Dictionary[Rect2i, Dictionary] = {}  ## See walks().
var _open := PackedByteArray()  ## 1 for each cell that can be walked on.
var _region := PackedInt32Array()  ## Cells that can reach each other share a number.


## Which way north is, as a step: up, or on land that was drawn for a fort, to the corner at the top left.
func north() -> Vector2i:
	return Vector2i.UP if fort.is_empty() else Vector2i(-1, -1)


## Makes new land. `place` says what sort.
func generate(rng: RandomNumberGenerator, place := Place.new()) -> void:
	var dice := rng
	if place.map_seed >= 0:  # The same land every time, whatever else happens.
		dice = RandomNumberGenerator.new()
		dice.seed = place.map_seed
	MapMaker.new().make(self, dice, place)
	water = place.water
	upstream = place.upstream
	river_name = place.river_name
	explored.resize(SIZE * SIZE)
	explored.fill(0)
	explored_count = 0


## The way inland from the landing place.
func inland() -> Vector2i:
	return -seaward


## The way along the shore to the left, for someone looking out to sea.
func leftward() -> Vector2i:
	return Vector2i(seaward.y, -seaward.x)


## Whether something is to the left of the landing place, looking out to sea.
func is_left(cell: Vector2i) -> bool:
	var way := (cell - landing) * leftward()
	return way.x + way.y > 0


## The first of the sea straight out from somewhere, or back towards land from somewhere
## that is out at sea already. Rivers don't count.
func water_out_from(cell: Vector2i) -> Vector2i:
	while in_bounds(cell) and is_sea(cell):
		cell += inland()
	while in_bounds(cell) and not is_sea(cell):
		cell += seaward
	return cell


func is_explored(cell: Vector2i) -> bool:
	return in_bounds(cell) and explored[index_of(cell)] == 1


## Everything within `reach` of a cell has been seen.
func explore(cell: Vector2i, reach: int) -> void:
	for y in range(maxi(cell.y - reach, 0), mini(cell.y + reach + 1, SIZE)):
		var across := int(sqrt(reach * reach - (y - cell.y) * (y - cell.y)))
		var row := y * SIZE
		for at in range(row + maxi(cell.x - across, 0), row + mini(cell.x + across + 1, SIZE)):
			if explored[at] == 0:
				explored[at] = 1
				explored_count += 1


## Whether a cell is in the clearing the neighbors' town stands in.
func in_town(cell: Vector2i) -> bool:
	return town.x >= 0 and (cell - town).length_squared() <= B.TOWN_SIZE * B.TOWN_SIZE


## Nobody lives there any more. The clearing is good land that was planted for years.
func clear_town() -> void:
	for house in houses:
		unblock(house)
	houses.clear()
	for cell in cells_in(Rect2i(town, Vector2i.ONE).grow(B.TOWN_SIZE)):
		if in_town(cell) and in_bounds(cell) and terrain_at(cell) == Terrain.GRASS:
			dark[cell] = true
	fields.append(town)


func in_glade(cell: Vector2i) -> bool:
	return glade.x >= 0 and (cell - glade).length_squared() <= B.GLADE * B.GLADE


## How good the ground is for corn, as a percentage.
func soil_at(cell: Vector2i) -> int:
	if dark.has(cell):
		return B.SOIL_DARK
	return B.SOIL_MARSH if terrain_at(cell) == Terrain.MARSH else B.SOIL_ORDINARY


## One day of fish breeding, at a percentage of the usual pace. A spot that is half full
## does best.
func breed_fish(pace := 100) -> void:
	for cell in fish:
		var now := fish[cell]
		var most := B.MOST_FISH
		# The most this can be is a quarter of most * most, when half full.
		var born := now * (most - now) / (most * most / 4 / (B.FISH_A_WEEK / 7))
		fish[cell] = mini(most, now + maxi(born, B.FEWEST_A_DAY) * pace / 100)


func in_bounds(cell: Vector2i) -> bool:
	return Rect2i(0, 0, SIZE, SIZE).has_point(cell)


func terrain_at(cell: Vector2i) -> Terrain:
	return terrain[index_of(cell)] as Terrain


## Fords count, though people can wade them.
func is_water(cell: Vector2i) -> bool:
	return terrain_at(cell) <= Terrain.FORD


func is_sea(cell: Vector2i) -> bool:
	return is_water(cell) and not river.has(cell)


## How high a corner of a cell is, in steps. The first of a cell's corners has the
## same numbers as the cell.
func step_at(corner: Vector2i) -> int:
	return steps[corner.y * (SIZE + 1) + corner.x]


## Steps from the lowest corner of a cell to the highest.
func slope_at(cell: Vector2i) -> int:
	return _slopes[index_of(cell)]


## Whether all of an area is level, and at one height.
func is_level(rect: Rect2i) -> bool:
	var high := step_at(rect.position)
	return cells_in(rect).all(func(cell: Vector2i) -> bool: return slope_at(cell) == 0 and step_at(cell) == high)


## Whether no cell of an area has more than this many steps from top to bottom.
func is_gentle(rect: Rect2i, most: int) -> bool:
	return cells_in(rect).all(func(cell: Vector2i) -> bool: return slope_at(cell) <= most)


## Sets the height of every corner, and works out what follows from it.
func set_steps(heights: PackedInt32Array) -> void:
	steps.resize(heights.size())
	for i in heights.size():
		steps[i] = heights[i]
	_find_slopes()
	_find_open()
	_region = _label_regions()


func _find_slopes() -> void:
	_slopes.resize(SIZE * SIZE)
	if steps.is_empty():  # All of it is level.
		steps.resize((SIZE + 1) * (SIZE + 1))
	for y in SIZE:
		for x in SIZE:
			var at := y * (SIZE + 1) + x
			var a := steps[at]
			var b := steps[at + 1]
			var c := steps[at + SIZE + 1]
			var d := steps[at + SIZE + 2]
			_slopes[y * SIZE + x] = maxi(maxi(a, b), maxi(c, d)) - mini(mini(a, b), mini(c, d))


func _find_open() -> void:
	_walks.clear()
	_open.resize(SIZE * SIZE)
	for at in SIZE * SIZE:
		_open[at] = int(terrain[at] > Terrain.SHALLOW and _slopes[at] < B.STEEP)
	for cell in solid:
		_open[index_of(cell)] = 0


func is_walkable(cell: Vector2i) -> bool:
	return in_bounds(cell) and _open[index_of(cell)] == 1


## Whether anyone could stand here if nothing were built on it.
func is_ground(cell: Vector2i) -> bool:
	return in_bounds(cell) and terrain[index_of(cell)] > Terrain.SHALLOW and _slopes[index_of(cell)] < B.STEEP


func move_cost(cell: Vector2i) -> float:
	if roads.has(cell):
		return (B.COST_OPEN + _slopes[index_of(cell)] * B.COST_SLOPE) * B.COST_ROAD
	var kind := terrain_at(cell)
	var cost := B.COST_MARSH if kind == Terrain.MARSH else (B.COST_FORD if kind == Terrain.FORD else B.COST_OPEN)
	if trees.has(cell):
		cost += B.COST_TREE
	return cost + _slopes[index_of(cell)] * B.COST_SLOPE


## What path-finding makes of a cell, which is more than it takes to walk on it if people had
## better go round.
func _path_cost(cell: Vector2i) -> float:
	return move_cost(cell) + (B.COST_WALLED if walled.has(cell) else 0.0)


## The same as path-finding needs it. It never looks for a way easier than 1 a cell, so once there are roads, or plans for any, all costs go up alike.
func _weight(cell: Vector2i) -> float:
	return _path_cost(cell) / B.COST_ROAD if _has_roads() else _path_cost(cell)


func _has_roads() -> bool:
	return not (roads.is_empty() and road_plan.is_empty())


func plan_road(cells: Array[Vector2i]) -> void:
	var is_first := not _has_roads()
	for cell in cells:
		road_plan[cell] = 0
	road_changes += 1
	if is_first and _has_roads():
		_weigh_all()


func _weigh_all() -> void:
	for each in cells_in(WHOLE):
		_astar.set_point_weight_scale(each, _weight(each))


## Answers something as if every road that is planned were laid, for where to put a building, and leaves all as it was. Finding the way
## takes a little longer to get ready, so say if it will be asked for.
func as_if_laid(ask: Callable, finds_ways := false) -> Variant:
	var added: Array[Vector2i] = []
	for cell in road_plan:
		if not roads.has(cell):
			added.append(cell)
	var weighed: Array = road_plan.keys() if finds_ways else []
	var before := road_reach
	if not added.is_empty():
		if _planned_for != road_changes:
			_planned_for = road_changes
			_planned_reach = {}
		road_reach = _planned_reach
	for cell in added:
		roads[cell] = true
	for cell: Vector2i in weighed:
		_astar.set_point_weight_scale(cell, _weight(cell))
	var answer: Variant = ask.call()
	for cell in added:
		roads.erase(cell)
	for cell: Vector2i in weighed:
		_astar.set_point_weight_scale(cell, _weight(cell))
	road_reach = before
	return answer


func lay_road(cell: Vector2i) -> void:
	trees.erase(cell)
	stumps.erase(cell)
	var is_first := not _has_roads()
	road_plan.erase(cell)
	roads[cell] = true
	_change_road(cell, is_first)


## Takes up a road, or a plan for one.
func drop_road(cell: Vector2i) -> void:
	var was_planned := road_plan.erase(cell)
	if roads.erase(cell) or was_planned:
		_change_road(cell, not _has_roads())


func _change_road(cell: Vector2i, is_all: bool) -> void:
	road_changes += 1
	road_reach.clear()
	if is_all:
		_weigh_all()
	else:
		_astar.set_point_weight_scale(cell, _weight(cell))


func fell_tree(cell: Vector2i) -> void:
	trees.erase(cell)
	marked.erase(cell)
	cuts.erase(cell)
	girdled.erase(cell)
	stumps[cell] = true
	_astar.set_point_weight_scale(cell, _weight(cell))


func clear_stumps(rect: Rect2i) -> void:
	for cell in cells_in(rect):
		stumps.erase(cell)


func block(rect: Rect2i) -> void:
	for cell in cells_in(rect):
		solid[cell] = true
		drop_road(cell)
		_open[index_of(cell)] = 0
		stumps.erase(cell)
		_astar.set_point_solid(cell, true)
	_region = _label_regions()
	_walks.clear()


## Has people go round a place that only its own crew have any business in.
func wall_in(rect: Rect2i, is_walled := true) -> void:
	for cell in cells_in(rect):
		if is_walled:
			walled[cell] = true
		else:
			walled.erase(cell)
		_astar.set_point_weight_scale(cell, _weight(cell))


## Opens ground up again once what stood on it is gone.
func unblock(rect: Rect2i) -> void:
	_walks.clear()
	for cell in cells_in(rect):
		solid.erase(cell)
		_open[index_of(cell)] = int(terrain_at(cell) > Terrain.SHALLOW and slope_at(cell) < B.STEEP)
		_astar.set_point_solid(cell, not is_walkable(cell))
		_astar.set_point_weight_scale(cell, _weight(cell))
	_region = _label_regions()


## Blocks or opens single cells, such as those of a palisade, all at once.
func set_solid(cells: Array[Vector2i], is_solid: bool) -> void:
	_walks.clear()
	for cell in cells:
		if is_solid:
			solid[cell] = true
			drop_road(cell)
		else:
			solid.erase(cell)
		_open[index_of(cell)] = int(not is_solid and terrain_at(cell) > Terrain.SHALLOW and slope_at(cell) < B.STEEP)
		_astar.set_point_solid(cell, not is_walkable(cell))
		_astar.set_point_weight_scale(cell, _weight(cell))
	_region = _label_regions()


## The same as _region, but as if there were nothing on the ground except what is in `blocked`.
func ground_regions(blocked: Array[Vector2i]) -> PackedInt32Array:
	var open := PackedByteArray()
	open.resize(SIZE * SIZE)
	for i in SIZE * SIZE:
		open[i] = int(terrain[i] > Terrain.SHALLOW and _slopes[i] < B.STEEP)
	for cell in blocked:
		open[index_of(cell)] = 0
	var labels := PackedInt32Array()
	labels.resize(SIZE * SIZE)
	labels.fill(CUT_OFF)
	var next := 0
	for start in SIZE * SIZE:
		if open[start] == 1 and labels[start] == CUT_OFF:
			_spread(start, next, labels, open)
			next += 1
	return labels


## For each cell of the map, 0 if it could be reached from here with these blocked.
func reached_from(from: Vector2i, blocked: Array[Vector2i]) -> PackedInt32Array:
	var open := _open.duplicate()
	for cell in blocked:
		open[index_of(cell)] = 0
	var labels := PackedInt32Array()
	labels.resize(SIZE * SIZE)
	labels.fill(CUT_OFF)
	if open[index_of(from)] == 1:
		_spread(index_of(from), 0, labels, open)
	return labels


func reachable(from: Vector2i, to: Vector2i) -> bool:
	if not in_bounds(to):
		return false
	var region := _region[index_of(from)]
	return region != CUT_OFF and region == _region[index_of(to)]


## How far people walk from a place to each cell round it, in cells, for those within `most` of it that way. What lies across a
## creek is as far off as the way round. `most` is always the same for a place. Worked out once, until something else is in the way or gone from it.
func walks(rect: Rect2i, most: int) -> Dictionary:
	if _walks.has(rect):
		return _walks[rect]
	if _walks.size() > WALKS_KEPT:  # Each spot that the player thought of for a camp.
		_walks.clear()
	# In sevenths of a cell, so that going slantwise is ten of them, and nearly right.
	var far: Dictionary[int, int] = {}
	var rings: Array[PackedInt32Array] = []
	rings.resize(most * 7 + 11)
	for cell in cells_in(rect.grow(1)):
		if is_walkable(cell):
			far[index_of(cell)] = 0
			rings[0].append(index_of(cell))
	for ring in most * 7 + 1:
		var i := 0
		while i < rings[ring].size():
			var at := rings[ring][i]
			i += 1
			if far[at] < ring:
				continue
			var x := at % SIZE
			var west := x > 0 and _open[at - 1] == 1
			var east := x < SIZE - 1 and _open[at + 1] == 1
			var north_of := at >= SIZE and _open[at - SIZE] == 1
			var south_of := at < SIZE * (SIZE - 1) and _open[at + SIZE] == 1
			for way: Array in [
				[west, -1, 7], [east, 1, 7], [north_of, -SIZE, 7], [south_of, SIZE, 7],
				[west and north_of, -SIZE - 1, 10], [east and north_of, 1 - SIZE, 10], [west and south_of, SIZE - 1, 10], [east and south_of, SIZE + 1, 10],
			]:
				if not way[0]:
					continue
				var to: int = at + way[1]
				var gap: int = ring + way[2]
				if _open[to] == 1 and gap < far.get(to, FAR_OFF):
					far[to] = gap
					rings[gap].append(to)
	var found := {}
	for at in far:
		if far[at] <= most * 7:
			found[Vector2i(at % SIZE, at / SIZE)] = far[at] / 7.0
	_walks[rect] = found
	return found


## Steps from one cell to another, leaving out the starting cell. Empty when
## already there or when there is no way through.
func find_path(from: Vector2i, to: Vector2i) -> Array[Vector2i]:
	var path: Array[Vector2i] = []
	if from == to or not reachable(from, to):
		return path
	path = _astar.get_id_path(from, to)
	path.remove_at(0)
	return path


## Walks for one tick, taking steps off the path as they are reached. Returns the
## new position.
## `pace` is how fast, as a percentage of the usual.
func walk(pos: Vector2, path: Array[Vector2i], pace := 100) -> Vector2:
	var effort := B.WALK_SPEED * pace / 100.0
	while effort > 0.0 and not path.is_empty():
		var next := Vector2(path[0])
		var cost := move_cost(path[0])
		var gap := pos.distance_to(next)
		if gap * cost > effort:
			return pos.move_toward(next, effort / cost)
		pos = next
		path.remove_at(0)
		effort -= gap * cost
	return pos


## How hard it is to get a boat across a cell of water. At a ford they have to get out and
## drag it.
func row_cost(cell: Vector2i) -> float:
	return B.COST_DRAG if terrain_at(cell) == Terrain.FORD else B.COST_OPEN


## The same as find_path(), by water. It keeps off the land where there is room to.
func find_water_path(from: Vector2i, to: Vector2i) -> Array[Vector2i]:
	var path: Array[Vector2i] = []
	if _water == null:
		_make_water()
	if from == to or not in_bounds(from) or not in_bounds(to) or not is_water(from) or not is_water(to):
		return path
	path = _water.get_id_path(from, to)
	if not path.is_empty():
		path.remove_at(0)
	return path


## The water never changes, so this is only done once.
func _make_water() -> void:
	_water = AStarGrid2D.new()
	_water.region = WHOLE
	_water.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_water.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	_water.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	_water.update()
	for cell in cells_in(WHOLE):
		if not is_water(cell):
			_water.set_point_solid(cell, true)
			continue
		var is_close := ORTHOGONAL.any(func(step: Vector2i) -> bool: return in_bounds(cell + step) and not is_water(cell + step))
		_water.set_point_weight_scale(cell, row_cost(cell) + (B.COST_CLOSE if is_close else 0.0))


## True if building on these cells would leave any land cut off from the rest.
## `planned` are other footprints that will also block the way once built.
func would_cut_off(from: Vector2i, rect: Rect2i, planned: Array[Rect2i]) -> bool:
	var blocked: Dictionary[Vector2i, bool] = {}
	for other in planned:
		for cell in cells_in(other):
			blocked[cell] = true
	if _has_way_round(from, rect, blocked):
		return false
	var before := _count_reachable(from, blocked)
	for cell in cells_in(rect):
		blocked[cell] = true
	return _count_reachable(from, blocked) != before - rect.get_area()


## True if people could step from any side of these cells to any other without
## going far, so building there can't matter to anyone. Saves searching the
## whole map for most spots.
func _has_way_round(from: Vector2i, rect: Rect2i, blocked: Dictionary[Vector2i, bool]) -> bool:
	var sides := cells_beside(rect).filter(func(cell: Vector2i) -> bool: return not blocked.has(cell))
	if sides.is_empty() or not reachable(from, sides[0]):
		return false
	var area := rect.grow(NEARBY)
	var seen: Dictionary[Vector2i, bool] = {sides[0]: true}
	var queue: Array[Vector2i] = [sides[0]]
	while not queue.is_empty():
		var cell: Vector2i = queue.pop_back()
		for step in ORTHOGONAL:
			var next := cell + step
			if seen.has(next) or blocked.has(next) or rect.has_point(next):
				continue
			if area.has_point(next) and is_walkable(next):
				seen[next] = true
				queue.append(next)
	return sides.all(func(cell: Vector2i) -> bool: return seen.has(cell))


## Walkable cells that share an edge with the rectangle.
func cells_beside(rect: Rect2i) -> Array[Vector2i]:
	var found: Array[Vector2i] = []
	for y in range(rect.position.y - 1, rect.end.y + 1):
		for x in range(rect.position.x - 1, rect.end.x + 1):
			var in_x := x >= rect.position.x and x < rect.end.x
			var in_y := y >= rect.position.y and y < rect.end.y
			if in_x != in_y and is_walkable(Vector2i(x, y)):
				found.append(Vector2i(x, y))
	return found


static func cells_in(rect: Rect2i) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for y in range(rect.position.y, rect.end.y):
		for x in range(rect.position.x, rect.end.x):
			cells.append(Vector2i(x, y))
	return cells


## Walking distance across open ground, allowing diagonal steps.
static func distance(a: Vector2i, b: Vector2i) -> float:
	var d := (a - b).abs()
	return maxi(d.x, d.y) + mini(d.x, d.y) * 0.4142


## Prepares path-finding from the current terrain, trees and buildings.
func rebuild_paths() -> void:
	_water = null
	_find_slopes()
	_find_open()
	_astar.region = Rect2i(0, 0, SIZE, SIZE)
	_astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_astar.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	_astar.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	_astar.update()
	_astar.fill_solid_region(WHOLE, false)  # It remembers what was there before.
	_astar.fill_weight_scale_region(WHOLE, 1.0)
	for cell in cells_in(WHOLE):
		if is_walkable(cell):
			_astar.set_point_weight_scale(cell, _weight(cell))
		else:
			_astar.set_point_solid(cell, true)
	_region = _label_regions()


func to_dict() -> Dictionary:
	return {
		"terrain": terrain.hex_encode(),
		"steps": steps.hex_encode(),
		"trees": _number_list(trees),
		"cuts": _number_list(cuts),
		"hollows": _cell_list(hollows.keys()),
		"dark": _cell_list(dark.keys()),
		"fish": _number_list(fish),
		"known_fish": _cell_list(known_fish.keys()),
		"deer": _number_list(deer),
		"explored": explored.hex_encode(),
		"marked": _number_list(marked),
		"stumps": _cell_list(stumps.keys()),
		"roads": _cell_list(roads.keys()),
		"road_plan": _number_list(road_plan),
		"girdled": _cell_list(girdled.keys()),
		"solid": _cell_list(solid.keys()),
		"landing": [landing.x, landing.y],
		"seaward": [seaward.x, seaward.y],
		"start": [start.x, start.y],
		"river": _number_list(_as_numbers(river)),
		"course": course.map(func(cell: Vector2i) -> Array: return [cell.x, cell.y]),
		"creek": _cell_list(creek.keys()),
		"water": water,
		"upstream": [upstream.x, upstream.y],
		"river_name": river_name,
		"fields": _as_pairs(fields),
		"greens": _as_pairs(greens),
		"spring": [spring.x, spring.y],
		"rill": _as_pairs(rill),
		"told": _cell_list(told.keys()),
		"town": [town.x, town.y],
		"fort": fort.map(func(cell: Vector2i) -> Array: return [cell.x, cell.y]),
		"houses": houses.map(func(each: Rect2i) -> Array:
			return [each.position.x, each.position.y, each.size.x, each.size.y]),
	}


func from_dict(data: Dictionary) -> void:
	terrain = String(data["terrain"]).hex_decode()
	steps = String(data["steps"]).hex_decode()
	_read_numbers(data["trees"], trees)
	_read_numbers(data["cuts"], cuts)
	_read_numbers(data["marked"], marked)
	_read_cells(data["hollows"], hollows)
	_read_cells(data["dark"], dark)
	_read_numbers(data["fish"], fish)
	_read_cells(data["known_fish"], known_fish)
	_read_numbers(data["deer"], deer)
	explored = String(data["explored"]).hex_decode()
	explored_count = explored.count(1)
	_read_cells(data["stumps"], stumps)
	_read_cells(data["girdled"], girdled)
	_read_cells(data["roads"], roads)
	_read_numbers(data["road_plan"], road_plan)
	road_changes += 1
	road_reach.clear()
	_read_cells(data["solid"], solid)
	landing = Vector2i(int(data["landing"][0]), int(data["landing"][1]))
	seaward = Vector2i(int(data["seaward"][0]), int(data["seaward"][1]))
	start = Vector2i(int(data["start"][0]), int(data["start"][1]))
	river.clear()
	for entry: Array in data["river"]:
		river[Vector2i(int(entry[0]), int(entry[1]))] = int(entry[2]) == 1
	course.clear()
	for entry: Array in data["course"]:
		course.append(Vector2i(int(entry[0]), int(entry[1])))
	_read_cells(data["creek"], creek)
	water = data["water"]
	upstream = Vector2i(int(data["upstream"][0]), int(data["upstream"][1]))
	river_name = data["river_name"]
	_read_pairs(data["fields"], fields)
	_read_pairs(data["greens"], greens)
	spring = Vector2i(int(data["spring"][0]), int(data["spring"][1]))
	_read_pairs(data["rill"], rill)
	_read_cells(data["told"], told)
	town = Vector2i(int(data["town"][0]), int(data["town"][1]))
	fort.clear()
	for each: Array in data["fort"]:
		fort.append(Vector2i(int(each[0]), int(each[1])))
	houses.clear()
	for each: Array in data["houses"]:
		houses.append(Rect2i(int(each[0]), int(each[1]), int(each[2]), int(each[3])))
	rebuild_paths()


static func sorted_cells(cells: Array) -> Array[Vector2i]:
	var list: Array[Vector2i] = []
	list.assign(cells)
	list.sort()
	return list


func _cell_list(cells: Array) -> Array:
	var list := []
	for cell in sorted_cells(cells):
		list.append([cell.x, cell.y])
	return list


func _read_cells(list: Array, into: Dictionary[Vector2i, bool]) -> void:
	into.clear()
	for entry: Array in list:
		into[Vector2i(int(entry[0]), int(entry[1]))] = true


static func _as_pairs(cells: Array[Vector2i]) -> Array:
	return cells.map(func(cell: Vector2i) -> Array: return [cell.x, cell.y])


static func _read_pairs(list: Array, into: Array[Vector2i]) -> void:
	into.clear()
	for entry: Array in list:
		into.append(Vector2i(int(entry[0]), int(entry[1])))


static func _as_numbers(flags: Dictionary[Vector2i, bool]) -> Dictionary[Vector2i, int]:
	var numbers: Dictionary[Vector2i, int] = {}
	for cell in flags:
		numbers[cell] = int(flags[cell])
	return numbers


func _number_list(numbers: Dictionary[Vector2i, int]) -> Array:
	var list := []
	for cell in sorted_cells(numbers.keys()):
		list.append([cell.x, cell.y, numbers[cell]])
	return list


func _read_numbers(list: Array, into: Dictionary[Vector2i, int]) -> void:
	into.clear()
	for entry: Array in list:
		into[Vector2i(int(entry[0]), int(entry[1]))] = int(entry[2])


## Where a cell is in the lists that have an entry for every cell.
static func index_of(cell: Vector2i) -> int:
	return cell.y * SIZE + cell.x


## Gives each area of land that can be walked across a number of its own. Works on
## plain numbers, as it is done over the whole map whenever a building goes up.
func _label_regions() -> PackedInt32Array:
	var labels := PackedInt32Array()
	labels.resize(SIZE * SIZE)
	labels.fill(CUT_OFF)
	var next := 0
	for start in SIZE * SIZE:
		if _open[start] == 1 and labels[start] == CUT_OFF:
			_spread(start, next, labels, _open)
			next += 1
	return labels


func _count_reachable(from: Vector2i, blocked: Dictionary[Vector2i, bool]) -> int:
	var open := _open.duplicate()
	for cell in blocked:
		if in_bounds(cell):
			open[index_of(cell)] = 0
	if open[index_of(from)] == 0:
		return 0
	var labels := PackedInt32Array()
	labels.resize(SIZE * SIZE)
	labels.fill(CUT_OFF)
	return _spread(index_of(from), 0, labels, open)


## Puts a label on every cell that can be reached from one. Returns how many.
static func _spread(start: int, label: int, labels: PackedInt32Array, open: PackedByteArray) -> int:
	var queue := PackedInt32Array([start])
	labels[start] = label
	var next := 0
	while next < queue.size():
		var at := queue[next]
		next += 1
		var x := at % SIZE
		if x > 0 and open[at - 1] == 1 and labels[at - 1] == CUT_OFF:
			labels[at - 1] = label
			queue.append(at - 1)
		if x < SIZE - 1 and open[at + 1] == 1 and labels[at + 1] == CUT_OFF:
			labels[at + 1] = label
			queue.append(at + 1)
		if at >= SIZE and open[at - SIZE] == 1 and labels[at - SIZE] == CUT_OFF:
			labels[at - SIZE] = label
			queue.append(at - SIZE)
		if at < SIZE * (SIZE - 1) and open[at + SIZE] == 1 and labels[at + SIZE] == CUT_OFF:
			labels[at + SIZE] = label
			queue.append(at + SIZE)
	return queue.size()
