extends Node3D
## The one spring: a pool that wells up at the foot of a mossy ledge, with stones round it, and the
## rill that runs off from it until the ground drinks it. See map_maker.gd.

const LandView := preload("res://scripts/view/map/land_view.gd")
const Maker := preload("res://scripts/view/map/maker.gd")
const WorldMap := preload("res://scripts/sim/world_map.gd")

const STONE := Color(0.215, 0.215, 0.195)
const MOSS := Color(0.085, 0.165, 0.035)
const POOL := 0.62  ## Cells from the middle to the edge.
const ROUND := 28  ## Points round the pool.
const RILL_WIDE := 0.21
const LIFT := 0.035


var _dice := RandomNumberGenerator.new()


func setup(map: WorldMap, land: LandView, noise: Texture2D, material: Material) -> void:
	_dice.seed = 11
	position = land.place(Vector2(map.spring))
	var away := Vector2.DOWN
	if map.rill.size() > 2:
		away = Vector2(map.rill[2] - map.spring).normalized()
	var water := ShaderMaterial.new()
	water.shader = preload("res://scripts/view/map/spring.gdshader")
	water.set_shader_parameter("noise", noise)
	var maker := _pool(away)
	_add_rill(maker, map, land)
	_show(maker, water)
	_show(_stones(away), material)


## The same on flat ground, with no map, for a picture. It runs off toward +Z.
func show_alone(noise: Texture2D, material: Material) -> void:
	_dice.seed = 11
	var water := ShaderMaterial.new()
	water.shader = preload("res://scripts/view/map/spring.gdshader")
	water.set_shader_parameter("noise", noise)
	var maker := _pool(Vector2.DOWN)
	for i in 8:
		var at := [0.55 + i * 0.35, 0.55 + (i + 1) * 0.35]
		var ends := []
		var uv := []
		for corner: Array in [[0, -1.0], [0, 1.0], [1, 1.0], [1, -1.0]]:
			var z: float = at[corner[0]]
			ends.append(Vector3(sin(z * 1.7) * 0.16 + corner[1] * RILL_WIDE, LIFT - 0.005, z))
			uv.append(Vector2(corner[1] * RILL_WIDE, z))
		maker.quad(ends, Vector3.UP, Color(0.25, 0, 0, 0.85), uv)
	_show(maker, water)
	_show(_stones(Vector2.DOWN), material)


func _show(maker: Maker, material: Material) -> void:
	var mesh := ArrayMesh.new()
	maker.finish(mesh, material)
	var shape := MeshInstance3D.new()
	shape.mesh = mesh
	add_child(shape)


func _pool(away: Vector2) -> Maker:
	var maker := Maker.new()
	for i in ROUND:
		var rim: Array[Vector3] = []
		for j: int in [i, i + 1]:
			var turn := j % ROUND * TAU / ROUND
			var far := POOL * (1.0 + 0.09 * sin(turn * 3.0 + 1.0) + 0.05 * sin(turn * 5.0))
			rim.append(Vector3(cos(turn) * far, LIFT, sin(turn) * far))
		for point: Vector3 in [Vector3(0, LIFT, 0), rim[0], rim[1]]:
			maker.corner(point, Vector3.UP, Color(0.35 if point.length() > 0.3 else 1.0, 0, 0, 0.92), Vector2(point.x, point.z))
	# What comes over the ledge.
	var back := Vector3(-away.x, 0, -away.y)
	var side := back.cross(Vector3.UP)
	maker.quad([
		back * 0.66 + side * 0.13 + Vector3.UP * 0.33, back * 0.66 - side * 0.13 + Vector3.UP * 0.33,
		back * 0.45 - side * 0.17 + Vector3.UP * LIFT, back * 0.45 + side * 0.17 + Vector3.UP * LIFT,
	], (Vector3.UP - back).normalized(), Color(0.15, 0, 0, 0.85), [Vector2(0, 0), Vector2(0.3, 0), Vector2(0.3, 0.6), Vector2(0, 0.6)])
	return maker


func _add_rill(maker: Maker, map: WorldMap, land: LandView) -> void:
	var course := _course(map)
	for i in course.size() - 1:
		var ends := []
		var uv: Array = []
		for j: int in [i, i + 1]:
			var along := (course[mini(j + 1, course.size() - 1)] - course[maxi(j - 1, 0)]).normalized().orthogonal()
			var left := 1.0 - float(j) / (course.size() - 1)
			var wide := RILL_WIDE * (0.45 + 0.55 * left) * (0.85 + 0.25 * sin(j * 1.3))
			for way: float in ([-1.0, 1.0] if j == i else [1.0, -1.0]):
				ends.append(land.place(course[j] + along * wide * way) - position + Vector3.UP * (LIFT - 0.005))
				uv.append(Vector2(way * wide, j * 0.25))
		var fades := clampf((course.size() - 1 - i) / 7.0, 0.0, 1.0)
		maker.quad(ends, Vector3.UP, Color(0.25, 0, 0, 0.85 * fades), uv)


## The way the rill goes, in quarters of a cell, wandering a little.
func _course(map: WorldMap) -> Array[Vector2]:
	const PARTS := 4
	var course: Array[Vector2] = []
	var last := map.rill.size() - 1
	for i in last * PARTS + 1:
		var at := i / float(PARTS)
		var k := mini(int(at), last - 1)
		var p := func(n: int) -> Vector2: return Vector2(map.rill[clampi(n, 0, last)])
		var spot: Vector2 = p.call(k).cubic_interpolate(p.call(k + 1), p.call(k - 1), p.call(k + 2), at - k)
		var wander := minf(1.0, at / 2.0) * 0.20
		course.append(spot + Vector2(sin(i * 0.75), cos(i * 0.6 + 1.0)) * wander)
	return course


## A ledge that the water comes out from under, and stones round the rest, but for where it runs off.
func _stones(away: Vector2) -> Maker:
	var maker := Maker.new()
	var facing := away.angle() + PI
	for row in 3:
		for i in 7 - row:
			var turn := facing + (i - (6 - row) / 2.0) * 0.30
			var far := POOL + 0.12 + row * 0.10
			_stone(maker, Vector3(cos(turn) * far, 0.05 + row * 0.12, sin(turn) * far), Vector3(0.25, 0.15, 0.30), -turn, row == 2 or _dice.randf() < 0.45)
	for i in 15:
		var turn := facing + lerpf(1.0, TAU - 1.0, i / 14.0)
		if absf(angle_difference(turn, away.angle())) < 0.42:
			continue
		var size := _dice.randf_range(0.12, 0.23)
		var far := POOL + 0.05 + _dice.randf_range(-0.03, 0.10)
		_stone(maker, Vector3(cos(turn) * far, size * 0.25, sin(turn) * far), Vector3(size, size * 0.65, size * 1.15), _dice.randf() * TAU, _dice.randf() < 0.4)
	return maker


func _stone(maker: Maker, at: Vector3, size: Vector3, turn: float, is_mossy: bool) -> void:
	var color := (MOSS if is_mossy else STONE) * _dice.randf_range(0.8, 1.2)
	color.a = 1.0
	maker.tube([[-0.5, 0.85, 0.85], [-0.05, 1.0, 1.0], [0.32, 0.80, 0.78], [0.5, 0.45, 0.42]].map(func(ring: Array) -> Array:
		return [ring[0] * size.y, ring[1] * size.x * 0.5, ring[2] * size.z * 0.5]
	), 7, color, Basis(Vector3.UP, turn), at)
