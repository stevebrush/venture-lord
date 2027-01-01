extends RefCounted
## Draws land from shapes, such as those in jamestown_land.gd, where map_maker.gd would
## make it up: the water, marsh, sand and woods, a river and creeks, the landing place and
## where the neighbors live. map_maker.gd adds the rest, as it does to land it makes.
##
## It draws on the finished map, and then hands it over turned the
## way map_maker.gd works, as if the ships landed on an eastern shore.

const B := preload("res://scripts/sim/balance.gd")
const WorldMap := preload("res://scripts/sim/world_map.gd")

const LAST := WorldMap.SIZE - 1
const STRIDE := 0.25  ## Along a creek, between the places it is drawn round.
const THICKEST_AT := 24.0  ## Woods stop getting thicker this far from water.

var terrain := PackedByteArray()
var trees: Dictionary[Vector2i, int] = {}
var river: Dictionary[Vector2i, bool] = {}
var creek: Dictionary[Vector2i, bool] = {}
var course: Array[Vector2i] = []
var far_bank: Dictionary[Vector2i, bool] = {}  ## Across the river, where nobody can go.
var gap := PackedFloat32Array()  ## Cells from each to the closest water.

var _land: Script
var _edges: FastNoiseLite  ## Makes the edges of marsh and creek banks ragged.


func draw(land: Script, seed_value: int) -> void:
	_land = land
	_edges = _noise(seed_value * 5 + 1, 0.15)
	terrain.resize(WorldMap.SIZE * WorldMap.SIZE)
	terrain.fill(WorldMap.Terrain.GRASS)
	trees.clear()
	river.clear()
	creek.clear()
	course.clear()
	far_bank.clear()
	for each: Array in land.MARSH:
		_fill_oval(each, WorldMap.Terrain.MARSH)
	for each: Array in land.DRY:
		_fill_oval(each, WorldMap.Terrain.GRASS)
	_draw_river_bank(land.JAMES)
	for line: Array[Vector3] in land.CREEKS:
		_draw_creek(line, land.BANKS)
	for each: Vector2i in land.POWHATAN_FORDS:
		_ford(land.POWHATAN_CREEK, each)
	_draw_neck(land.NECK)
	_draw_up_river(land.CHICKAHOMINY, land.RIVER_FORDS)
	_deepen(land.JAMES)
	_find_far_bank()
	_measure_gaps()
	_plant(seed_value)
	_clear_landing_place(seed_value)


## Hands it over to the map, turned back as many times as map_maker.gd will turn it.
func write(map: WorldMap, turns: int) -> void:
	map.terrain.resize(WorldMap.SIZE * WorldMap.SIZE)
	for cell in WorldMap.cells_in(WorldMap.WHOLE):
		map.terrain[WorldMap.index_of(unturned(cell, turns))] = terrain[WorldMap.index_of(cell)]
	map.trees.clear()
	for cell in trees:
		map.trees[unturned(cell, turns)] = trees[cell]
	map.river.clear()
	for cell in river:
		map.river[unturned(cell, turns)] = river[cell]
	map.creek.clear()
	for cell in creek:
		map.creek[unturned(cell, turns)] = true
	map.course.clear()
	for cell in course:
		map.course.append(unturned(cell, turns))
	# Turning moves the landing place by its own size, so that it covers the same cells.
	var landing: Vector2i = _land.LANDING
	for i in turns:
		landing = unturned(landing, 1) - Vector2i(0, 1)
	map.landing = landing
	map.start = landing + Vector2i.LEFT
	map.seaward = Vector2i.RIGHT
	map.glade = unturned(_land.GLADE, turns)
	map.town = unturned(_land.TOWN, turns)


func spring(turns: int) -> Vector2i:
	return unturned(_land.SPRING, turns)


## Where a cell of the finished map is before it has been turned.
static func unturned(cell: Vector2i, turns: int) -> Vector2i:
	for i in turns:
		cell = Vector2i(cell.y, LAST - cell.x)
	return cell


