extends Node3D
## What is out on the water: shoals of fish, and ships from England.

const B := preload("res://scripts/sim/balance.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Fishing := preload("res://scripts/sim/fishing.gd")
const LandView := preload("res://scripts/view/map/land_view.gd")
const Maker := preload("res://scripts/view/map/maker.gd")
const Ship := preload("res://scripts/sim/ship.gd")
const ShipModel := preload("res://scripts/view/map/ship_model.gd")
const WorldMap := preload("res://scripts/sim/world_map.gd")

const LEAPS_EVERY := 5.0  ## Seconds, at each spot.
const LEAP := 0.9
const BACK := Color(0.21, 0.225, 0.20)
const SCUTES := Color(0.52, 0.50, 0.42)
const BELLY := Color(0.50, 0.48, 0.42)
const LEAPS_OFF := 1.7  ## Cells out to sea from a spot, clear of any stage.
const SAILS_FROM := Vector2(22, 20)  ## From where it lies, in cells out to sea and to the left.
const LIES := Vector2(3.0, -1.5)  ## From the first deep water, the same way.

var ship := MeshInstance3D.new()
var shoals: Dictionary[Vector2i, MeshInstance3D] = {}
var sturgeon: Dictionary[Vector2i, MeshInstance3D] = {}  ## One that leaps at each spot, while they run.

var _fish := ArrayMesh.new()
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


func show_state(sim: Colony) -> void:
	_show_shoals(sim)
	_show_ship(sim)


func _show_shoals(sim: Colony) -> void:
	var season := Fishing.season(sim)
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
		shoals[cell].material_override.set_shader_parameter("fish", fish)
		_show_leaping(cell, Vector2(cell) + Vector2(sim.map.seaward) * LEAPS_OFF, shoals[cell].visible and season == Fishing.Season.RUN)


## A sturgeon throws itself clear of the water now and then, as they do.
func _show_leaping(cell: Vector2i, at: Vector2, is_running: bool) -> void:
	if not sturgeon.has(cell):
		if not is_running:
			return
		var fish := MeshInstance3D.new()
		fish.mesh = _fish
		add_child(fish)
		sturgeon[cell] = fish
	var time := Time.get_ticks_msec() * 0.001 + (cell.x * 7 + cell.y * 3) % 50 * 0.1
	var part := fmod(time, LEAPS_EVERY) / LEAP
	sturgeon[cell].visible = is_running and part < 1.0
	if not sturgeon[cell].visible:
		return
	var turn := Basis(Vector3.UP, floorf(time / LEAPS_EVERY) * 2.4 + cell.x)
	var over := Vector3(0, sin(part * PI) * 0.95 - 0.15, (part - 0.5) * 1.3)
	sturgeon[cell].position = Vector3(at.x, LandView.SEA_LEVEL, at.y) + turn * over
	sturgeon[cell].basis = turn * Basis(Vector3.RIGHT, -cos(part * PI) * 1.0)


## Where a ship lies off the landing place.
static func berth(sim: Colony) -> Vector2:
	var deep := sim.map.landing
	while sim.map.in_bounds(deep) and sim.map.terrain_at(deep) != WorldMap.Terrain.DEEP:
		deep += sim.map.seaward
	return Vector2(deep) + Vector2(sim.map.seaward) * LIES.x + Vector2(sim.map.leftward()) * LIES.y


## Comes in from the open sea, lies off the landing place, and goes the same way.
func _show_ship(sim: Colony) -> void:
	var at_state := sim.ship.at
	var near := sim.ship.how_near()
	ship.visible = at_state != Ship.At.SEA
	if not ship.visible:
		return
	var out := Vector2(sim.map.seaward)
	var left := Vector2(sim.map.leftward())
	var berth := berth(sim)
	var from := berth + out * SAILS_FROM.x + left * SAILS_FROM.y
	var at := berth.lerp(from, pow(1.0 - near, 1.4))
	ship.mesh = _at_anchor if at_state == Ship.At.HERE else _at_sea
	# At anchor it lies along the shore.
	var way := (berth - from).normalized()
	if at_state == Ship.At.LEAVING:
		way = -way
	elif at_state == Ship.At.HERE:
		way = -left
	var time := Time.get_ticks_msec() * 0.001
	ship.position = Vector3(at.x, LandView.SEA_LEVEL + sin(time * 0.9) * 0.03, at.y)
	ship.rotation = Vector3(sin(time * 0.7) * 0.025, atan2(-way.y, way.x), sin(time * 0.55) * 0.015)
	ship.transparency = 1.0 - clampf(near * 5.0, 0.0, 1.0)
