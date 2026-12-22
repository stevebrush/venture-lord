extends Node3D
## What there is past the colony: the neighbors' town, the smoke that shows where it is
## from far off, and the fires of parties that have stopped to eat.

const BuildingsView := preload("res://scripts/view/map/buildings_view.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const FogView := preload("res://scripts/view/map/fog_view.gd")
const LandView := preload("res://scripts/view/map/land_view.gd")
const Maker := preload("res://scripts/view/map/maker.gd")
const Settler := preload("res://scripts/sim/settler.gd")
const WorldMap := preload("res://scripts/sim/world_map.gd")

const MATS: Array[Color] = [Color(0.36, 0.27, 0.155), Color(0.31, 0.225, 0.125), Color(0.40, 0.31, 0.185)]
const POLES := Color(0.19, 0.125, 0.07)
const DARK := Color(0.022, 0.017, 0.013)
const ROOF := 9  ## Strips of matting from one side of a house to the other.
const HIGH := 1.18
const SMOKE_RISES := 11.0  ## Tiles.
const SMOKE_LASTS := 13.0  ## Seconds.

var smoke: CPUParticles3D
var houses: Array[MeshInstance3D] = []
var _land: LandView
var _buildings: BuildingsView
var _fires: Dictionary[int, Node3D] = {}  ## For each party, by its goal.


func setup(map: WorldMap, land: LandView, buildings: BuildingsView, material: Material) -> void:
	_land = land
	_buildings = buildings
	for i in map.houses.size():
		var rect := map.houses[i]
		var house := MeshInstance3D.new()
		house.mesh = _longhouse(maxi(rect.size.x, rect.size.y) - 0.35, mini(rect.size.x, rect.size.y) - 0.45, material, i)
		house.position = buildings.middle_of(rect)
		house.rotation.y = 0.0 if rect.size.x > rect.size.y else PI / 2.0
		add_child(house)
		houses.append(house)
	var fire := buildings.fire()
	fire.position = land.place(Vector2(map.town))
	add_child(fire)
	smoke = _column()
	smoke.position = land.place(Vector2(map.town)) + Vector3.UP * 0.8
	add_child(smoke)


func show_state(sim: Colony) -> void:
	var there: Dictionary[int, bool] = {}
	for party in sim.parties:
		if not party.is_stopped or party.by_boat:
			continue
		var group := sim.workers_at(party.site())
		if group.is_empty():
			continue
		there[party.goal] = true
		if not _fires.has(party.goal):
			_fires[party.goal] = _buildings.fire()
			add_child(_fires[party.goal])
		_fires[party.goal].position = _land.place(fire_at(sim.settler_by_id(group[0])))
	for goal: int in _fires.keys():
		if not there.has(goal):
			_fires[goal].queue_free()
			_fires.erase(goal)


## Where the fire is that someone is sitting by.
static func fire_at(settler: Settler) -> Vector2:
	return Vector2(settler.target) + Vector2(0.42, 0.36)


## A frame of bent poles covered in mats, with a door at each end.
func _longhouse(long: float, wide: float, material: Material, variant: int) -> ArrayMesh:
	var maker := Maker.new()
	var arch: Array[Vector2] = []  # Straight for the first part of the way up, then round.
	for i in ROOF + 1:
		var angle := PI * i / ROOF
		arch.append(Vector2(-signf(cos(angle)) * pow(absf(cos(angle)), 0.7) * wide / 2.0, pow(sin(angle), 0.75) * HIGH))
	var lengths := 5
	for part in lengths:
		var from := long * (float(part) / lengths - 0.5)
		var to := long * (float(part + 1) / lengths - 0.5)
		for i in ROOF:
			var a := arch[i]
			var b := arch[i + 1]
			var out := Vector3(0, b.x - a.x, -(b.y - a.y)).normalized()
			var over := 0.012 * ((part + i) % 2)
			var color := MATS[(part * 2 + i + variant) % MATS.size()]
			maker.quad([
				Vector3(from, a.y, a.x) + out * over, Vector3(to, a.y, a.x) + out * over,
				Vector3(to, b.y, b.x) + out * over, Vector3(from, b.y, b.x) + out * over,
			], out, color, [Vector2(from, a.y), Vector2(to, a.y), Vector2(to, b.y), Vector2(from, b.y)])
	for part in lengths + 1:  # Poles tied down over the mats.
		var x := long * (float(part) / lengths - 0.5)
		for i in ROOF:
			var a := arch[i]
			var b := arch[i + 1]
			var middle := (a + b) / 2.0
			var turn := Basis(Vector3.RIGHT, -atan2(b.y - a.y, b.x - a.x))
			maker.box(Vector3(x, middle.y + 0.012, middle.x * 1.015), Vector3(0.035, 0.035, a.distance_to(b) + 0.03), POLES, turn)
	for side: float in [-1.0, 1.0]:
		var x := side * long / 2.0
		for i in ROOF:
			maker.quad([
				Vector3(x, 0, arch[i].x), Vector3(x, 0, arch[i + 1].x), Vector3(x, arch[i + 1].y, arch[i + 1].x), Vector3(x, arch[i].y, arch[i].x),
			], Vector3(side, 0, 0), MATS[1], [Vector2(arch[i].x, 0), Vector2(arch[i + 1].x, 0), Vector2(arch[i + 1].x, arch[i + 1].y), Vector2(arch[i].x, arch[i].y)])
		maker.box(Vector3(x, 0.33, 0), Vector3(0.03, 0.66, 0.36), DARK)
	var mesh := ArrayMesh.new()
	maker.finish(mesh, material)
	return mesh


## Tall enough to be seen from the landing place, over the woods and over the mist.
func _column() -> CPUParticles3D:
	var made := CPUParticles3D.new()
	var puff := QuadMesh.new()
	puff.size = Vector2.ONE
	var haze := StandardMaterial3D.new()
	haze.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	haze.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	haze.vertex_color_use_as_albedo = true
	haze.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	haze.albedo_texture = _buildings.soft_spot()
	haze.no_depth_test = true
	haze.render_priority = FogView.ON_TOP + 1
	puff.material = haze
	made.mesh = puff
	made.amount = 60
	made.lifetime = SMOKE_LASTS
	made.preprocess = SMOKE_LASTS
	made.direction = Vector3(0.16, 1.0, 0.05)
	made.spread = 3.0
	made.gravity = Vector3(0.012, 0, 0.004)
	made.initial_velocity_min = SMOKE_RISES / SMOKE_LASTS * 0.85
	made.initial_velocity_max = SMOKE_RISES / SMOKE_LASTS * 1.1
	var growing := Curve.new()
	growing.max_value = 4.0
	growing.add_point(Vector2(0.0, 0.9))
	growing.add_point(Vector2(1.0, 3.9))
	made.scale_amount_curve = growing
	var fading := Gradient.new()
	fading.offsets = PackedFloat32Array([0.0, 0.08, 0.55, 1.0])
	fading.colors = PackedColorArray([
		Color(0.47, 0.47, 0.48, 0.0), Color(0.47, 0.47, 0.48, 0.50), Color(0.66, 0.67, 0.69, 0.30), Color(0.80, 0.81, 0.84, 0.0),
	])
	made.color_ramp = fading
	made.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	made.custom_aabb = AABB(Vector3(-6, 0, -6), Vector3(14, SMOKE_RISES + 6, 14))
	return made
