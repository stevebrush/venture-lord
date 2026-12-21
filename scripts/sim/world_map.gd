extends RefCounted
## The land: terrain, trees, what blocks the way, and finding a path across it.

const B := preload("res://scripts/sim/balance.gd")
const Hills := preload("res://scripts/sim/hills.gd")

enum Terrain { DEEP, SHALLOW, SAND, GRASS, MARSH }

const SIZE := 160
const WHOLE := Rect2i(0, 0, SIZE, SIZE)
const SEA := 18.0  ## About how wide the sea is, along the far edge.
const BAY := 9.0  ## How far the shore can wander either way.
const BEACH := 2.5  ## Tiles of sand.
## Behind that is marsh, about this deep, with fingers of dry ground running through
## it. The higher DRY_WAYS, up to 1, the fewer of them.
const MARSH_DEPTH := 4.5
const MARSH_WANDERS := 2.0
const DRY_WAYS := 0.24
const NEAREST_WAY := Vector2i(6, 11)  ## Rows from the landing place to one there always is.
const THICKEST_AT := 30.0  ## Woods stop getting thicker this far inland.
const NEARBY := 5  ## How far to look first for a way round a new building.
const TREE_KINDS := 3
const OAK := 3  ## The kind that grows on dark earth, and nowhere else.
const ORTHOGONAL: Array[Vector2i] = [
	Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1),
]
const CUT_OFF := -1

var terrain := PackedByteArray()
## How high the ground is, in steps, at each corner of a cell. There is one more of
## them each way than there are cells.
var steps := PackedByteArray()
var trees: Dictionary[Vector2i, int] = {}  ## Cell to kind of tree.
## Trees to be cut, and the id of the lumber camp whose people are to do it.
var marked: Dictionary[Vector2i, int] = {}
var cuts: Dictionary[Vector2i, int] = {}  ## Ticks of chopping done on a tree.
var stumps: Dictionary[Vector2i, bool] = {}
var solid: Dictionary[Vector2i, bool] = {}  ## Cells under finished buildings.
var landing := Vector2i.ZERO  ## Where the landing place goes.
## Damp green ground where a spring is close below. A well here is always sweet.
var hollows: Dictionary[Vector2i, bool] = {}
## Rich black soil under big oaks, the best there is for corn.
var dark: Dictionary[Vector2i, bool] = {}
var fish: Dictionary[Vector2i, int] = {}  ## Fishing spots. See Balance.FISH.
var known_fish: Dictionary[Vector2i, bool] = {}  ## Those explorers have found.

var _astar := AStarGrid2D.new()
var _slopes := PackedByteArray()  ## See slope_at().
var _open := PackedByteArray()  ## 1 for each cell that can be walked on.
var _region := PackedInt32Array()  ## Cells that can reach each other share a number.


