extends Node3D
## What is out on the water: shoals of fish, and ships from England.

const B := preload("res://scripts/sim/balance.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Fishing := preload("res://scripts/sim/fishing.gd")
const LandView := preload("res://scripts/view/map/land_view.gd")
const Ship := preload("res://scripts/sim/ship.gd")
const ShipModel := preload("res://scripts/view/map/ship_model.gd")
const WorldMap := preload("res://scripts/sim/world_map.gd")

const SAILS_FROM := Vector2(22, 20)  ## From where it lies, in cells out to sea and to the left.
const LIES := Vector2(3.0, -1.5)  ## From the first deep water, the same way.
const SAILS_OFF := 16.0  ## Seconds that the ship which brought them takes to go out of sight.

var ship := MeshInstance3D.new()
var shoals: Dictionary[Vector2i, MeshInstance3D] = {}

var _at_sea: ArrayMesh
var _at_anchor: ArrayMesh
## The ship that brought the colony, at the start of a game: it lies at anchor until
## sail_away(), then goes. This is only for show; the sim has no ship about.
var _brought := false
var _sailed := -1.0  ## When it set sail, in seconds.


func setup(wood: Material) -> void:
	_at_sea = ShipModel.make(wood, true)
	_at_anchor = ShipModel.make(wood, false)
	ship.hide()
	add_child(ship)


func show_state(sim: Colony) -> void:
	_show_shoals(sim)
	_show_ship(sim)


func _show_shoals(sim: Colony) -> void:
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
		shoals[cell].material_override.set_shader_parameter("fish", sim.map.fish[cell] / float(B.MOST_FISH))


## Has the ship that brought the colony lie at the landing place, until sail_away().
func hold_ship() -> void:
	_brought = true


func sail_away() -> void:
	_sailed = Time.get_ticks_msec() * 0.001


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
	if _brought and not sim.ship.is_about():
		at_state = Ship.At.HERE
		near = 1.0
		if _sailed >= 0.0:
			at_state = Ship.At.LEAVING
			near = 1.0 - (Time.get_ticks_msec() * 0.001 - _sailed) / SAILS_OFF
			if near <= 0.0:
				_brought = false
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
