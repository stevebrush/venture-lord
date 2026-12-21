extends Node3D
## The ground in 3D: hills laid over the sim's map, the sea, and finding what is
## under the mouse.
##
## A tile's middle is at (x, height, y), with a tile one unit across. Heights are
## whole steps, kept for the corners of tiles, so a tile is flat, a slope or a
## bluff. The sim knows nothing of them yet.

const WorldMap := preload("res://scripts/sim/world_map.gd")

const STEP := 0.4  ## How high one step is, in tiles.
const HIGHEST := 9
const CORNERS := WorldMap.SIZE + 1
const CHUNK := 16  ## Tiles along the side of each piece of ground.
const HILLS_FROM := 8.0  ## Tiles inland of the landing place.
const BLUFFS_FROM := 20.0
const BLUFF := 3  ## Steps up a bluff in one tile.
const SEA_LEVEL := -0.13
const SHALLOW_BED := -0.35
const DEEP_BED := -1.1
const EDGE_DEPTH := -2.2  ## How far down the cut edge of the map goes.
const MARCH := 0.06  ## Tiles between looks along the line under the mouse.

var map: WorldMap
var steps := PackedInt32Array()  ## Of each corner.
var ground := ShaderMaterial.new()

var _tops := PackedFloat32Array()  ## The height of each corner in tiles, sea bed included.
var _chunks: Dictionary[Vector2i, MeshInstance3D] = {}
var _edge := MeshInstance3D.new()


func setup(from: WorldMap, seed_value: int, noise: Texture2D) -> void:
	map = from
	_raise_hills(seed_value)
	_set_tops()
	ground.shader = preload("ground.gdshader")
	ground.set_shader_parameter("noise", noise)
	ground.set_shader_parameter("kinds", _picture_of_kinds())
	ground.set_shader_parameter("size", float(WorldMap.SIZE))
	for y in range(0, WorldMap.SIZE, CHUNK):
		for x in range(0, WorldMap.SIZE, CHUNK):
			var piece := MeshInstance3D.new()
			piece.material_override = ground
			add_child(piece)
			_chunks[Vector2i(x, y) / CHUNK] = piece
			_build_chunk(Vector2i(x, y) / CHUNK)
	add_child(_edge)
	_build_edge()
	_add_sea(noise)


# --- Asking about the ground -------------------------------------------------


func corner(x: int, y: int) -> float:
	return _tops[y * CORNERS + x]


func step_at(x: int, y: int) -> int:
	return steps[y * CORNERS + x]


## The height at a place on the grid, where whole numbers are the middle of a tile.
func height_at(at: Vector2) -> float:
	var x := clampf(at.x + 0.5, 0.0, WorldMap.SIZE - 0.001)
	var y := clampf(at.y + 0.5, 0.0, WorldMap.SIZE - 0.001)
	var cell := Vector2i(int(x), int(y))
	var part := Vector2(x - cell.x, y - cell.y)
	var a := corner(cell.x, cell.y)
	var b := corner(cell.x + 1, cell.y)
	var c := corner(cell.x + 1, cell.y + 1)
	var d := corner(cell.x, cell.y + 1)
	# The same two triangles that are drawn.
	if _splits_down(a, b, c, d):
		if part.x > part.y:
			return a + (b - a) * part.x + (c - b) * part.y
		return a + (d - a) * part.y + (c - d) * part.x
	if part.x + part.y < 1.0:
		return a + (b - a) * part.x + (d - a) * part.y
	return c + (d - c) * (1.0 - part.x) + (b - c) * (1.0 - part.y)


func place(at: Vector2) -> Vector3:
	return Vector3(at.x, height_at(at), at.y)


func is_flat(rect: Rect2i) -> bool:
	var first := step_at(rect.position.x, rect.position.y)
	for y in range(rect.position.y, rect.end.y + 1):
		for x in range(rect.position.x, rect.end.x + 1):
			if step_at(x, y) != first:
				return false
	return true


## Where a line from the camera meets the ground, or null if it misses the map.
func under(from: Vector3, along: Vector3) -> Variant:
	if along.y >= 0.0:
		return null
	var start := (HIGHEST * STEP + 0.1 - from.y) / along.y
	var finish := (DEEP_BED - 0.1 - from.y) / along.y
	var level := Vector2(along.x, along.z).length()
	var stride := MARCH / maxf(level, 0.1)
	var before := start
	var far := start
	while far < finish:
		far += stride
		var at := from + along * far
		var here := Vector2(at.x, at.z)
		if _is_on_map(here) and at.y <= height_at(here):
			for i in 8:
				var middle := (before + far) / 2.0
				var spot := from + along * middle
				if spot.y <= height_at(Vector2(spot.x, spot.z)):
					far = middle
				else:
					before = middle
			return from + along * far
		before = far
	return null


func _is_on_map(at: Vector2) -> bool:
	return Rect2(-0.5, -0.5, WorldMap.SIZE, WorldMap.SIZE).has_point(at)