func generate(rng: RandomNumberGenerator) -> void:
	var coast := _noise(rng, 0.05)
	var forest := _noise(rng, 0.09)
	var wet := _noise(rng, 0.07)
	var glades := _noise(rng, 0.028)  # Deep woods and open country, on a large scale.
	terrain.resize(SIZE * SIZE)
	trees.clear()

	var middle := SIZE / 2
	for y in SIZE:
		var shore := SIZE - SEA + coast.get_noise_1d(y) * BAY
		var firm := BEACH + MARSH_DEPTH + forest.get_noise_2d(y, 900.0) * MARSH_WANDERS
		for x in SIZE:
			var cell := Vector2i(x, y)
			var inland := shore - x
			var kind := Terrain.GRASS
			if inland < -3.0:
				kind = Terrain.DEEP
			elif inland < 0.0:
				kind = Terrain.SHALLOW
			elif inland < BEACH:
				kind = Terrain.SAND
			elif inland < firm:
				# Stretched towards the land, so that what is dry runs right across.
				if wet.get_noise_2d(y, 500.0 + inland * 0.4) < DRY_WAYS:
					kind = Terrain.MARSH
			elif wet.get_noise_2d(x, y) > 0.34:
				kind = Terrain.MARSH
			terrain[_index(cell)] = kind

			# Woods thicken inland, with clearings where the noise is low.
			var density := clampf(0.3 + minf(inland, THICKEST_AT) * 0.015 + (
				forest.get_noise_2d(x, y) * 0.8 + glades.get_noise_2d(x, y) * 1.5
			), 0.0, 0.92)
			if inland < 5.0:
				density *= 0.3
			var roll := rng.randf()
			var tree_kind := rng.randi_range(0, TREE_KINDS - 1)
			if kind == Terrain.GRASS and roll < density:
				trees[cell] = tree_kind
			elif kind == Terrain.MARSH and roll < density * 0.25:
				trees[cell] = tree_kind

	# The ships put in halfway along the shore, on a strip of open beach.
	var shore_x := SIZE - SEA + coast.get_noise_1d(middle) * BAY
	landing = Vector2i(int(shore_x) - 3, middle - 1)
	for y in range(-3, 5):
		for x in range(-3, 5):
			var cell := landing + Vector2i(x, y)
			trees.erase(cell)
			if Rect2i(-1, -1, 4, 4).has_point(Vector2i(x, y)):
				terrain[_index(cell)] = Terrain.SAND
	_make_dry_way(rng.seed)
	rebuild_paths()
	_make_hollows(rng.seed)
	_make_dark_earth(rng.seed)
	Hills.new().raise(self, rng.seed)
	for cell: Vector2i in trees.keys():
		if slope_at(cell) >= B.STEEP:
			trees.erase(cell)
	rebuild_paths()


## Makes sure there is one way through the marsh close to the landing place.
func _make_dry_way(seed_value: int) -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = seed_value * 17 + 3
	var row := landing.y + dice.randi_range(NEAREST_WAY.x, NEAREST_WAY.y) * (1 if dice.randf() < 0.5 else -1)
	for x in range(landing.x - int(MARSH_DEPTH + MARSH_WANDERS) - 6, SIZE):
		row += dice.randi_range(-1, 1) if x % 3 == 0 else 0
		for y in range(row - 1, row + 2):
			if terrain_at(Vector2i(x, y)) == Terrain.MARSH:
				terrain[_index(Vector2i(x, y))] = Terrain.GRASS


## Scatters the green hollows inland, the first of them not too far from the
## landing place. They have their own dice, so the rest of a map doesn't depend on
## them. Nothing but ferns grows in one.
func _make_hollows(seed_value: int) -> void:
	hollows.clear()
	var dice := RandomNumberGenerator.new()
	dice.seed = seed_value * 31 + 7
	var middles: Array[Vector2i] = []
	for attempt in 4000:
		if middles.size() >= B.HOLLOWS:
			break
		var middle := _somewhere(dice, 3, B.FIRST_HOLLOW.y if middles.is_empty() else SIZE)
		var inland := landing.x - middle.x
		if inland < B.HOLLOW_INLAND.x or inland > B.HOLLOW_INLAND.y:
			continue
		var gap := distance(middle, landing)
		if middles.is_empty() and (gap < B.FIRST_HOLLOW.x or gap > B.FIRST_HOLLOW.y):
			continue
		if gap < B.FIRST_HOLLOW.x or not reachable(landing - Vector2i(1, 0), middle):
			continue
		if middles.any(func(other: Vector2i) -> bool: return distance(middle, other) < B.HOLLOWS_APART):
			continue
		var cells: Array[Vector2i] = []
		for cell in cells_in(Rect2i(middle - Vector2i(3, 3), Vector2i(7, 7))):
			var edge := B.HOLLOW_SIZE + dice.randf_range(-0.3, 0.3)
			if Vector2(cell - middle).length() <= edge:
				cells.append(cell)
		if cells.any(func(cell: Vector2i) -> bool: return terrain_at(cell) != Terrain.GRASS):
			continue
		middles.append(middle)
		for cell in cells:
			hollows[cell] = true
			if trees.erase(cell):
				_astar.set_point_weight_scale(cell, move_cost(cell))


