extends Node3D
## The ground in 3D: the hills, the sea, and finding what is under the mouse.
##
## A tile's middle is at (x, height, y), with a tile one unit across. Heights are
## whole steps, kept for the corners of tiles, so a tile is flat, a slope or a
## bluff. They are the sim's.

const Hills := preload("res://scripts/sim/hills.gd")
const Maker := preload("res://scripts/view/map/maker.gd")
const WorldMap := preload("res://scripts/sim/world_map.gd")

const STEP := 0.4  ## How high one step is, in tiles.
const CORNERS := WorldMap.SIZE + 1
const CHUNK := 16  ## Tiles along the side of each piece of ground.
const SEA_LEVEL := -0.13
const SHALLOW_BED := -0.35
const FORD_BED := -0.20
const DEEP_BED := -1.1
const EDGE_DEPTH := -2.2  ## How far down the cut edge of the map goes.
const MARCH := 0.06  ## Tiles between looks along the line under the mouse.

var map: WorldMap
var ground := ShaderMaterial.new()

var _tops := PackedFloat32Array()  ## The height of each corner in tiles, sea bed included.
var _chunks: Dictionary[Vector2i, MeshInstance3D] = {}
var _edge := MeshInstance3D.new()
var _seen_roads := -1
var _kinds: Image  ## What each cell is, as the shader sees it.
var _kinds_shown: ImageTexture


func setup(from: WorldMap, noise: Texture2D) -> void:
	map = from
	_set_tops()
	ground.shader = preload("res://scripts/view/map/ground.gdshader")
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
	_add_stones()


# --- Asking about the ground -------------------------------------------------


func corner(x: int, y: int) -> float:
	return _tops[y * CORNERS + x]


func step_at(x: int, y: int) -> int:
	return map.step_at(Vector2i(x, y))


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


## Where a line from the camera meets the ground, or null if it misses the map.
func under(from: Vector3, along: Vector3) -> Variant:
	if along.y >= 0.0:
		return null
	var start := (Hills.HIGHEST * STEP + 0.1 - from.y) / along.y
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


func _set_tops() -> void:
	_tops.resize(CORNERS * CORNERS)
	for y in CORNERS:
		for x in CORNERS:
			var deep := 0
			var shallow := 0
			var ford := 0
			for cell in WorldMap.cells_in(Rect2i(x - 1, y - 1, 2, 2)):
				var at := cell.clampi(0, WorldMap.SIZE - 1)
				deep += int(map.terrain_at(at) == WorldMap.Terrain.DEEP)
				shallow += int(map.terrain_at(at) == WorldMap.Terrain.SHALLOW)
				ford += int(map.terrain_at(at) == WorldMap.Terrain.FORD)
			var bed := (deep * DEEP_BED + shallow * SHALLOW_BED + ford * FORD_BED) / 4.0
			_tops[y * CORNERS + x] = step_at(x, y) * STEP + bed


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
	material.shader = preload("res://scripts/view/map/sea.gdshader")
	material.set_shader_parameter("noise", noise)
	material.set_shader_parameter("beds", _picture_of_beds())
	material.set_shader_parameter("size", float(WorldMap.SIZE))
	sea.material_override = material
	add_child(sea)


## Stones that stand out of the water in every ford.
func _add_stones() -> void:
	var maker := Maker.new()
	maker.tube([[-0.12, 0.17, 0.13], [0.03, 0.155, 0.115], [0.075, 0.09, 0.07], [0.085, 0.0, 0.0]], 7, Color(0.33, 0.32, 0.285))
	var stone := ArrayMesh.new()
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.roughness = 0.9
	maker.finish(stone, material)
	var dice := RandomNumberGenerator.new()
	dice.seed = 3
	var places: Array[Transform3D] = []
	for cell in WorldMap.cells_in(Rect2i(0, 0, WorldMap.SIZE, WorldMap.SIZE)):
		if map.terrain_at(cell) != WorldMap.Terrain.FORD:
			continue
		for i in dice.randi_range(0, 3):
			var size := dice.randf_range(0.45, 1.15)
			var turn := Basis(Vector3.UP, dice.randf() * TAU).scaled(Vector3(size, 0.6 + size * 0.4, size))
			places.append(Transform3D(turn, Vector3(cell.x + dice.randf_range(-0.45, 0.45), SEA_LEVEL, cell.y + dice.randf_range(-0.45, 0.45))))
	var all := MultiMesh.new()
	all.transform_format = MultiMesh.TRANSFORM_3D
	all.mesh = stone
	all.instance_count = places.size()
	for i in places.size():
		all.set_instance_transform(i, places[i])
	var shown := MultiMeshInstance3D.new()
	shown.multimesh = all
	add_child(shown)


## Call when the ground has changed.
func show_kinds() -> void:
	ground.set_shader_parameter("kinds", _picture_of_kinds())


## Call when anything may have changed about the roads.
func show_roads() -> void:
	if map.road_changes == _seen_roads:
		return
	_seen_roads = map.road_changes
	var picture := Image.create_empty(WorldMap.SIZE, WorldMap.SIZE, false, Image.FORMAT_RGBA8)
	var ways := Image.create_empty(WorldMap.SIZE, WorldMap.SIZE, false, Image.FORMAT_RGBA8)
	for cell in map.road_plan:
		picture.set_pixelv(cell, Color(0, 0, 1, 1))
	for cell in map.roads:
		var is_wet := map.terrain_at(cell) == WorldMap.Terrain.MARSH
		picture.set_pixelv(cell, Color(1, float(is_wet), 0, 1))
		# Which way the ruts go: along x, along y, or neither where roads meet or turn.
		var across := map.roads.has(cell + Vector2i.LEFT) or map.roads.has(cell + Vector2i.RIGHT)
		var down := map.roads.has(cell + Vector2i.UP) or map.roads.has(cell + Vector2i.DOWN)
		ways.set_pixelv(cell, Color(float(across and not down), float(down and not across), 0, 1))
	ground.set_shader_parameter("roads", ImageTexture.create_from_image(picture))
	ground.set_shader_parameter("ways", ImageTexture.create_from_image(ways))
	ground.set_shader_parameter("has_roads", 0.0 if map.roads.is_empty() and map.road_plan.is_empty() else 1.0)


## Call when there is more dark earth, which is quicker.
func show_dark() -> void:
	for cell in map.dark:
		var was := _kinds.get_pixelv(cell)
		was.a = 1.0
		_kinds.set_pixelv(cell, was)
	_kinds_shown.update(_kinds)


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
	_kinds = picture
	_kinds_shown = ImageTexture.create_from_image(picture)
	return _kinds_shown


## How deep the water is, from 0 at the shore, and in the second color how much of a corner
## is river, where there is no surf, and in the third how much is a ford.
func _picture_of_beds() -> ImageTexture:
	var picture := Image.create_empty(CORNERS, CORNERS, false, Image.FORMAT_RGBF)
	for y in CORNERS:
		for x in CORNERS:
			var river := 0
			var ford := 0
			for cell in WorldMap.cells_in(Rect2i(x - 1, y - 1, 2, 2)):
				river += int(map.river.has(cell))
				ford += int(map.in_bounds(cell) and map.terrain_at(cell) == WorldMap.Terrain.FORD)
			picture.set_pixel(x, y, Color(clampf(corner(x, y) / DEEP_BED, 0.0, 1.0), river / 4.0, ford / 4.0))
	return ImageTexture.create_from_image(picture)


static func _mesh_of(points: PackedVector3Array, normals: PackedVector3Array) -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh
