extends Node3D
## What is out on the water: shoals of fish, and ships from England.

const B := preload("res://scripts/sim/balance.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Plenty := preload("res://scripts/sim/plenty.gd")
const Fishing := preload("res://scripts/sim/fishing.gd")
const LandView := preload("res://scripts/view/map/land_view.gd")
const Maker := preload("res://scripts/view/map/maker.gd")
const Ship := preload("res://scripts/sim/ship.gd")
const ShipModel := preload("res://scripts/view/map/ship_model.gd")
const WorldMap := preload("res://scripts/sim/world_map.gd")

const LEAPERS := 3  ## At each spot.
const LEAPS_EVERY := 3.6  ## Seconds, for each of them.
const LEAP := 0.9
const HUGE := 1.25  ## They are drawn larger than life, or nobody would see them.
const BOILS := 1.7  ## How much wider the water is stirred while they run.
const SPLASH := 0.55  ## Seconds.
const DROPS := 30
const BACK := Color(0.21, 0.225, 0.20)
const SCUTES := Color(0.52, 0.50, 0.42)
const BELLY := Color(0.50, 0.48, 0.42)
const LEAPS_OFF := 1.7  ## Cells out to sea from a spot, clear of any stage.
const SAILS_FROM := Vector2(22, 20)  ## From where it lies, in cells out to sea and to the left.
const WAYS := 24  ## That it tries, all round.
const STEPS := 24  ## Places along each that have to be deep water,
const CLEAR := 2.5  ## with this many cells of it on all sides.
const AGROUND := 100.0
const TIGHT := 0.15
const TURNS_BY := 0.12  ## How far along it has come round.
const LIES := Vector2(3.0, -1.5)  ## From the first deep water, the same way.

var ship := MeshInstance3D.new()
var shoals: Dictionary[Vector2i, MeshInstance3D] = {}
var leapers := LEAPERS  ## Fewer in a poor year.
var _course: Array[Vector2] = []  ## See course().
var _course_for: WorldMap
var sturgeon: Dictionary[Vector2i, Array] = {}  ## Those that leap at each spot while they run, as [fish, splash].

var _fish := ArrayMesh.new()
var _splash := ArrayMesh.new()
var _at_sea: ArrayMesh
var _at_anchor: ArrayMesh


func setup(wood: Material) -> void:
	_at_sea = ShipModel.make(wood, true)
	_at_anchor = ShipModel.make(wood, false)
	ship.hide()
	add_child(ship)
	var maker := Maker.new()
	var along := Basis(Vector3.RIGHT, PI / 2.0)
	maker.tube([[-0.42, 0.012, 0.012], [-0.30, 0.040, 0.040], [0.02, 0.085, 0.090], [0.26, 0.070, 0.070], [0.46, 0.014, 0.018]], 8, BACK, along)
	maker.box(Vector3(0, 0.075, 0.0), Vector3(0.025, 0.035, 0.60), SCUTES)  # The plates down its back.
	maker.box(Vector3(0, -0.055, 0.02), Vector3(0.10, 0.05, 0.62), BELLY)
	maker.box(Vector3(0, 0.05, -0.46), Vector3(0.018, 0.20, 0.10), BACK, Basis(Vector3.RIGHT, 0.5))
	var skin := StandardMaterial3D.new()
	skin.vertex_color_use_as_albedo = true
	skin.roughness = 0.35
	maker.finish(_fish, skin)
	var spray := Maker.new()
	for i in DROPS:
		# Thrown up and out, the highest closest to the middle.
		var turn := i * 2.4
		var out := 0.08 + 0.30 * i / DROPS
		var high := (0.62 - out) * (0.55 + 0.45 * absf(sin(i * 2.7)))
		spray.box(Vector3(cos(turn) * out, high, sin(turn) * out), Vector3.ONE * (0.045 + 0.03 * absf(sin(i * 1.3))), Color.WHITE, Basis(Vector3.UP, turn))
	spray.box(Vector3(0, 0.05, 0), Vector3(0.26, 0.10, 0.26), Color.WHITE, Basis(Vector3.UP, 0.4))
	spray.box(Vector3(0, 0.12, 0), Vector3(0.16, 0.16, 0.16), Color.WHITE, Basis(Vector3.UP, 1.1))
	var foam := StandardMaterial3D.new()
	foam.albedo_color = Color(0.95, 0.98, 1.0)
	foam.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	spray.finish(_splash, foam)


func show_state(sim: Colony) -> void:
	_show_shoals(sim)
	_show_ship(sim)


func _show_shoals(sim: Colony) -> void:
	var season := Fishing.season(sim)
	leapers = 1 if Plenty.sturgeon(sim, sim.day()).size == Plenty.Size.FEW else LEAPERS
	for cell in sim.map.fish:
		if not shoals.has(cell):
			var shoal := MeshInstance3D.new()
			var plane := PlaneMesh.new()
			plane.size = Vector2(2.4, 2.4)
			shoal.mesh = plane
			shoal.position = Vector3(cell.x, LandView.SEA_LEVEL + 0.015, cell.y)
			var water := ShaderMaterial.new()
			water.shader = preload("res://scripts/view/map/shoal.gdshader")
			water.set_shader_parameter("start", cell.y * 0.37)
			water.render_priority = 1
			shoal.material_override = water
			add_child(shoal)
			shoals[cell] = shoal
		shoals[cell].visible = Fishing.knows_fish(sim, cell)
		var fish := sim.map.fish[cell] / float(B.MOST_FISH)
		if season != Fishing.Season.USUAL:
			fish = 1.6 if season == Fishing.Season.RUN else 0.0
		var is_running := season == Fishing.Season.RUN
		shoals[cell].material_override.set_shader_parameter("fish", fish)
		shoals[cell].material_override.set_shader_parameter("run", float(is_running))
		shoals[cell].scale = Vector3.ONE * (BOILS if is_running else 1.0)
		_show_leaping(cell, Vector2(cell) + Vector2(sim.map.seaward) * LEAPS_OFF, shoals[cell].visible and is_running)


## Sturgeon throw themselves clear of the water, as they do, and fall back with a splash.
func _show_leaping(cell: Vector2i, at: Vector2, is_running: bool) -> void:
	if not sturgeon.has(cell):
		if not is_running:
			return
		sturgeon[cell] = []
		for i in LEAPERS:
			var pair: Array[MeshInstance3D] = []
			for mesh: ArrayMesh in [_fish, _splash]:
				var part := MeshInstance3D.new()
				part.mesh = mesh
				add_child(part)
				pair.append(part)
			pair[1].cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			sturgeon[cell].append(pair)
	for i in LEAPERS:
		var time := Time.get_ticks_msec() * 0.001 + (cell.x * 7 + cell.y * 3) % 50 * 0.1 + i * LEAPS_EVERY / LEAPERS
		var since := fmod(time, LEAPS_EVERY)
		var leap := floorf(time / LEAPS_EVERY) + i * 5
		var turn := Basis(Vector3.UP, leap * 2.4 + cell.x)
		var from := Vector3(at.x, LandView.SEA_LEVEL, at.y) + turn * Vector3(0.75 * i, 0, 0)
		_show_leap(sturgeon[cell][i][0], sturgeon[cell][i][1], from, turn, since, is_running and i < leapers)


## One leap, `since` seconds after it began.
func _show_leap(fish: MeshInstance3D, splash: MeshInstance3D, from: Vector3, turn: Basis, since: float, is_running: bool) -> void:
	var part := since / LEAP
	fish.visible = is_running and part < 1.0
	if fish.visible:
		fish.position = from + turn * Vector3(0, sin(part * PI) * 1.15 - 0.15, (part - 0.5) * 1.5)
		fish.basis = (turn * Basis(Vector3.RIGHT, -cos(part * PI) * 1.0)).scaled(Vector3.ONE * HUGE)
	# A small splash as it comes out, and a big one as it falls back.
	var is_down := since > LEAP * 0.88
	var gone := (since - (LEAP * 0.88 if is_down else 0.0)) / SPLASH
	splash.visible = is_running and gone < 1.0
	if splash.visible:
		var size := (1.7 if is_down else 0.9) * (0.4 + gone)
		splash.position = from + turn * Vector3(0, -0.05, 0.75 if is_down else -0.75)
		splash.basis = Basis.IDENTITY.scaled(Vector3(size, maxf(0.05, sin(minf(1.0, gone + 0.15) * PI)) * size, size))


## Where a ship lies off the landing place.
static func berth(sim: Colony) -> Vector2:
	var deep := sim.map.landing
	while sim.map.in_bounds(deep) and sim.map.terrain_at(deep) != WorldMap.Terrain.DEEP:
		deep += sim.map.seaward
	return Vector2(deep) + Vector2(sim.map.seaward) * LIES.x + Vector2(sim.map.leftward()) * LIES.y


## The way it comes in and out, from where it lies: where it is first seen, and a place on the way that it bends towards. It keeps to
## deep water. The way straight out is tried first, and then others farther and farther from it.
static func course(sim: Colony) -> Array[Vector2]:
	var from := berth(sim)
	var out := Vector2(sim.map.seaward) * SAILS_FROM.x + Vector2(sim.map.leftward()) * SAILS_FROM.y
	var best: Array[Vector2] = [from + out, from + out / 2.0]
	var least := INF
	for i in WAYS:
		var turn := ceilf(i / 2.0) * (1.0 if i % 2 == 0 else -1.0) * TAU / WAYS
		for bend: float in [0.0, 0.25, -0.25, 0.5, -0.5, 0.8, -0.8, 1.0, -1.0]:
			var end := from + out.rotated(turn)
			var by := from.lerp(end, 0.5) + (end - from).orthogonal() * bend
			var cost := absf(turn) * 4.0 + absf(bend)
			for step in range(1, STEPS + 1):
				var at := from.bezier_interpolate(from.lerp(by, 0.667), end.lerp(by, 0.667), end, step / float(STEPS))
				for near: Vector2 in [Vector2.ZERO, Vector2(CLEAR, 0), Vector2(-CLEAR, 0), Vector2(0, CLEAR), Vector2(0, -CLEAR)]:
					var cell := Vector2i((at + near).round())
					if sim.map.in_bounds(cell) and sim.map.terrain_at(cell) != WorldMap.Terrain.DEEP:
						cost += AGROUND if near == Vector2.ZERO else TIGHT
			if cost < least:
				least = cost
				best = [end, by]
	return best


## Comes in from the open sea, lies off the landing place, and goes the same way.
func _show_ship(sim: Colony) -> void:
	var at_state := sim.ship.at
	var near := sim.ship.how_near()
	ship.visible = at_state != Ship.At.SEA
	if not ship.visible:
		return
	var left := Vector2(sim.map.leftward())
	var berth := berth(sim)
	if _course.is_empty() or _course_for != sim.map:
		_course = course(sim)
		_course_for = sim.map
	var from := _course[0]
	var bent := [berth.lerp(_course[1], 0.667), from.lerp(_course[1], 0.667)]
	var gone := pow(1.0 - near, 1.4)
	var at := berth.bezier_interpolate(bent[0], bent[1], from, gone)
	ship.mesh = _at_anchor if at_state == Ship.At.HERE else _at_sea
	# At anchor it lies along the shore, and it comes round slowly to the way it sails.
	var way := -berth.bezier_derivative(bent[0], bent[1], from, gone).normalized()
	if at_state == Ship.At.LEAVING:
		way = -way
	var angle := lerp_angle(atan2(left.y, -left.x), atan2(-way.y, way.x), smoothstep(0.0, TURNS_BY, gone))
	var time := Time.get_ticks_msec() * 0.001
	ship.position = Vector3(at.x, LandView.SEA_LEVEL + sin(time * 0.9) * 0.03, at.y)
	ship.rotation = Vector3(sin(time * 0.7) * 0.025, angle, sin(time * 0.55) * 0.015)
	ship.transparency = 1.0 - clampf(near * 5.0, 0.0, 1.0)