## Scatters the patches of dark earth inland, the first of them near the closest
## hollow, so that every map has a good place for a town. Someone has farmed each
## of them before, and left the middle of it open.
func _make_dark_earth(seed_value: int) -> void:
	dark.clear()
	if hollows.is_empty():
		return
	var dice := RandomNumberGenerator.new()
	dice.seed = seed_value * 53 + 11
	var spring: Vector2i = hollows.keys()[0]  # The first made is the closest.
	var middles: Array[Vector2i] = []
	for attempt in 8000:
		if middles.size() >= B.DARK_PATCHES:
			break
		var reach := B.FIRST_DARK.y if attempt < 4000 else B.FIRST_DARK.y * 2
		var middle := _somewhere(dice, 6, reach if middles.is_empty() else SIZE)
		var inland := landing.x - middle.x
		if inland < B.DARK_INLAND.x or inland > B.DARK_INLAND.y:
			continue
		var gap := distance(middle, spring)
		var off := distance(middle, landing)
		# Where there is no room for it there, the first goes wherever it fits.
		var is_fussy := middles.is_empty() and attempt < 4000
		if off < B.FIRST_DARK.x or (is_fussy and (off > B.FIRST_DARK.y or gap > B.DARK_BY_HOLLOW)):
			continue
		if middles.any(func(other: Vector2i) -> bool: return distance(middle, other) < B.DARK_APART):
			continue
		var cells: Array[Vector2i] = []
		var spoiled := 0
		for cell in cells_in(Rect2i(middle - Vector2i(6, 6), Vector2i(13, 13))):
			if Vector2(cell - middle).length() > B.DARK_SIZE + dice.randf_range(-0.4, 0.4):
				continue
			if not in_bounds(cell) or terrain_at(cell) != Terrain.GRASS or hollows.has(cell):
				spoiled += 1
			else:
				cells.append(cell)
		if spoiled > 8 or not reachable(landing - Vector2i(1, 0), middle):
			continue
		middles.append(middle)
		var old_field := Rect2i(middle - B.OLD_FIELD / 2, B.OLD_FIELD)
		for cell in cells:
			dark[cell] = true
			if dice.randi_range(0, 99) < B.OAKS and not old_field.has_point(cell):
				trees[cell] = OAK
			else:
				trees.erase(cell)
			_astar.set_point_weight_scale(cell, move_cost(cell))


## Picks a cell no further than `reach` from the landing place, and with a margin round
## the edge of the map.
func _somewhere(dice: RandomNumberGenerator, margin: int, reach: int) -> Vector2i:
	var last := SIZE - 1 - margin
	return Vector2i(
		dice.randi_range(maxi(margin, landing.x - reach), last),
		dice.randi_range(maxi(margin, landing.y - reach), mini(last, landing.y + reach))
	)


## How good the ground is for corn, as a percentage.
func soil_at(cell: Vector2i) -> int:
	if dark.has(cell):
		return B.SOIL_DARK
	return B.SOIL_MARSH if terrain_at(cell) == Terrain.MARSH else B.SOIL_ORDINARY


## One day of fish breeding. A spot that is half full does best.
func breed_fish() -> void:
	for cell in fish:
		var now := fish[cell]
		var most := B.MOST_FISH
		# The most this can be is a quarter of most * most, when half full.
		var born := now * (most - now) / (most * most / 4 / (B.FISH_A_WEEK / 7))
		fish[cell] = mini(most, now + maxi(born, B.FEWEST_A_DAY))


func in_bounds(cell: Vector2i) -> bool:
	return Rect2i(0, 0, SIZE, SIZE).has_point(cell)


func terrain_at(cell: Vector2i) -> Terrain:
	return terrain[_index(cell)] as Terrain


func is_water(cell: Vector2i) -> bool:
	return terrain_at(cell) <= Terrain.SHALLOW


## How high a corner of a cell is, in steps. The first of a cell's corners has the
## same numbers as the cell.
func step_at(corner: Vector2i) -> int:
	return steps[corner.y * (SIZE + 1) + corner.x]


