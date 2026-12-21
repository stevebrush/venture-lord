extends RefCounted
## Collects simple solid shapes into one mesh, with a color for each point, and a
## bone if it is part of a body.

const SOLID := Vector2(-1, -1)  ## For the leaves shader: not a card of leaves.

var points := PackedVector3Array()
var normals := PackedVector3Array()
var colors := PackedColorArray()
var uvs := PackedVector2Array()
var bones := PackedInt32Array()
var weights := PackedFloat32Array()
var bone := -1
var is_plain := false  ## Whether everything but cards of leaves is SOLID.


func corner(point: Vector3, normal: Vector3, color: Color, uv := SOLID) -> void:
	points.append(point)
	normals.append(normal)
	colors.append(color)
	uvs.append(uv)
	if bone >= 0:
		bones.append_array([bone, 0, 0, 0])
		weights.append_array([1.0, 0.0, 0.0, 0.0])


## Four corners in order round the edge, seen from the side `out` points to.
func quad(at: Array, out: Vector3, color: Color, uv: Array = [], rounded: Array = []) -> void:
	var order := [0, 1, 2, 0, 2, 3]
	if (at[2] - at[0]).cross(at[1] - at[0]).dot(out) < 0.0:
		order = [0, 2, 1, 0, 3, 2]
	for i: int in order:
		corner(at[i], rounded[i] if rounded else out, color, uv[i] if uv else SOLID)


## A box with its grain running along its longest side.
func box(middle: Vector3, size: Vector3, color: Color, turn := Basis()) -> void:
	var half := size / 2.0
	for axis in 3:
		for side: float in [-1.0, 1.0]:
			var out := Vector3.ZERO
			out[axis] = side
			var u := (axis + 1) % 3
			var v := (axis + 2) % 3
			if size[v] > size[u]:
				var kept := u
				u = v
				v = kept
			var at := []
			var uv := []
			for part: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
				var point := out * half
				point[u] = part.x * half[u]
				point[v] = part.y * half[v]
				at.append(middle + turn * point)
				uv.append(Vector2(part.x * half[u] + middle.x + middle.y * 3.1, part.y * half[v] + middle.z + middle.y))
			quad(at, turn * out, color, uv)


## An upright tube through rings, each [height, width, depth, x, z]. Capped.
func tube(rings: Array, sides: int, color: Color, turn := Basis(), from := Vector3.ZERO) -> void:
	var rows := []
	for ring: Array in rings:
		var row := []
		for i in sides + 1:
			var angle := TAU * i / sides
			var x: float = ring[3] if ring.size() > 3 else 0.0
			var z: float = ring[4] if ring.size() > 4 else 0.0
			row.append(Vector3(x + cos(angle) * ring[1], ring[0], z + sin(angle) * ring[2]))
		rows.append(row)
	for r in rings.size() - 1:
		var lean: float = (rings[r][1] - rings[r + 1][1]) / maxf(0.001, rings[r + 1][0] - rings[r][0])
		for i in sides:
			var rounded := []
			for j: int in [i, i + 1, i + 1, i]:
				var angle := TAU * j / sides
				rounded.append(turn * Vector3(cos(angle), clampf(lean, -3.0, 3.0), sin(angle)).normalized())
			var at := [rows[r][i], rows[r][i + 1], rows[r + 1][i + 1], rows[r + 1][i]]
			at = at.map(func(point: Vector3) -> Vector3: return from + turn * point)
			var middle := TAU * (i + 0.5) / sides
			var uv := []
			for part: Vector2 in [Vector2(i, r), Vector2(i + 1, r), Vector2(i + 1, r + 1), Vector2(i, r + 1)]:
				uv.append(SOLID if is_plain else Vector2(rings[int(part.y)][0], part.x * 0.12))
			quad(at, turn * Vector3(cos(middle), lean * 0.2, sin(middle)), color, uv, rounded)
	for end: int in [0, rings.size() - 1]:
		var out := turn * (Vector3.DOWN if end == 0 else Vector3.UP)
		var hub: Vector3 = from + turn * Vector3(rings[end][3] if rings[end].size() > 3 else 0.0, rings[end][0], rings[end][4] if rings[end].size() > 4 else 0.0)
		for i in sides:
			var a: Vector3 = from + turn * rows[end][i]
			var b: Vector3 = from + turn * rows[end][i + 1]
			if (b - hub).cross(a - hub).dot(out) < 0.0:
				var kept := a
				a = b
				b = kept
			for point: Vector3 in [hub, a, b]:
				corner(point, out, color, SOLID if is_plain else Vector2(point.x, point.z))


## Adds what has been made to a mesh, and starts afresh.
func finish(mesh: ArrayMesh, material: Material) -> void:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	if not bones.is_empty():
		arrays[Mesh.ARRAY_BONES] = bones
		arrays[Mesh.ARRAY_WEIGHTS] = weights
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(mesh.get_surface_count() - 1, material)
	points = PackedVector3Array()
	normals = PackedVector3Array()
	colors = PackedColorArray()
	uvs = PackedVector2Array()
	bones = PackedInt32Array()
	weights = PackedFloat32Array()
