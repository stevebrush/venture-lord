extends RefCounted
## Makes the hills. Heights are whole steps, kept for the corners of cells, so that a
## cell is level, a slope, or a bluff too steep to walk on.
##
## The coast is low. Inland the ground rises in rounded hills, with bluffs here and
## there. Marshes, hollows, dark earth, the open ground
## behind the landing place and the neighbors' town lie level. No bluff cuts off any land.

const WorldMap := preload("res://scripts/sim/world_map.gd")

const CORNERS := WorldMap.SIZE + 1
const HIGHEST := 9
const HILLS_FROM := 8.0  ## Cells behind the landing place.
const FULL_HEIGHT_AFTER := 34.0  ## Further cells before hills are as high as they get.
const BLUFFS_FROM := 20.0
const BLUFF := 3  ## Steps up a bluff, over one cell.
const BLUFF_ABOVE := 0.24  ## The higher this is, up to 1, the fewer there are.
const TRIES := 12  ## At finding a way up everywhere.
const NONE := -1

var _map: WorldMap
var _behind: Callable  ## See MapMaker.behind().
var _matters: Callable  ## Whether a cell has to be reachable. Not across a river, say.
var _steps := PackedInt32Array()
var _patch_of := PackedInt32Array()  ## The level patch each corner is in, or NONE.
var _patches: Array[PackedInt32Array] = []  ## The corners of each.
var _may_be_steep := PackedByteArray()


## Has its own dice, so that the rest of a map doesn't depend on it.
func raise(map: WorldMap, seed_value: int, behind: Callable, matters: Callable) -> void:
	_map = map
	_behind = behind
	_matters = matters
	_shape(seed_value)
	_find_level_patches()
	_add_bluffs(seed_value)
	_settle()
	_map.set_steps(_steps)
	for i in TRIES:
		if not _open_ways():
			break
		_settle()
		_map.set_steps(_steps)


func _shape(seed_value: int) -> void:
	var broad := _noise(seed_value * 7 + 1, 0.026)
	var small := _noise(seed_value * 7 + 2, 0.075)
	_steps.resize(CORNERS * CORNERS)
	for y in CORNERS:
		for x in CORNERS:
			var rise := clampf((float(_behind.call(x, y)) - HILLS_FROM) / FULL_HEIGHT_AFTER, 0.0, 1.0)
			var high := (broad.get_noise_2d(x, y) * 0.75 + 0.42) * HIGHEST + small.get_noise_2d(x, y) * 1.3
			_steps[y * CORNERS + x] = clampi(roundi(high * rise), 0, HIGHEST - BLUFF)


## Anything that has to lie level is put at the height of its lowest corner. Whatever
## touches is all one patch.
func _find_level_patches() -> void:
	_patch_of.resize(CORNERS * CORNERS)
	_patch_of.fill(NONE)
	var seen: Dictionary[Vector2i, bool] = {}
	for start in WorldMap.cells_in(WorldMap.WHOLE):
		if seen.has(start) or not _lies_level(start):
			continue
		seen[start] = true
		var cells: Array[Vector2i] = [start]
		var next := 0
		var is_shore := false
		while next < cells.size():
			var cell := cells[next]
			next += 1
			is_shore = is_shore or _is_shore(cell)
			for beside in WorldMap.cells_in(Rect2i(cell - Vector2i.ONE, Vector2i(3, 3))):
				if _map.in_bounds(beside) and not seen.has(beside) and _lies_level(beside):
					seen[beside] = true
					cells.append(beside)
		var corners := PackedInt32Array()
		var lowest := 0 if is_shore else HIGHEST
		for cell in cells:
			for at: int in _corners_of(cell):
				if _patch_of[at] == NONE:
					_patch_of[at] = _patches.size()
					corners.append(at)
					lowest = mini(lowest, _steps[at])
		for at in corners:
			_steps[at] = lowest
		_patches.append(corners)


