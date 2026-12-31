extends RefCounted
## Pictures of the places that a party can be sent to: small landscapes put together out of what is on the map,
## each drawn once in a world of its own. They show what such a place is like, and never where it is. There is one of a road too.

const Expedition := preload("res://scripts/sim/expedition.gd")
const JourneysView := preload("res://scripts/view/map/journeys_view.gd")
const Maker := preload("res://scripts/view/map/maker.gd")
const ShallopModel := preload("res://scripts/view/map/shallop_model.gd")
const SpringView := preload("res://scripts/view/map/spring_view.gd")
const TreeModels := preload("res://scripts/view/map/tree_models.gd")
const WorldMap := preload("res://scripts/sim/world_map.gd")

enum Scene { TOWN, WOODS, SMOKE, UP, DOWN, SPRING, ROAD }

const SIZE := Vector2i(300, 216)
const SKY := Color(0.60, 0.70, 0.76)
const GRASS := Color(0.150, 0.185, 0.060)
const SAND := Color(0.42, 0.34, 0.20)
const DIRT := Color(0.300, 0.215, 0.125)
const WATER := Color(0.060, 0.120, 0.135)
const SMOKE := Color(0.80, 0.80, 0.78, 0.42)

var _dice := RandomNumberGenerator.new()
var _wood: Material
var _noise: Texture2D
var _trees: Array[ArrayMesh] = []
var _fern: ArrayMesh
var _reed: ArrayMesh
var _soil := StandardMaterial3D.new()
var _sun: DirectionalLight3D
var _taken: Dictionary[Scene, SubViewport] = {}


func _init(wood: Material, noise: Texture2D, sun: DirectionalLight3D) -> void:
	_wood = wood
	_noise = noise
	_sun = sun
	_soil.vertex_color_use_as_albedo = true
	_soil.roughness = 1.0
	var leaves := _leafy(TreeModels.leaf_picture(false))
	leaves.set_shader_parameter("twigs", TreeModels.twig_picture())
	var needles := _leafy(TreeModels.leaf_picture(true))
	needles.set_shader_parameter("is_evergreen", true)
	_dice.seed = 5
	for i in 3:
		_trees.append(TreeModels.broadleaf(_dice, leaves, 1.1 + i * 0.15, Color(0.235, 0.325, 0.110)))
		_trees.append(TreeModels.pine(_dice, needles))
	var grass := _leafy(null)
	grass.set_shader_parameter("is_grass", true)
	_fern = TreeModels.tuft(grass, 11, 0.30, Color(0.155, 0.31, 0.085))
	_reed = TreeModels.tuft(grass, 9, 0.42, Color(0.33, 0.32, 0.15))


func _leafy(picture: Texture2D) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = preload("res://scripts/view/map/leaves.gdshader")
	material.set_shader_parameter("picture", picture)
	return material


## The picture for an Expedition.Goal, where `is_met` is whether the closest neighbors are known. It is made the first time that it is asked for, and drawn into `holder`.
func of(map: WorldMap, goal: Expedition.Goal, is_met: bool, holder: Node) -> Texture2D:
	var scene := Scene.DOWN
	match goal:
		Expedition.Goal.TOWN:
			scene = Scene.TOWN if is_met else Scene.WOODS
		Expedition.Goal.UP_RIVER:
			scene = Scene.SMOKE
		Expedition.Goal.SPRING:
			scene = Scene.SPRING
		Expedition.Goal.RIVER:
			scene = Scene.UP
		_:
			var to_the_left := goal == Expedition.Goal.LEFT
			if map.upstream != Vector2i.ZERO and to_the_left == (map.upstream == map.leftward()):
				scene = Scene.UP
	if not _taken.has(scene):
		_taken[scene] = _take(scene, holder)
	return _taken[scene].get_texture()


## A road that goes by some buildings, for when the colony learns to lay them.
func of_road(home: Mesh, holder: Node) -> Texture2D:
	if not _taken.has(Scene.ROAD):
		_taken[Scene.ROAD] = _take(Scene.ROAD, holder)
		for at: Vector3 in [Vector3(-3.0, 0, 0.6), Vector3(3.3, 0, -2.6)]:
			_put(_taken[Scene.ROAD], home, at).rotation.y = -PI / 2.0
	return _taken[Scene.ROAD].get_texture()