# --- Making it ---------------------------------------------------------------


func _raise_hills(seed_value: int) -> void:
	var broad := _noise(seed_value * 7 + 1, 0.026)
	var small := _noise(seed_value * 7 + 2, 0.075)
	var bluffs := _noise(seed_value * 7 + 3, 0.035)
	steps.resize(CORNERS * CORNERS)
	var fixed: Dictionary[Vector2i, bool] = {}
	for y in CORNERS:
		for x in CORNERS:
			var inland := map.landing.x - x
			var rise := clampf((inland - HILLS_FROM) / 34.0, 0.0, 1.0)
			var high := (broad.get_noise_2d(x, y) * 0.75 + 0.42) * HIGHEST * rise
			high += small.get_noise_2d(x, y) * 1.3 * rise
			steps[y * CORNERS + x] = clampi(roundi(high), 0, HIGHEST - BLUFF)
	# Beaches and the marsh behind them are low. Wet ground lies level.
	for cell in WorldMap.cells_in(Rect2i(0, 0, WorldMap.SIZE, WorldMap.SIZE)):
		var kind := map.terrain_at(cell)
		var is_shore := kind <= WorldMap.Terrain.SAND
		is_shore = is_shore or (kind == WorldMap.Terrain.MARSH and map.landing.x - cell.x < HILLS_FROM)
		if is_shore:
			for at in WorldMap.cells_in(Rect2i(cell, Vector2i(2, 2))):
				steps[at.y * CORNERS + at.x] = 0
				fixed[at] = true
	_level(func(cell: Vector2i) -> bool: return map.terrain_at(cell) == WorldMap.Terrain.MARSH, fixed)
	_level(func(cell: Vector2i) -> bool: return map.hollows.has(cell), fixed)
	_smooth(fixed)
	# Bluffs go on top of all that, away from anything wet.
	var raised: Dictionary[Vector2i, bool] = {}
	for y in CORNERS:
		for x in CORNERS:
			if map.landing.x - x > BLUFFS_FROM and bluffs.get_noise_2d(x, y) > 0.24 and not fixed.has(Vector2i(x, y)):
				raised[Vector2i(x, y)] = true
	for turn in 4:  # Leave out spikes and thin ridges.
		for at: Vector2i in raised.keys():
			var beside := WorldMap.ORTHOGONAL.filter(func(step: Vector2i) -> bool: return raised.has(at + step))
			if beside.size() < 2 or (beside.size() == 2 and beside[0] == -beside[1]):
				raised.erase(at)
	for at in raised:
		steps[at.y * CORNERS + at.x] += BLUFF


## Puts each patch of something at one height, the lowest in it.
func _level(is_in: Callable, fixed: Dictionary[Vector2i, bool]) -> void:
	var seen: Dictionary[Vector2i, bool] = {}
	for start in WorldMap.cells_in(Rect2i(0, 0, WorldMap.SIZE, WorldMap.SIZE)):
		if seen.has(start) or not is_in.call(start):
			continue
		seen[start] = true
		var patch: Array[Vector2i] = [start]
		var next := 0
		while next < patch.size():
			for step in WorldMap.ORTHOGONAL:
				var beside := patch[next] + step
				if map.in_bounds(beside) and not seen.has(beside) and is_in.call(beside):
					seen[beside] = true
					patch.append(beside)
			next += 1
		var lowest := HIGHEST
		for cell in patch:
			for at in WorldMap.cells_in(Rect2i(cell, Vector2i(2, 2))):
				lowest = mini(lowest, steps[at.y * CORNERS + at.x])
		for cell in patch:
			for at in WorldMap.cells_in(Rect2i(cell, Vector2i(2, 2))):
				if not fixed.has(at):
					steps[at.y * CORNERS + at.x] = lowest
					fixed[at] = true


## No more than one step between neighbors, so most slopes can be walked up.
func _smooth(fixed: Dictionary[Vector2i, bool]) -> void:
	for turn in 24:
		var changed := false
		for y in CORNERS:
			for x in CORNERS:
				if fixed.has(Vector2i(x, y)):
					continue
				var now := steps[y * CORNERS + x]
				var low := now
				for step in WorldMap.ORTHOGONAL:
					var at := Vector2i(x, y) + step
					if Rect2i(0, 0, CORNERS, CORNERS).has_point(at):
						low = mini(low, steps[at.y * CORNERS + at.x] + 1)
				if low < now:
					steps[y * CORNERS + x] = low
					changed = true
		if not changed:
			return


func _set_tops() -> void:
	_tops.resize(CORNERS * CORNERS)
	for y in CORNERS:
		for x in CORNERS:
			var deep := 0
			var shallow := 0
			for cell in WorldMap.cells_in(Rect2i(x - 1, y - 1, 2, 2)):
				var at := cell.clampi(0, WorldMap.SIZE - 1)
				deep += int(map.terrain_at(at) == WorldMap.Terrain.DEEP)
				shallow += int(map.terrain_at(at) == WorldMap.Terrain.SHALLOW)
			var bed := (deep * DEEP_BED + shallow * SHALLOW_BED) / 4.0
			_tops[y * CORNERS + x] = steps[y * CORNERS + x] * STEP + bed


