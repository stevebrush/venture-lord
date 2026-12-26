extends Node3D
## Hides what nobody has seen, and dims what nobody can see now.

const B := preload("res://scripts/sim/balance.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const LandView := preload("res://scripts/view/map/land_view.gd")
const PeopleView := preload("res://scripts/view/map/people_view.gd")
const Sight := preload("res://scripts/sim/sight.gd")
const WorldMap := preload("res://scripts/sim/world_map.gd")

const DOTS := 2  ## Of the picture of what is in sight, for each cell.
const EDGE := 1.35  ## How much further that fades out to than people see.
const ON_TOP := 50  ## Drawn after everything on the map but outlines.

var explored: ImageTexture  ## A dot for each cell, white where it has been seen.

var _seen_count := -1
var _sheet := MeshInstance3D.new()
var _watch := SubViewport.new()
var _eyes := Node2D.new()
var _glow: GradientTexture2D
var _places: Array[Rect2] = []  ## Around everyone and everything that can see.


## Is given the camera, to stay in front of it.
func setup(camera: Camera3D, noise: Texture2D) -> void:
	explored = ImageTexture.create_from_image(Image.create_empty(WorldMap.SIZE, WorldMap.SIZE, false, Image.FORMAT_L8))
	_watch.size = Vector2i.ONE * WorldMap.SIZE * DOTS
	_watch.disable_3d = true
	_watch.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_watch)
	_glow = GradientTexture2D.new()
	_glow.fill = GradientTexture2D.FILL_RADIAL
	_glow.fill_from = Vector2(0.5, 0.5)
	_glow.fill_to = Vector2(0.5, 0.0)
	_glow.gradient = Gradient.new()
	_glow.gradient.set_offset(0, 0.62)
	_glow.gradient.set_color(0, Color.WHITE)
	_glow.gradient.set_color(1, Color(1, 1, 1, 0))
	_watch.add_child(_eyes)
	_eyes.draw.connect(func() -> void:
		_eyes.draw_rect(Rect2(Vector2.ZERO, _watch.size), Color.BLACK)
		for place in _places:
			_eyes.draw_texture_rect(_glow, place, false)
	)

	var quad := QuadMesh.new()
	_sheet.mesh = quad
	_sheet.extra_cull_margin = 16384.0
	_sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var material := ShaderMaterial.new()
	material.shader = preload("res://scripts/view/map/fog.gdshader")
	material.render_priority = ON_TOP
	material.set_shader_parameter("explored", explored)
	material.set_shader_parameter("in_sight", _watch.get_texture())
	material.set_shader_parameter("noise", noise)
	material.set_shader_parameter("size", float(WorldMap.SIZE))
	material.set_shader_parameter("sea_level", LandView.SEA_LEVEL)
	_sheet.material_override = material
	camera.add_child(_sheet)
	_sheet.position = Vector3(0, 0, -10)


## `ship` is where the ship is, or null if there is none.
func show_state(sim: Colony, people: PeopleView, ship: Variant) -> void:
	if sim.map.explored_count != _seen_count:
		_seen_count = sim.map.explored_count
		var dots := sim.map.explored.duplicate()
		for i in dots.size():
			dots[i] = dots[i] * 255
		explored.update(Image.create_from_data(WorldMap.SIZE, WorldMap.SIZE, false, Image.FORMAT_L8, dots))
	_places.clear()
	for settler in sim.settlers:
		_watch_from(people.place_of(settler), Sight.reach_of(sim, settler))
	for building in sim.buildings:
		_watch_from(Vector2(building.cell), B.SIGHT)
	if ship != null:
		_watch_from(ship, B.SIGHT)
	_eyes.queue_redraw()


func _watch_from(at: Vector2, reach: int) -> void:
	var far := reach * EDGE
	_places.append(Rect2((at + Vector2.ONE * (0.5 - far)) * DOTS, Vector2.ONE * far * 2.0 * DOTS))