func _take(scene: Scene, holder: Node) -> SubViewport:
	var studio := SubViewport.new()
	studio.size = SIZE
	studio.own_world_3d = true
	studio.msaa_3d = Viewport.MSAA_4X
	studio.render_target_update_mode = SubViewport.UPDATE_ONCE
	holder.add_child(studio)
	var lamp := DirectionalLight3D.new()
	lamp.rotation_degrees = Vector3(-42, -55, 0)
	lamp.light_color = _sun.light_color
	lamp.light_energy = 1.8
	studio.add_child(lamp)
	var camera := Camera3D.new()
	camera.fov = 38.0
	camera.environment = _air()
	studio.add_child(camera)
	camera.look_at_from_position(Vector3(0, 2.3, 8.0), Vector3(0, 0.75, 0))
	match scene:
		Scene.TOWN:
			_ground(studio, PackedVector2Array([Vector2(-60, 12), Vector2(60, 12), Vector2(60, -60), Vector2(-60, -60)]), GRASS)
			_woods(studio, 60, func(x: float, z: float) -> bool: return z < -5.0 or absf(x) > 5.2 - z * 0.3)
			var maker := JourneysView.new()
			for each: Array in [[Vector3(-2.2, 0, -0.4), 0.35, 3.0], [Vector3(1.9, 0, -1.4), -0.30, 2.7], [Vector3(-0.3, 0, -4.0), 0.1, 2.6]]:
				var house := _put(studio, maker._longhouse(each[2], 1.6, _wood, 0), each[0])
				house.rotation.y = each[1]
			maker.free()
			_smoke(studio, Vector3(0.0, 1.0, -2.6), 0.45)
		Scene.WOODS:  # Only smoke, as nobody knows yet who makes it.
			_ground(studio, PackedVector2Array([Vector2(-60, 12), Vector2(60, 12), Vector2(60, -60), Vector2(-60, -60)]), GRASS)
			_woods(studio, 90, func(x: float, z: float) -> bool: return z < 0.5 and (z < -5.0 or absf(x) > 3.0))
			_smoke(studio, Vector3(0.6, 1.6, -24.0), 1.3)
		Scene.SMOKE:
			_river(studio, 2.6, 0.5)
			_woods(studio, 80, func(x: float, z: float) -> bool: return absf(x - _bend(z)) > 3.0 + z * 0.12 and z < 3.0)
			_smoke(studio, Vector3(3.2, 1.6, -22.0), 1.3)
		Scene.UP:
			_river(studio, 3.0, 0.8)
			_woods(studio, 80, func(x: float, z: float) -> bool: return absf(x - _bend(z)) > 3.6 + z * 0.12 and z < 2.6)
			_shallop(studio, Vector3(0.1, 0, 1.6), 1.15)
		Scene.DOWN:
			camera.look_at_from_position(Vector3(-1.6, 2.8, 8.6), Vector3(-2.0, 0.6, 0))
			_ground(studio, PackedVector2Array([Vector2(-200, 12), Vector2(200, 12), Vector2(200, -200), Vector2(-200, -200)]), WATER, 0.0, 0.25)
			_ground(studio, PackedVector2Array([Vector2(-14, 9), Vector2(-3.2, 9), Vector2(-2.4, 4), Vector2(-3.6, 0), Vector2(-7.0, -5), Vector2(-20, -8)]), SAND, 0.04)
			_ground(studio, PackedVector2Array([Vector2(-14, 9), Vector2(-4.2, 9), Vector2(-3.6, 4), Vector2(-5.0, 0), Vector2(-8.5, -4.4), Vector2(-20, -7)]), GRASS, 0.07)
			_woods(studio, 26, func(x: float, z: float) -> bool: return x < -5.0 + z * 0.35 and z < 3.0 and z > -5.0)
			for i in 14:
				_put(studio, _reed, Vector3(-3.1 + _dice.randf_range(-0.5, 0.3), 0.03, _dice.randf_range(1.0, 5.0)))
			_shallop(studio, Vector3(-0.2, 0, -0.4), 0.25)
		Scene.ROAD:
			camera.look_at_from_position(Vector3(0, 3.4, 8.0), Vector3(0, 0.3, 0))
			_ground(studio, PackedVector2Array([Vector2(-60, 12), Vector2(60, 12), Vector2(60, -60), Vector2(-60, -60)]), GRASS)
			_strip(studio, 0.0, 0.85, 1.0, DIRT, 0.02)
			for side: float in [-0.42, 0.42]:  # Ruts.
				_strip(studio, side, 0.10, 1.0, DIRT * 0.62, 0.03)
			_woods(studio, 60, func(x: float, z: float) -> bool: return z < -5.5 and absf(x - _bend(z)) > 2.2 or absf(x) > 6.0 and z < 1.0)
		Scene.SPRING:
			camera.look_at_from_position(Vector3(0.2, 1.9, 3.6), Vector3(0.0, 0.18, -0.2))
			_ground(studio, PackedVector2Array([Vector2(-60, 12), Vector2(60, 12), Vector2(60, -60), Vector2(-60, -60)]), GRASS * 0.8)
			var spring := SpringView.new()
			studio.add_child(spring)
			spring.show_alone(_noise, _wood)
			for i in 34:
				var way := Vector2.from_angle(_dice.randf() * TAU) * _dice.randf_range(1.0, 2.1)
				if way.y < 0.75:
					_put(studio, _fern, Vector3(way.x, 0, way.y))
			_woods(studio, 46, func(x: float, z: float) -> bool: return z < -1.7 or absf(x) > 2.6 and z < 0.4, 7.0, -12.0)
	return studio