## Steps from the lowest corner of a cell to the highest.
func slope_at(cell: Vector2i) -> int:
	return _slopes[_index(cell)]


## Whether all of an area is level, and at one height.
func is_level(rect: Rect2i) -> bool:
	var high := step_at(rect.position)
	return cells_in(rect).all(func(cell: Vector2i) -> bool: return slope_at(cell) == 0 and step_at(cell) == high)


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
	_open.resize(SIZE * SIZE)
	for at in SIZE * SIZE:
		_open[at] = int(terrain[at] > Terrain.SHALLOW and _slopes[at] < B.STEEP)
	for cell in solid:
		_open[_index(cell)] = 0


func is_walkable(cell: Vector2i) -> bool:
	return in_bounds(cell) and _open[_index(cell)] == 1


func move_cost(cell: Vector2i) -> float:
	var cost := B.COST_MARSH if terrain_at(cell) == Terrain.MARSH else B.COST_OPEN
	if trees.has(cell):
		cost += B.COST_TREE
	return cost + _slopes[_index(cell)] * B.COST_SLOPE


func fell_tree(cell: Vector2i) -> void:
	trees.erase(cell)
	marked.erase(cell)
	cuts.erase(cell)
	stumps[cell] = true
	_astar.set_point_weight_scale(cell, move_cost(cell))


func block(rect: Rect2i) -> void:
	for cell in cells_in(rect):
		solid[cell] = true
		_open[_index(cell)] = 0
		stumps.erase(cell)
		_astar.set_point_solid(cell, true)
	_region = _label_regions()


## Opens ground up again once what stood on it is gone.
func unblock(rect: Rect2i) -> void:
	for cell in cells_in(rect):
		solid.erase(cell)
		_open[_index(cell)] = int(not is_water(cell) and slope_at(cell) < B.STEEP)
		_astar.set_point_solid(cell, not is_walkable(cell))
		_astar.set_point_weight_scale(cell, move_cost(cell))
	_region = _label_regions()


func reachable(from: Vector2i, to: Vector2i) -> bool:
	var region := _region[_index(from)]
	return region != CUT_OFF and region == _region[_index(to)]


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
func walk(pos: Vector2, path: Array[Vector2i]) -> Vector2:
	var effort := B.WALK_SPEED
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
	_find_slopes()
	_find_open()
	_astar.region = Rect2i(0, 0, SIZE, SIZE)
	_astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_astar.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	_astar.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	_astar.update()
	for cell in cells_in(_astar.region):
		if is_walkable(cell):
			_astar.set_point_weight_scale(cell, move_cost(cell))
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
		"marked": _number_list(marked),
		"stumps": _cell_list(stumps.keys()),
		"solid": _cell_list(solid.keys()),
		"landing": [landing.x, landing.y],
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
	_read_cells(data["stumps"], stumps)
	_read_cells(data["solid"], solid)
	landing = Vector2i(int(data["landing"][0]), int(data["landing"][1]))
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


func _number_list(numbers: Dictionary[Vector2i, int]) -> Array:
	var list := []
	for cell in sorted_cells(numbers.keys()):
		list.append([cell.x, cell.y, numbers[cell]])
	return list


func _read_numbers(list: Array, into: Dictionary[Vector2i, int]) -> void:
	into.clear()
	for entry: Array in list:
		into[Vector2i(int(entry[0]), int(entry[1]))] = int(entry[2])


func _index(cell: Vector2i) -> int:
	return cell.y * SIZE + cell.x


func _noise(rng: RandomNumberGenerator, frequency: float) -> FastNoiseLite:
	var noise := FastNoiseLite.new()
	noise.seed = rng.randi() & 0x7fffffff
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = frequency
	return noise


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
			open[_index(cell)] = 0
	if open[_index(from)] == 0:
		return 0
	var labels := PackedInt32Array()
	labels.resize(SIZE * SIZE)
	labels.fill(CUT_OFF)
	return _spread(_index(from), 0, labels, open)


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
