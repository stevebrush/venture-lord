extends Node3D
## Rats about the stores: each comes out of a hole at the foot of the wall, runs along it,
## stops to sniff and goes back in. The more of them live there, the more show.

const Colony := preload("res://scripts/sim/colony.gd")
const LandView := preload("res://scripts/view/map/land_view.gd")
const Maker := preload("res://scripts/view/map/maker.gd")

const FEW := 8  ## Fewer than this keep out of sight.
const STAND_FOR := 14  ## Each that shows stands for this many.
const MOST := 14  ## At one store.
const OUT := 0.26  ## How far from the wall they run.
const SIZE := 0.76
const FUR := Color(0.060, 0.048, 0.040)
const PALE := Color(0.13, 0.10, 0.085)
const SKIN := Color(0.40, 0.21, 0.18)

var _land: LandView
var _crowd := MultiMeshInstance3D.new()
var _time := 0.0


func setup(land: LandView) -> void:
	_land = land
	var maker := Maker.new()
	# A good deal bigger than life, or nobody would see them.
	maker.tube([[-0.15, 0.010, 0.010], [-0.11, 0.050, 0.045], [-0.03, 0.062, 0.055], [0.06, 0.045, 0.042], [0.13, 0.030, 0.028], [0.19, 0.008, 0.008]], 7, FUR, Basis(Vector3.RIGHT, PI / 2.0), Vector3(0, 0.055, 0))
	maker.box(Vector3(0, 0.052, -0.21), Vector3(0.016, 0.014, 0.14), SKIN)  # The tail, in two parts.
	maker.box(Vector3(0.022, 0.030, -0.32), Vector3(0.012, 0.010, 0.12), SKIN, Basis(Vector3.UP, -0.4))
	for side: float in [-1.0, 1.0]:
		maker.box(Vector3(side * 0.030, 0.098, 0.085), Vector3(0.030, 0.030, 0.010), SKIN)
		for z: float in [-0.08, 0.06]:
			maker.box(Vector3(side * 0.042, 0.012, z), Vector3(0.020, 0.024, 0.045), PALE)
	var mesh := ArrayMesh.new()
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.roughness = 0.8
	maker.finish(mesh, material)
	_crowd.multimesh = MultiMesh.new()
	_crowd.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	_crowd.multimesh.mesh = mesh
	_crowd.custom_aabb = AABB(Vector3(-1000, -100, -1000), Vector3(3000, 300, 3000))
	add_child(_crowd)


## How many show at a place where this many live.
static func showing(rats: int) -> int:
	return 0 if rats < FEW else mini(ceili(rats / float(STAND_FOR)), MOST)


## `speed` is 0 while the game is paused, when they stay where they are.
func show_state(sim: Colony, delta: float, speed: float) -> void:
	if speed > 0.0:
		_time += delta
	var places: Array[Transform3D] = []
	for building in sim.buildings:
		for i in showing(building.rats):
			places.append(_place_of(building.rect(), building.id * 31 + i))
	if _crowd.multimesh.instance_count < places.size():
		_crowd.multimesh.instance_count = places.size() + 8
	_crowd.multimesh.visible_instance_count = places.size()
	for i in places.size():
		_crowd.multimesh.set_instance_transform(i, places[i])


## Where one is now. Each run is worked out from the time, so there is nothing to remember.
func _place_of(rect: Rect2i, who: int) -> Transform3D:
	var lasts := 3.4 + who % 7 * 0.45  # Seconds, from one hole to another.
	var since := _time / lasts + who * 0.37
	var run := floori(since)
	var t := since - run
	var dice := hash(Vector2i(who, run))
	var around := 2.0 * (rect.size.x + rect.size.y)
	var from := (dice & 1023) / 1024.0 * around
	var way := 1.0 if dice & 1024 else -1.0
	var far := way * (1.2 + ((dice >> 11) & 255) / 255.0 * 1.6)
	# Out, off, a stop to sniff, off again, and in.
	var gone := smoothstep(0.08, 0.40, t) * 0.55 + smoothstep(0.62, 0.92, t) * 0.45
	var at := _beside(rect, from + far * gone)
	var ahead := _beside(rect, from + far * gone + way * 0.08) - at
	var out := smoothstep(0.0, 0.08, t) * (1.0 - smoothstep(0.92, 1.0, t))
	var turn := Basis(Vector3.UP, atan2(ahead.x, ahead.y))
	if t > 0.40 and t < 0.62:  # Up on its haunches, looking about.
		turn = turn * Basis(Vector3.UP, sin(_time * 5.0 + who) * 0.35) * Basis(Vector3.RIGHT, -0.45 * sin((t - 0.40) / 0.22 * PI))
	return Transform3D(turn.scaled_local(Vector3.ONE * maxf(out * SIZE, 0.001)), _land.place(at))


## The point this far round a building, just outside its wall.
func _beside(rect: Rect2i, along: float) -> Vector2:
	var from := Vector2(rect.position) - Vector2.ONE * (0.5 + OUT)
	var size := Vector2(rect.size) + Vector2.ONE * OUT * 2.0
	along = fposmod(along, 2.0 * (size.x + size.y))
	if along < size.x:
		return from + Vector2(along, 0)
	along -= size.x
	if along < size.y:
		return from + Vector2(size.x, along)
	along -= size.y
	if along < size.x:
		return from + Vector2(size.x - along, size.y)
	return from + Vector2(0, size.y - (along - size.x))
