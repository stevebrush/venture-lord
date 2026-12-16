extends RefCounted
## The land: terrain, trees, what blocks the way, and finding a path across it.

const B := preload("res://scripts/sim/balance.gd")

enum Terrain { DEEP, SHALLOW, SAND, GRASS, MARSH }

const SIZE := 48
const TREE_KINDS := 3
const ORTHOGONAL: Array[Vector2i] = [
	Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1),
]
const CUT_OFF := -1

var terrain := PackedByteArray()
var trees: Dictionary[Vector2i, int] = {}  ## Cell to kind of tree.
## Trees to be cut, and the id of the building whose people are to do it.
var marked: Dictionary[Vector2i, int] = {}
var cuts: Dictionary[Vector2i, int] = {}  ## Ticks of chopping done on a tree.
var stumps: Dictionary[Vector2i, bool] = {}
var solid: Dictionary[Vector2i, bool] = {}  ## Cells under finished buildings.
var landing := Vector2i.ZERO  ## Where the landing place goes.

var _astar := AStarGrid2D.new()
var _region := PackedInt32Array()  ## Cells that can reach each other share a number.


func generate(rng: RandomNumberGenerator) -> void:
	var coast := _noise(rng, 0.05)
	var forest := _noise(rng, 0.09)
	var wet := _noise(rng, 0.07)
	terrain.resize(SIZE * SIZE)
	trees.clear()

	var middle := SIZE / 2
	for y in SIZE:
		var shore := SIZE * 0.74 + coast.get_noise_1d(y) * 9.0
		for x in SIZE:
			var cell := Vector2i(x, y)
			var inland := shore - x
			var kind := Terrain.GRASS
			if inland < -3.0:
				kind = Terrain.DEEP
			elif inland < 0.0:
				kind = Terrain.SHALLOW
			elif inland < 2.5:
				kind = Terrain.SAND
			elif wet.get_noise_2d(x, y) > 0.22 and inland < 18.0:
				kind = Terrain.MARSH
			terrain[_index(cell)] = kind

			# Woods thicken inland, with clearings where the noise is low.
			var density := clampf(0.3 + inland * 0.015 + forest.get_noise_2d(x, y) * 1.1, 0.0, 0.9)
			if inland < 5.0:
				density *= 0.3
			var roll := rng.randf()
			var tree_kind := rng.randi_range(0, TREE_KINDS - 1)
			if kind == Terrain.GRASS and roll < density:
				trees[cell] = tree_kind
			elif kind == Terrain.MARSH and roll < density * 0.25:
				trees[cell] = tree_kind

	# The ships put in halfway along the shore, on a strip of open beach.
	var shore_x := SIZE * 0.74 + coast.get_noise_1d(middle) * 9.0
	landing = Vector2i(int(shore_x) - 3, middle - 1)
	for y in range(-3, 5):
		for x in range(-3, 5):
			var cell := landing + Vector2i(x, y)
			trees.erase(cell)
			if Rect2i(-1, -1, 4, 4).has_point(Vector2i(x, y)):
				terrain[_index(cell)] = Terrain.SAND
	rebuild_paths()


func in_bounds(cell: Vector2i) -> bool:
	return Rect2i(0, 0, SIZE, SIZE).has_point(cell)


func terrain_at(cell: Vector2i) -> Terrain:
	return terrain[_index(cell)] as Terrain


func is_water(cell: Vector2i) -> bool:
	return terrain_at(cell) <= Terrain.SHALLOW


func is_walkable(cell: Vector2i) -> bool:
	return in_bounds(cell) and not is_water(cell) and not solid.has(cell)


func move_cost(cell: Vector2i) -> float:
	var cost := B.COST_MARSH if terrain_at(cell) == Terrain.MARSH else B.COST_OPEN
	if trees.has(cell):
		cost += B.COST_TREE
	return cost


func fell_tree(cell: Vector2i) -> void:
	trees.erase(cell)
	marked.erase(cell)
	cuts.erase(cell)
	stumps[cell] = true
	_astar.set_point_weight_scale(cell, move_cost(cell))


func block(rect: Rect2i) -> void:
	for cell in cells_in(rect):
		solid[cell] = true
		stumps.erase(cell)
		_astar.set_point_solid(cell, true)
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


## True if building on these cells would leave any land cut off from the rest.
## `planned` are other footprints that will also block the way once built.
func would_cut_off(from: Vector2i, rect: Rect2i, planned: Array[Rect2i]) -> bool:
	var blocked: Dictionary[Vector2i, bool] = {}
	for other in planned:
		for cell in cells_in(other):
			blocked[cell] = true
	var before := _count_reachable(from, blocked)
	for cell in cells_in(rect):
		blocked[cell] = true
	return _count_reachable(from, blocked) != before - rect.get_area()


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
	_astar.region = Rect2i(0, 0, SIZE, SIZE)
	_astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_astar.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	_astar.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	_astar.update()
	for cell in cells_in(_astar.region):
		_astar.set_point_solid(cell, not is_walkable(cell))
		_astar.set_point_weight_scale(cell, move_cost(cell))
	_region = _label_regions()


func to_dict() -> Dictionary:
	return {
		"terrain": terrain.hex_encode(),
		"trees": _number_list(trees),
		"cuts": _number_list(cuts),
		"marked": _number_list(marked),
		"stumps": _cell_list(stumps.keys()),
		"solid": _cell_list(solid.keys()),
		"landing": [landing.x, landing.y],
	}


func from_dict(data: Dictionary) -> void:
	terrain = String(data["terrain"]).hex_decode()
	_read_numbers(data["trees"], trees)
	_read_numbers(data["cuts"], cuts)
	_read_numbers(data["marked"], marked)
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


func _label_regions() -> PackedInt32Array:
	var labels := PackedInt32Array()
	labels.resize(SIZE * SIZE)
	labels.fill(CUT_OFF)
	var next := 0
	for start in cells_in(Rect2i(0, 0, SIZE, SIZE)):
		if labels[_index(start)] != CUT_OFF or not is_walkable(start):
			continue
		labels[_index(start)] = next
		var queue: Array[Vector2i] = [start]
		while not queue.is_empty():
			var cell: Vector2i = queue.pop_back()
			for step in ORTHOGONAL:
				var beside := cell + step
				if is_walkable(beside) and labels[_index(beside)] == CUT_OFF:
					labels[_index(beside)] = next
					queue.append(beside)
		next += 1
	return labels


func _count_reachable(from: Vector2i, blocked: Dictionary[Vector2i, bool]) -> int:
	if blocked.has(from) or not is_walkable(from):
		return 0
	var seen: Dictionary[Vector2i, bool] = {from: true}
	var queue: Array[Vector2i] = [from]
	while not queue.is_empty():
		var cell: Vector2i = queue.pop_back()
		for step in ORTHOGONAL:
			var beside := cell + step
			if not seen.has(beside) and not blocked.has(beside) and is_walkable(beside):
				seen[beside] = true
				queue.append(beside)
	return seen.size()