## How far from water a cell that hasn't been turned yet is.
func gap_before_turning(x: float, y: float, turns: int) -> float:
	var cell := Vector2i(clampi(int(x), 0, LAST), clampi(int(y), 0, LAST))
	for i in turns:
		cell = Vector2i(LAST - cell.y, cell.x)
	return gap[WorldMap.index_of(cell)]


func is_far_before_turning(cell: Vector2i, turns: int) -> bool:
	for i in turns:
		cell = Vector2i(LAST - cell.y, cell.x)
	return far_bank.has(cell)


func _at(cell: Vector2i) -> int:
	return terrain[WorldMap.index_of(cell)]


func _put(cell: Vector2i, kind: int) -> void:
	terrain[WorldMap.index_of(cell)] = kind


func _is_water(cell: Vector2i) -> bool:
	return _at(cell) <= WorldMap.Terrain.FORD


static func _in_bounds(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.y >= 0 and cell.x < WorldMap.SIZE and cell.y < WorldMap.SIZE


## An oval as [middle, size, degrees turned], with a ragged edge.
func _fill_oval(oval: Array, kind: int) -> void:
	var middle: Vector2 = oval[0]
	var size: Vector2 = oval[1]
	var turned := deg_to_rad(float(oval[2]))
	var reach := ceili(maxf(size.x, size.y)) + 2
	for cell in WorldMap.cells_in(Rect2i(Vector2i(middle.round()), Vector2i.ONE).grow(reach)):
		if not _in_bounds(cell):
			continue
		var off := (Vector2(cell) - middle).rotated(-turned)
		var out := Vector2(off.x / size.x, off.y / size.y).length()
		if out + _edges.get_noise_2d(cell.x, cell.y) * 0.3 < 1.0:
			_put(cell, kind)


## Fills the river, row by row, and puts sand along its banks.
func _draw_river_bank(outline: PackedVector2Array) -> void:
	var james: Dictionary[Vector2i, bool] = {}
	for y in WorldMap.SIZE:
		var crossings: Array[float] = []
		for i in outline.size():
			var a := outline[i]
			var b := outline[(i + 1) % outline.size()]
			if (a.y <= y) != (b.y <= y):
				crossings.append(a.x + (y - a.y) / (b.y - a.y) * (b.x - a.x))
		crossings.sort()
		for pair in range(0, crossings.size() - 1, 2):
			for x in range(maxi(0, ceili(crossings[pair])), mini(WorldMap.SIZE, floori(crossings[pair + 1]) + 1)):
				james[Vector2i(x, y)] = true
	for cell in james:
		_put(cell, WorldMap.Terrain.SHALLOW)
	for cell in WorldMap.cells_in(WorldMap.WHOLE):
		if james.has(cell):
			continue
		var sand := 1.2 + _edges.get_noise_2d(cell.x * 2.0, cell.y * 2.0) * 0.9
		for other in WorldMap.cells_in(Rect2i(cell, Vector2i.ONE).grow(2)):
			if james.has(other) and Vector2(other - cell).length() <= sand:
				_put(cell, WorldMap.Terrain.SAND)
				break


## Calls `paint` for each place along a line of [x, y, half its width], with how many
## cells it is from the start.
static func _along(line: Array[Vector3], paint: Callable) -> void:
	var walked := 0.0
	for i in line.size() - 1:
		var from := Vector2(line[i].x, line[i].y)
		var to := Vector2(line[i + 1].x, line[i + 1].y)
		var length := from.distance_to(to)
		var parts := maxi(1, ceili(length / STRIDE))
		for part in parts:
			var weight := float(part) / parts
			paint.call(from.lerp(to, weight), lerpf(line[i].z, line[i + 1].z, weight), walked + length * weight)
		walked += length


func _cells_round(at: Vector2, reach: float) -> Array[Vector2i]:
	var found: Array[Vector2i] = []
	for cell in WorldMap.cells_in(Rect2i(Vector2i(at.round()), Vector2i.ONE).grow(ceili(reach) + 1)):
		if _in_bounds(cell) and Vector2(cell).distance_to(at) <= reach:
			found.append(cell)
	return found


## A salt creek, with marsh along its banks.
func _draw_creek(line: Array[Vector3], banks: float) -> void:
	_along(line, func(at: Vector2, half: float, _walked: float) -> void:
		for cell in _cells_round(at, half + banks + 0.6):
			var out := Vector2(cell).distance_to(at)
			if out <= half:
				if _at(cell) != WorldMap.Terrain.DEEP:  # From the last place it was drawn round.
					_put(cell, WorldMap.Terrain.DEEP if out < half - 1.3 and half > 2.2 else WorldMap.Terrain.SHALLOW)
				creek[cell] = true
				river[cell] = false
				trees.erase(cell)
			elif not _is_water(cell) and out < half + banks + _edges.get_noise_2d(cell.x, cell.y) * 0.8:
				_put(cell, WorldMap.Terrain.MARSH)
	)


## Where a creek can be waded: `span` is how far up it starts, in cells, and how far it goes.
func _ford(line: Array[Vector3], span: Vector2i) -> void:
	_along(line, func(at: Vector2, half: float, walked: float) -> void:
		if walked < span.x or walked > span.x + span.y:
			return
		for cell in _cells_round(at, half + 0.5):
			if _is_water(cell):
				_put(cell, WorldMap.Terrain.FORD)
	)


## Land that is under water at high tide: people wade it.
func _draw_neck(line: Array[Vector3]) -> void:
	_along(line, func(at: Vector2, half: float, _walked: float) -> void:
		for cell in _cells_round(at, half):
			if not _is_water(cell):
				_put(cell, WorldMap.Terrain.FORD)
				creek[cell] = true
				river[cell] = false
				trees.erase(cell)
	)


## A river from its mouth up, salt as far as the tide goes and fresh above, with a course
## down the middle of it that has a cell for each step.
func _draw_up_river(line: Array[Vector3], fords: Array[Vector2i]) -> void:
	_along(line, func(at: Vector2, half: float, walked: float) -> void:
		var middle := Vector2i(at.round())
		if not _in_bounds(middle):
			return
		if course.is_empty() or course.back() != middle:
			course.append(middle)
		var up := course.size() - 1
		var is_ford := fords.any(func(span: Vector2i) -> bool: return up >= span.x and up < span.x + span.y)
		for cell in _cells_round(at, half + 2.6):
			var out := Vector2(cell).distance_to(at)
			if out <= half:
				if _is_water(cell) and not river.has(cell):
					continue  # The James.
				var kind := WorldMap.Terrain.DEEP if out < half - 1.3 and half > 2.0 else WorldMap.Terrain.SHALLOW
				_put(cell, WorldMap.Terrain.FORD if is_ford else kind)
				river[cell] = up >= B.TIDE_REACHES
				trees.erase(cell)
			elif up < B.TIDE_REACHES and not _is_water(cell) and out < half + 1.6 + _edges.get_noise_2d(cell.x, cell.y) * 1.2:
				_put(cell, WorldMap.Terrain.MARSH)
	)


## Away from the banks the river is deep, and at the landing place it is deep right in.
func _deepen(outline: PackedVector2Array) -> void:
	var landing := Vector2(_land.LANDING)
	for cell in WorldMap.cells_in(WorldMap.WHOLE):
		if _at(cell) != WorldMap.Terrain.SHALLOW or river.has(cell) and not creek.has(cell):
			continue
		var reach := 1 if Vector2(cell).distance_to(landing) < _land.DEEP_WITHIN else (3 if creek.has(cell) else 2)
		var is_open := true
		for other in WorldMap.cells_in(Rect2i(cell, Vector2i.ONE).grow(reach)):
			if _in_bounds(other) and not _is_water(other):
				is_open = false
				break
		if is_open:
			_put(cell, WorldMap.Terrain.DEEP)


## The land along the bottom edge of the map, and whatever is joined to it.
func _find_far_bank() -> void:
	var queue: Array[Vector2i] = []
	for x in WorldMap.SIZE:
		var cell := Vector2i(x, LAST)
		if not _is_water(cell):
			far_bank[cell] = true
			queue.append(cell)
	while not queue.is_empty():
		var cell: Vector2i = queue.pop_back()
		for step in WorldMap.ORTHOGONAL:
			var next := cell + step
			if _in_bounds(next) and not far_bank.has(next) and not _is_water(next):
				far_bank[next] = true
				queue.append(next)


## How far each cell is from water, by steps that can go corner to corner.
func _measure_gaps() -> void:
	const DIAGONAL := 1.4142
	gap.resize(WorldMap.SIZE * WorldMap.SIZE)
	for cell in WorldMap.cells_in(WorldMap.WHOLE):
		gap[WorldMap.index_of(cell)] = 0.0 if _is_water(cell) else 1000.0
	for pass_number in 2:
		var cells := WorldMap.cells_in(WorldMap.WHOLE)
		if pass_number == 1:
			cells.reverse()
		var back := -1 if pass_number == 0 else 1
		for cell in cells:
			var at := WorldMap.index_of(cell)
			for step: Vector2i in [Vector2i(back, 0), Vector2i(0, back), Vector2i(back, back), Vector2i(-back, back)]:
				var other := cell + step
				if _in_bounds(other):
					var through := gap[WorldMap.index_of(other)] + (DIAGONAL if step.x != 0 and step.y != 0 else 1.0)
					if through < gap[at]:
						gap[at] = through


## Woods everywhere, thicker away from the water, and thin in the marsh.
func _plant(seed_value: int) -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = seed_value * 7 + 5
	var forest := _noise(seed_value * 5 + 2, 0.09)
	var glades := _noise(seed_value * 5 + 3, 0.028)
	for cell in WorldMap.cells_in(WorldMap.WHOLE):
		var kind := _at(cell)
		var inland := gap[WorldMap.index_of(cell)]
		var density := clampf(0.42 + minf(inland, THICKEST_AT) * 0.015 + (
			forest.get_noise_2d(cell.x, cell.y) * 0.8 + glades.get_noise_2d(cell.x, cell.y) * 1.5
		), 0.0, 0.92)
		if inland < 3.0:
			density *= 0.4
		var roll := dice.randf()
		var tree_kind := dice.randi_range(0, WorldMap.TREE_KINDS - 1)
		if kind == WorldMap.Terrain.GRASS and roll < density:
			trees[cell] = tree_kind
		elif kind == WorldMap.Terrain.MARSH and roll < density * 0.3:
			trees[cell] = tree_kind


## Sand where the ships put in, and open ground behind it, which the colony cleared.
func _clear_landing_place(seed_value: int) -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = seed_value * 11 + 9
	var glade: Vector2i = _land.GLADE
	for cell in WorldMap.cells_in(Rect2i(glade, Vector2i.ONE).grow(int(B.GLADE) + 1)):
		if not _in_bounds(cell) or _is_water(cell) or (cell - glade).length() > B.GLADE + dice.randf_range(-1.2, 0.2):
			continue
		if _at(cell) == WorldMap.Terrain.MARSH:
			_put(cell, WorldMap.Terrain.GRASS)
		if dice.randi_range(0, 99) >= B.GLADE_TREES:
			trees.erase(cell)
	var landing: Vector2i = _land.LANDING
	for cell in WorldMap.cells_in(Rect2i(landing, Vector2i.ONE).grow(3)):
		trees.erase(cell)
	for cell in WorldMap.cells_in(Rect2i(landing, Vector2i(2, 2))):
		_put(cell, WorldMap.Terrain.SAND)


static func _noise(seed_value: int, frequency: float) -> FastNoiseLite:
	var noise := FastNoiseLite.new()
	noise.seed = seed_value & 0x7fffffff
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = frequency
	return noise