func _air() -> Environment:
	var air := Environment.new()
	air.background_mode = Environment.BG_COLOR
	air.background_color = SKY
	air.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	air.ambient_light_color = Color(0.66, 0.74, 0.84)
	air.ambient_light_energy = 0.60
	air.fog_enabled = true
	air.fog_light_color = SKY
	air.fog_density = 0.022
	air.adjustment_enabled = true
	air.adjustment_contrast = 1.08
	air.adjustment_saturation = 1.12
	return air


func _put(studio: Node, mesh: Mesh, at: Vector3) -> MeshInstance3D:
	var shown := MeshInstance3D.new()
	shown.mesh = mesh
	shown.position = at
	studio.add_child(shown)
	return shown


func _ground(studio: Node, edge: PackedVector2Array, color: Color, high := 0.0, rough := 1.0) -> void:
	var maker := Maker.new()
	for i in Geometry2D.triangulate_polygon(edge):
		maker.corner(Vector3(edge[i].x, high, edge[i].y), Vector3.UP, color)
	var material := _soil.duplicate()
	material.roughness = rough
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	var mesh := ArrayMesh.new()
	maker.finish(mesh, material)
	_put(studio, mesh, Vector3.ZERO)


## How far to one side a river is, going away.
static func _bend(z: float) -> float:
	return sin((z - 4.0) * 0.16) * 1.6


## One that goes off into the distance between two banks.
func _river(studio: Node, near: float, narrows: float) -> void:
	_ground(studio, PackedVector2Array([Vector2(-60, 12), Vector2(60, 12), Vector2(60, -60), Vector2(-60, -60)]), GRASS)
	for part: Array in [[0.35, SAND, 0.02, 1.0], [0.0, WATER, 0.04, 0.25]]:
		_strip(studio, 0.0, near, narrows, part[1], part[2], part[3], part[0])


## A winding band of ground, so far to one side of the middle.
func _strip(studio: Node, aside: float, near: float, narrows: float, color: Color, high: float, rough := 1.0, more := 0.0) -> void:
	var left := PackedVector2Array()
	var right := PackedVector2Array()
	for i in 21:
		var z := 9.0 - i * 2.2
		var half := near * lerpf(1.0, narrows, i / 20.0) + more
		left.append(Vector2(_bend(z) + aside - half, z))
		right.append(Vector2(_bend(z) + aside + half, z))
	right.reverse()
	_ground(studio, left + right, color, high, rough)


## Trees wherever `grows` says that there are any, out to so far on each side and away.
func _woods(studio: Node, count: int, grows: Callable, wide := 15.0, far := -24.0) -> void:
	var left := count
	for i in count * 12:
		var x := _dice.randf_range(-wide, wide)
		var z := _dice.randf_range(far, 3.5)
		if left > 0 and grows.call(x, z):
			var tree := _put(studio, _trees[_dice.randi() % _trees.size()], Vector3(x, 0, z))
			tree.rotation.y = _dice.randf() * TAU
			tree.scale = Vector3.ONE * _dice.randf_range(0.9, 1.35)
			left -= 1


func _shallop(studio: Node, at: Vector3, turn: float) -> void:
	_put(studio, ShallopModel.make(_wood, true), at).rotation.y = turn


func _smoke(studio: Node, from: Vector3, size: float) -> void:
	var soft := GradientTexture2D.new()
	soft.fill = GradientTexture2D.FILL_RADIAL
	soft.fill_from = Vector2(0.5, 0.5)
	soft.fill_to = Vector2(1.0, 0.5)
	soft.gradient = Gradient.new()
	soft.gradient.set_color(0, Color.WHITE)
	soft.gradient.set_color(1, Color(1, 1, 1, 0))
	for i in 16:
		var haze := StandardMaterial3D.new()
		haze.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		haze.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		haze.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		haze.albedo_texture = soft
		haze.albedo_color = Color(SMOKE, SMOKE.a * (1.0 - i / 18.0))
		haze.disable_fog = true
		var puff := QuadMesh.new()
		puff.size = Vector2.ONE * size * (0.9 + i * 0.16)
		puff.material = haze
		_put(studio, puff, from + Vector3(sin(i * 0.9) * 0.12 + i * 0.06, i * 0.36, 0) * size)