func _lies_level(cell: Vector2i) -> bool:
	return _map.terrain_at(cell) != WorldMap.Terrain.GRASS or _map.hollows.has(cell) or _map.dark.has(cell) or _map.in_town(cell) or _map.in_glade(cell)


## The sea and the beach, and the marsh just behind them.
func _is_shore(cell: Vector2i) -> bool:
	var kind := _map.terrain_at(cell)
	return kind <= WorldMap.Terrain.SAND or (kind == WorldMap.Terrain.MARSH and _behind.call(cell.x, cell.y) < HILLS_FROM)


func _add_bluffs(seed_value: int) -> void:
	var high := _noise(seed_value * 7 + 3, 0.035)
	var steep := _noise(seed_value * 7 + 4, 0.05)
	_may_be_steep.resize(CORNERS * CORNERS)
	var raised: Dictionary[Vector2i, bool] = {}
	for y in CORNERS:
		for x in CORNERS:
			var at := y * CORNERS + x
			var is_inland: bool = _behind.call(x, y) > BLUFFS_FROM
			# The other sides of the high ground slope, so that there are ways up.
			_may_be_steep[at] = int(is_inland and steep.get_noise_2d(x, y) > -0.05)
			if is_inland and high.get_noise_2d(x, y) > BLUFF_ABOVE and _patch_of[at] == NONE:
				raised[Vector2i(x, y)] = true
	for turn in 4:  # Leave out spikes and thin ridges.
		for at: Vector2i in raised.keys():
			var beside := WorldMap.ORTHOGONAL.filter(func(step: Vector2i) -> bool: return raised.has(at + step))
			if beside.size() < 2 or (beside.size() == 2 and beside[0] == -beside[1]):
				raised.erase(at)
	for at in raised:
		_steps[at.y * CORNERS + at.x] += BLUFF


## Lowers ground until no corner is more than one step above the next, except where
## there may be bluffs. Works from the lowest up, so each corner is done once.
func _settle() -> void:
	var waiting: Array[PackedInt32Array] = []
	for step in HIGHEST + 1:
		waiting.append(PackedInt32Array())
	for at in _steps.size():
		waiting[_steps[at]].append(at)
	for step in HIGHEST:
		var next := 0
		while next < waiting[step].size():
			var at := waiting[step][next]
			next += 1
			if _steps[at] != step:
				continue  # It has been lowered since, and dealt with.
			var x := at % CORNERS
			for beside: int in [
				at - 1 if x > 0 else NONE, at + 1 if x < CORNERS - 1 else NONE,
				at - CORNERS, at + CORNERS if at + CORNERS < _steps.size() else NONE,
			]:
				if beside < 0 or _steps[beside] <= step + 1:
					continue
				if _may_be_steep[at] and _may_be_steep[beside]:
					continue
				var patch := _patch_of[beside]
				for lowered: int in [beside] if patch == NONE else _patches[patch]:
					_steps[lowered] = step + 1
					waiting[step + 1].append(lowered)


## Lets the ground slope wherever a bluff has cut some off. Returns false once there
## is a way to everywhere.
func _open_ways() -> bool:
	var from := _map.start
	var is_changed := false
	for cell in WorldMap.cells_in(WorldMap.WHOLE):
		if not _map.is_walkable(cell) or _map.reachable(from, cell) or not _matters.call(cell):
			continue
		for y in range(maxi(cell.y - 2, 0), mini(cell.y + 4, CORNERS)):
			for x in range(maxi(cell.x - 2, 0), mini(cell.x + 4, CORNERS)):
				var at := y * CORNERS + x
				if _may_be_steep[at]:
					_may_be_steep[at] = 0
					is_changed = true
	return is_changed


static func _corners_of(cell: Vector2i) -> Array[int]:
	var at := cell.y * CORNERS + cell.x
	return [at, at + 1, at + CORNERS, at + CORNERS + 1]


static func _noise(seed_value: int, frequency: float) -> FastNoiseLite:
	var noise := FastNoiseLite.new()
	noise.seed = seed_value & 0x7fffffff
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = frequency
	return noise
