extends Node3D
## A test of drawing the game in 3D: does it look right, is it fast enough, and is
## it pleasant to control? Runs the real sim on a real map. Not part of the game.
##
##   Godot --path . res://prototypes/view_3d/view_3d.tscn -- --seed=1 --sea=south,east

const B := preload("res://scripts/sim/balance.gd")
const Building := preload("res://scripts/sim/building.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Construction := preload("res://scripts/sim/construction.gd")
const Crews := preload("res://scripts/sim/crews.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Eye := preload("eye.gd")
const Forest := preload("forest.gd")
const Houses := preload("houses.gd")
const Land := preload("land.gd")
const People := preload("people.gd")
const Place := preload("res://scripts/sim/place.gd")
const Widgets := preload("res://scripts/view/widgets.gd")
const Woodcutting := preload("res://scripts/sim/woodcutting.gd")
const WorldMap := preload("res://scripts/sim/world_map.gd")

const SECONDS_PER_DAY := 8.0
const MAX_TICKS_PER_FRAME := 40
const GOOD := Color(0.55, 0.85, 0.35, 0.75)
const BAD := Color(0.85, 0.22, 0.15, 0.75)
const PLAIN := Color(1.0, 0.95, 0.75, 0.75)
const HELP := "WASD or edges: move     Wheel: zoom     Q / E: turn the map     Space, 1 2 3: speed     B: place a storehouse     G: tile grid"
const GROUND_NAMES := ["Deep water", "Shallows", "Beach", "Open ground", "Marsh"]

var sim := Colony.new()
var land := Land.new()
var forest := Forest.new()
var houses := Houses.new()
var people := People.new()
var eye := Eye.new()
var speed := 1
var sun := DirectionalLight3D.new()

var _last_speed := 1
var _clock := 0.0
var _seen_revision := -1
var _is_placing := false
var _has_grid := false
var _person := -1  ## Whoever was clicked.
var _said := ""  ## What the last click was on, if it wasn't a person.
var _outline := MeshInstance3D.new()
var _ghost := MeshInstance3D.new()
var _ring := MeshInstance3D.new()
var _info := Label.new()
var _numbers := Label.new()


func _ready() -> void:
	var seed_value := 1
	var place := Place.new()
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--seed="):
			seed_value = argument.trim_prefix("--seed=").to_int()
		elif argument.begins_with("--sea="):
			place = Place.by_the_sea(argument.trim_prefix("--sea="))
	sim.setup(seed_value, place)
	var noise := _noise_picture()
	land.setup(sim.map, noise)
	add_child(land)
	_start_colony()
	forest.setup(land)
	add_child(forest)
	houses.setup(land, noise)
	add_child(houses)
	people.setup(land)
	add_child(people)
	_light()
	add_child(eye)
	eye.setup(land)
	eye.focus = land.place(Vector2(sim.map.landing + sim.map.inland() * 7))
	_ghost.mesh = houses.make(Defs.STOREHOUSE)
	_ghost.transparency = 0.45
	_ghost.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for shape: MeshInstance3D in [_outline, _ghost, _ring]:
		shape.hide()
		add_child(shape)
	_add_labels()


func _process(delta: float) -> void:
	_clock += delta * speed * B.TICKS_PER_DAY / SECONDS_PER_DAY
	var ticks := int(_clock)
	_clock -= ticks
	ticks = mini(ticks, MAX_TICKS_PER_FRAME)
	for i in ticks:
		if i == ticks - 1:
			people.remember_positions(sim)
		sim.tick()
	people.show_state(sim, _clock, delta, speed)
	houses.show_state(sim)
	if sim.revision != _seen_revision:
		_seen_revision = sim.revision
		forest.refresh()
	sun.directional_shadow_max_distance = eye.far
	_show_mouse()
	_numbers.text = "%d frames a second" % Engine.get_frames_per_second()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_LEFT:
			click(event.position)
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			_is_placing = false
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_SPACE:
				set_speed(_last_speed if speed == 0 else 0)
			KEY_1:
				set_speed(1)
			KEY_2:
				set_speed(3)
			KEY_3:
				set_speed(8)
			KEY_B:
				_is_placing = not _is_placing
			KEY_G:
				_has_grid = not _has_grid
				land.ground.set_shader_parameter("grid", 0.45 if _has_grid else 0.0)
			KEY_ESCAPE:
				if _is_placing:
					_is_placing = false
				else:
					get_tree().quit()


func set_speed(to: int) -> void:
	if speed > 0:
		_last_speed = speed
	speed = to


## The tile at a place on the screen, or null.
func tile_under(at: Vector2) -> Variant:
	var spot: Variant = land.under(eye.project_ray_origin(at), eye.project_ray_normal(at))
	if spot == null:
		return null
	return Vector2i(roundi(spot.x), roundi(spot.z)).clampi(0, WorldMap.SIZE - 1)


func click(at: Vector2) -> void:
	var tile: Variant = tile_under(at)
	if _is_placing:
		if tile != null:
			_place(tile)
		return
	_person = -1
	var someone := people.near(sim, eye, at, 0.35 * get_viewport().get_visible_rect().size.y / eye.size)
	if someone != null:
		_person = someone.id
	elif tile != null:
		var building := sim.building_at(tile)
		_said = building.title() if building != null else _describe(tile)


func _show_mouse() -> void:
	var tile: Variant = tile_under(get_viewport().get_mouse_position())
	_ring.visible = _person >= 0 and sim.settler_by_id(_person) != null
	if _ring.visible:
		var settler := sim.settler_by_id(_person)
		_ring.position = people.middle_of(_person) - Vector3.UP * People.TALL * 0.52
		_said = "%s, %s" % [settler.name, "idle" if settler.is_idle() else "at work"]
	_outline.visible = tile != null
	_ghost.visible = tile != null and _is_placing
	if tile == null:
		return
	if not _is_placing:
		_drape(Rect2i(tile, Vector2i.ONE), PLAIN)
		_info.text = "%s\n%s" % [_said, _describe(tile)] if _said != "" else _describe(tile)
		return
	var rect := _footprint(tile)
	var problem := _problem(rect)
	_drape(rect, GOOD if problem == "" else BAD)
	_ghost.position = land.place(Vector2(rect.position) + Vector2(rect.size - Vector2i.ONE) / 2.0)
	_info.text = "Click to build a storehouse here" if problem == "" else problem


func _describe(tile: Vector2i) -> String:
	var words: String = GROUND_NAMES[sim.map.terrain_at(tile)]
	if sim.map.trees.has(tile):
		words = "Woods"
	var high := land.step_at(tile.x, tile.y)
	if sim.map.slope_at(tile) > 0:
		words += ", on a slope"
	return words + (", %d up" % high if high > 0 else "")


func _footprint(tile: Vector2i) -> Rect2i:
	return Rect2i(tile - Vector2i(1, 1), Defs.DEFS[Defs.STOREHOUSE]["size"])


func _problem(rect: Rect2i) -> String:
	if not Rect2i(0, 0, WorldMap.SIZE, WorldMap.SIZE).encloses(rect):
		return "That's off the edge of the map."
	return Construction.placement_problem(sim, Defs.STOREHOUSE, rect.position)


## Built there and then, as this is only to try out placing things.
func _place(tile: Vector2i) -> void:
	var rect := _footprint(tile)
	if _problem(rect) != "":
		return
	_said = _order(Defs.STOREHOUSE, rect.position)
	if _said == "":
		sim.apply_command({"type": "dev_finish", "id": sim.buildings.back().id})
		_is_placing = false


func _order(kind: String, cell: Vector2i) -> String:
	sim.apply_command({"type": "dev_stock", "good": B.Good.TIMBER, "count": 60})
	var plan := Construction.plan_building(sim, kind, cell)
	var trees: Array[Vector2i] = []
	if kind == Defs.LUMBER_CAMP:
		trees = Woodcutting.trees_for(sim, plan, Rect2i(cell - Vector2i(7, 7), Vector2i(16, 16)))
	return sim.apply_command({
		"type": "place_building", "kind": kind, "cell": cell, "workers": Crews.suggest_workers(sim, plan), "trees": trees,
	})


## A storehouse that is finished, and a lumber camp and a cottage at work.
func _start_colony() -> void:
	sim.apply_command({"type": "dev_unlock", "on": true})
	sim.apply_command({"type": "dev_needs", "on": false})
	sim.apply_command({"type": "dev_weather", "hold": 1})
	_open(Defs.STOREHOUSE, 6)
	sim.apply_command({"type": "dev_finish", "id": 0})
	_open(Defs.LUMBER_CAMP, 10)
	_open(Defs.COTTAGE, 6)


## Puts something on level ground inland, with a gap round it.
func _open(kind: String, nearest: int) -> void:
	for away in range(nearest, 30):
		for along: int in [0, -4, 4, -7, 7]:
			var cell := sim.map.landing + sim.map.inland() * away + sim.map.leftward() * along
			var rect := Rect2i(cell, Defs.DEFS[kind]["size"])
			var is_clear := not sim.buildings.any(func(other: Building) -> bool: return other.rect().grow(1).intersects(rect))
			if is_clear and Construction.placement_problem(sim, kind, cell) == "":
				var problem := _order(kind, cell)
				if problem != "":
					push_warning(problem)
				return


## Outlines tiles, lying along the ground.
func _drape(rect: Rect2i, color: Color) -> void:
	var lines := ImmediateMesh.new()
	lines.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	lines.surface_set_color(color)
	var corners := [rect.position, Vector2i(rect.end.x, rect.position.y), rect.end, Vector2i(rect.position.x, rect.end.y)]
	for i in 4:
		var from: Vector2i = corners[i]
		var to: Vector2i = corners[(i + 1) % 4]
		var step := (to - from).sign()
		var inward := Vector2(-step.y, step.x) * (0.012 + eye.size * 0.0022)
		while from != to:
			var a := _just_above(from)
			var b := _just_above(from + step)
			var c := b + Vector3(inward.x, 0, inward.y)
			var d := a + Vector3(inward.x, 0, inward.y)
			for point: Vector3 in [a, b, c, a, c, d]:
				lines.surface_add_vertex(point)
			from += step
	lines.surface_end()
	_outline.mesh = lines


func _just_above(corner: Vector2i) -> Vector3:
	return Vector3(corner.x - 0.5, maxf(land.corner(corner.x, corner.y), Land.SEA_LEVEL) + 0.03, corner.y - 0.5)


func _light() -> void:
	sun.rotation_degrees = Vector3(-38, -72, 0)
	sun.light_color = Color(1.0, 0.93, 0.80)
	sun.light_energy = 1.85
	sun.shadow_enabled = true
	sun.shadow_blur = 1.2
	sun.shadow_opacity = 0.80
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.shadow_bias = 0.03
	sun.shadow_normal_bias = 0.5
	add_child(sun)
	var around := WorldEnvironment.new()
	var sky := Environment.new()
	sky.background_mode = Environment.BG_COLOR
	sky.background_color = Color(0.035, 0.05, 0.06)
	sky.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	sky.ambient_light_color = Color(0.66, 0.74, 0.84)
	sky.ambient_light_energy = 0.60
	sky.adjustment_enabled = true
	sky.adjustment_contrast = 1.10
	sky.adjustment_saturation = 1.12
	around.environment = sky
	add_child(around)
	get_viewport().msaa_3d = Viewport.MSAA_4X

	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.vertex_color_use_as_albedo = true
	glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glow.cull_mode = BaseMaterial3D.CULL_DISABLED
	_outline.material_override = glow
	var hoop := TorusMesh.new()
	hoop.inner_radius = 0.24
	hoop.outer_radius = 0.29
	_ring.mesh = hoop
	var gold := StandardMaterial3D.new()
	gold.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	gold.albedo_color = Color(1.0, 0.85, 0.35)
	_ring.material_override = gold
	_ring.scale = Vector3(1, 0.25, 1)


func _add_labels() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var help := Label.new()
	help.text = HELP
	for entry: Array in [[_info, Control.PRESET_BOTTOM_LEFT], [help, Control.PRESET_CENTER_TOP], [_numbers, Control.PRESET_BOTTOM_RIGHT]]:
		var paper := StyleBoxFlat.new()
		paper.bg_color = Widgets.PARCHMENT
		paper.border_color = Widgets.INK_FADED
		paper.set_border_width_all(1)
		paper.set_corner_radius_all(2)
		paper.set_content_margin_all(6)
		var label: Label = entry[0]
		label.add_theme_stylebox_override("normal", paper)
		label.add_theme_color_override("font_color", Widgets.INK)
		label.add_theme_font_size_override("font_size", 12)
		layer.add_child(label)
		label.set_anchors_and_offsets_preset(entry[1], Control.PRESET_MODE_MINSIZE, 8)
		label.grow_horizontal = Control.GROW_DIRECTION_BEGIN if label == _numbers else (Control.GROW_DIRECTION_BOTH if label == help else Control.GROW_DIRECTION_END)
		label.grow_vertical = Control.GROW_DIRECTION_END if label == help else Control.GROW_DIRECTION_BEGIN


func _noise_picture() -> ImageTexture:
	var noise := FastNoiseLite.new()
	noise.seed = 3
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = 0.022
	noise.fractal_octaves = 4
	var picture := noise.get_seamless_image(512, 512)
	picture.generate_mipmaps()
	return ImageTexture.create_from_image(picture)