## Folds a tile along whichever diagonal is closer to level.
func _splits_down(a: float, b: float, c: float, d: float) -> bool:
	return absf(a - c) <= absf(b - d)


func _build_chunk(chunk: Vector2i) -> void:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	for cell in WorldMap.cells_in(Rect2i(chunk * CHUNK, Vector2i.ONE * CHUNK)):
		var a := _point(cell.x, cell.y)
		var b := _point(cell.x + 1, cell.y)
		var c := _point(cell.x + 1, cell.y + 1)
		var d := _point(cell.x, cell.y + 1)
		var corners := [a, b, c, a, c, d] if _splits_down(a.y, b.y, c.y, d.y) else [a, b, d, b, c, d]
		for i in [0, 3]:
			var face: Vector3 = (corners[i + 2] - corners[i]).cross(corners[i + 1] - corners[i]).normalized()
			for j in 3:
				points.append(corners[i + j])
				# Partly rounded off, so that slopes read clearly but not harshly.
				var smooth := _normal_at(corners[i + j])
				normals.append(face.lerp(smooth, 0.6).normalized())
	_chunks[chunk].mesh = _mesh_of(points, normals)


func _point(x: int, y: int) -> Vector3:
	return Vector3(x - 0.5, corner(x, y), y - 0.5)


func _normal_at(point: Vector3) -> Vector3:
	var x := int(point.x + 0.5)
	var y := int(point.z + 0.5)
	var last := CORNERS - 1
	return Vector3(
		corner(maxi(x - 1, 0), y) - corner(mini(x + 1, last), y), 2.0,
		corner(x, maxi(y - 1, 0)) - corner(x, mini(y + 1, last))
	).normalized()


## The sides of the map, as if it had been cut out of the country.
func _build_edge() -> void:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var last := WorldMap.SIZE
	for i in last:
		for side: Array in [
			[_point(i, last), _point(i + 1, last), Vector3.BACK],
			[_point(i + 1, 0), _point(i, 0), Vector3.FORWARD],
			[_point(0, i), _point(0, i + 1), Vector3.LEFT],
			[_point(last, i + 1), _point(last, i), Vector3.RIGHT],
		]:
			var a: Vector3 = side[0]
			var b: Vector3 = side[1]
			var low_a := Vector3(a.x, EDGE_DEPTH, a.z)
			var low_b := Vector3(b.x, EDGE_DEPTH, b.z)
			points.append_array([a, b, low_b, a, low_b, low_a])
			for j in 6:
				normals.append(side[2])
	_edge.mesh = _mesh_of(points, normals)
	_edge.material_override = ground


func _add_sea(noise: Texture2D) -> void:
	var sea := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(WorldMap.SIZE, WorldMap.SIZE)
	sea.mesh = plane
	sea.position = Vector3((WorldMap.SIZE - 1) / 2.0, SEA_LEVEL, (WorldMap.SIZE - 1) / 2.0)
	sea.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var material := ShaderMaterial.new()
	material.shader = preload("sea.gdshader")
	material.set_shader_parameter("noise", noise)
	material.set_shader_parameter("beds", _picture_of_beds())
	material.set_shader_parameter("size", float(WorldMap.SIZE))
	sea.material_override = material
	add_child(sea)


## What each tile is, for the ground shader to blend: sand, marsh, hollow and dark
## earth in the four colors. What is left over is grass.
func _picture_of_kinds() -> ImageTexture:
	var picture := Image.create_empty(WorldMap.SIZE, WorldMap.SIZE, false, Image.FORMAT_RGBA8)
	for cell in WorldMap.cells_in(Rect2i(0, 0, WorldMap.SIZE, WorldMap.SIZE)):
		var kind := map.terrain_at(cell)
		picture.set_pixelv(cell, Color(
			float(kind <= WorldMap.Terrain.SAND), float(kind == WorldMap.Terrain.MARSH),
			float(map.hollows.has(cell)), float(map.dark.has(cell))
		))
	return ImageTexture.create_from_image(picture)


## How deep the sea is, from 0 at the shore.
func _picture_of_beds() -> ImageTexture:
	var picture := Image.create_empty(CORNERS, CORNERS, false, Image.FORMAT_RF)
	for y in CORNERS:
		for x in CORNERS:
			picture.set_pixel(x, y, Color(clampf(corner(x, y) / DEEP_BED, 0.0, 1.0), 0, 0))
	return ImageTexture.create_from_image(picture)


static func _mesh_of(points: PackedVector3Array, normals: PackedVector3Array) -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


static func _noise(seed_value: int, frequency: float) -> FastNoiseLite:
	var noise := FastNoiseLite.new()
	noise.seed = seed_value
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = frequency
	return noise
