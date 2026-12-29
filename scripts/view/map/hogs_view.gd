extends Node3D
## The colony's hogs: in their pens, trotting from one spot to the next and rooting about at
## each, or loose round the landing place if they have none.

const Building := preload("res://scripts/sim/building.gd")
const BuildingsView := preload("res://scripts/view/map/buildings_view.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Hogs := preload("res://scripts/sim/hogs.gd")
const LandView := preload("res://scripts/view/map/land_view.gd")
const Maker := preload("res://scripts/view/map/maker.gd")
const WorldMap := preload("res://scripts/sim/world_map.gd")

const MOST := 14  ## That show in one pen.
const EDGE := 0.44  ## How far they keep from the rails.
const DEN := Vector2(1.1, 1.0)  ## The corner of a pen that the shelter takes up.
const ROAMS := 5  ## Cells from the landing place.
const TROTS := 0.38  ## The part of the time that they are on the move.
const PACE := 2.5  ## Cells in a second, on the way to a patch.
const HIDE := Color(0.27, 0.150, 0.100)
const DARK := Color(0.10, 0.070, 0.055)
const SNOUT := Color(0.36, 0.20, 0.155)

var _land: LandView
var _buildings: BuildingsView
var _crowd := MultiMeshInstance3D.new()
var _time := 0.0
var _patches: Dictionary[int, Rect2i] = {}  ## Where those of each pen were last sent,
var _gone: Dictionary[int, float] = {}  ## and how far they have got, from 0 at home to 1.
var _ropes: Dictionary[Rect2i, MeshInstance3D] = {}  ## Round each patch that they are at work on.
var _open: Array[Vector2] = []  ## Where the loose ones can go.
var _open_at := -1  ## The state of the map that was worked out for.


func setup(land: LandView, buildings: BuildingsView) -> void:
	_land = land
	_buildings = buildings
	var maker := Maker.new()
	var lying := Basis(Vector3.RIGHT, PI / 2.0)
	maker.tube([[-0.25, 0.02, 0.02], [-0.22, 0.085, 0.095], [-0.10, 0.110, 0.120], [0.05, 0.108, 0.118], [0.15, 0.080, 0.095]], 9, HIDE, lying, Vector3(0, 0.175, 0))
	maker.tube([[0.13, 0.085, 0.090], [0.22, 0.062, 0.066], [0.30, 0.034, 0.036]], 8, HIDE * 0.92, lying, Vector3(0, 0.170, 0))
	maker.tube([[0.298, 0.034, 0.036], [0.312, 0.034, 0.036], [0.313, 0.0, 0.0]], 8, SNOUT, lying, Vector3(0, 0.170, 0))
	maker.box(Vector3(0, 0.290, -0.02), Vector3(0.030, 0.045, 0.34), DARK)  # Bristles down its back.
	maker.box(Vector3(0.012, 0.225, -0.262), Vector3(0.016, 0.050, 0.016), DARK, Basis(Vector3.RIGHT, 0.7))
	for side: float in [-1.0, 1.0]:
		maker.box(Vector3(side * 0.058, 0.262, 0.165), Vector3(0.050, 0.052, 0.018), DARK, Basis(Vector3.RIGHT, 0.6))
		for z: float in [-0.15, 0.10]:
			maker.box(Vector3(side * 0.058, 0.050, z), Vector3(0.036, 0.105, 0.042), HIDE * 0.7)
	var mesh := ArrayMesh.new()
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.roughness = 0.9
	maker.finish(mesh, material)
	_crowd.multimesh = MultiMesh.new()
	_crowd.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	_crowd.multimesh.mesh = mesh
	_crowd.custom_aabb = AABB(Vector3(-1000, -100, -1000), Vector3(3000, 300, 3000))
	add_child(_crowd)


## `speed` is 0 while the game is paused, when they stay where they are.
func show_state(sim: Colony, delta: float, speed: float) -> void:
	if speed > 0.0:
		_time += delta
	_rope_off(sim)
	var places: Array[Transform3D] = []
	if sim.hogs > 0:
		var pens := Hogs.pens(sim)
		for pen in pens:
			_walk(pen, delta if speed > 0.0 else 0.0)
			for i in mini(Hogs.here(sim, pen), MOST):
				places.append(_place_of(_spots_in.bind(pen), pen.id * 53 + i))
		if pens.is_empty():
			_find_open_ground(sim)
			for i in mini(sim.hogs, MOST) if not _open.is_empty() else 0:
				places.append(_place_of(_spot_outside, i * 7))
	if _crowd.multimesh.instance_count < places.size():
		_crowd.multimesh.instance_count = places.size() + 8
	_crowd.multimesh.visible_instance_count = places.size()
	for i in places.size():
		_crowd.multimesh.set_instance_transform(i, places[i])


func _rope_off(sim: Colony) -> void:
	var wanted: Array[Rect2i] = []
	for pen in sim.buildings:
		if pen.kind == Defs.HOG_PEN and Hogs.is_out(pen):
			wanted.append(Hogs.patch_of(pen))
	for patch: Rect2i in _ropes.keys():
		if patch not in wanted:
			_ropes[patch].queue_free()
			_ropes.erase(patch)
	for patch in wanted:
		if not _ropes.has(patch):
			var rope := MeshInstance3D.new()
			rope.mesh = _buildings.rope_fence(patch)
			rope.position = _buildings.middle_of(patch)
			add_child(rope)
			_ropes[patch] = rope


## Where one is now, worked out from the time: `spot` gives where it goes for each roll of the dice.
func _place_of(spot: Callable, who: int) -> Transform3D:
	var lasts := 5.0 + who % 5 * 0.9
	var since := _time / lasts + who * 0.31
	var leg := floori(since)
	var t := since - leg
	var from: Vector2 = spot.call(hash(Vector2i(who, leg)))
	var to: Vector2 = spot.call(hash(Vector2i(who, leg + 1)))
	var gone := smoothstep(0.0, TROTS, t)
	var ahead := to - from
	var turn := Basis(Vector3.UP, atan2(ahead.x, ahead.y))
	if t > TROTS:  # Nose down, turning over the mud.
		turn = turn * Basis(Vector3.UP, sin(_time * 0.9 + who) * 0.4) * Basis(Vector3.RIGHT, 0.16 + sin(_time * 5.0 + who * 2.0) * 0.05)
	else:
		turn = turn * Basis(Vector3.BACK, sin(_time * 14.0 + who) * 0.05)
	var big := 0.80 + who * 37 % 10 * 0.03
	return Transform3D(turn.scaled(Vector3.ONE * big), _land.place(from.lerp(to, gone)))


func _spots_in(dice: int, pen: Building) -> Vector2:
	var half := Vector2(pen.rect().size) / 2.0 - Vector2(EDGE, EDGE)
	var at := Vector2((dice & 1023) / 511.5 - 1.0, ((dice >> 10) & 1023) / 511.5 - 1.0) * half
	if at.x < DEN.x - half.x - EDGE and at.y < DEN.y - half.y - EDGE:
		at.y += DEN.y
	var home := pen.middle() + pen.turned_round(at)
	var gone: float = _gone.get(pen.id, 0.0)
	if gone <= 0.0:
		return home
	var patch: Rect2i = _patches[pen.id]
	var there := Vector2(patch.position) + Vector2((dice & 1023) / 1023.0, ((dice >> 10) & 1023) / 1023.0) * Vector2(patch.size - Vector2i.ONE)
	return home.lerp(there, gone)


## The hogs of a pen trot to where they were sent, or home again.
func _walk(pen: Building, delta: float) -> void:
	if Hogs.is_out(pen):
		_patches[pen.id] = Hogs.patch_of(pen)
	if not _patches.has(pen.id):
		return
	var far := maxf(1.0, pen.middle().distance_to(Vector2(_patches[pen.id].get_center())))
	_gone[pen.id] = move_toward(_gone.get(pen.id, 0.0), float(Hogs.is_out(pen)), delta * PACE / far)


func _spot_outside(dice: int) -> Vector2:
	return _open[dice % _open.size()] + Vector2(((dice >> 8) & 255) / 510.0 - 0.25, ((dice >> 16) & 255) / 510.0 - 0.25)


func _find_open_ground(sim: Colony) -> void:
	if _open_at == sim.revision and not _open.is_empty():
		return
	_open_at = sim.revision
	_open.clear()
	for cell in WorldMap.cells_in(sim.buildings[0].rect().grow(ROAMS)):
		if sim.map.in_bounds(cell) and sim.map.is_walkable(cell) and not sim.map.is_water(cell) and not sim.buildings[0].rect().has_point(cell):
			_open.append(Vector2(cell))
