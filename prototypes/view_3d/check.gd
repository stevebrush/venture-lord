extends SceneTree
## Checks the 3D test scene. Opens a window, since it has to draw.
##
##   Godot --path . --script res://prototypes/view_3d/check.gd -- --do=shots,controls,clicks,speed,costs --out=/tmp/shots

const Eye := preload("eye.gd")
const Main := preload("main.gd")
const WorldMap := preload("res://scripts/sim/world_map.gd")

const MEASURED_FOR := 3.0  ## Seconds at each zoom.

var _options := {"do": "shots,controls,clicks,speed", "out": "/tmp/view_3d"}
var _main: Main


func _initialize() -> void:
	for argument in OS.get_cmdline_user_args():
		var parts := argument.trim_prefix("--").split("=")
		if parts.size() == 2:
			_options[parts[0]] = parts[1]
	_run()


func _run() -> void:
	var began := Time.get_ticks_msec()
	_main = load("res://prototypes/view_3d/view_3d.tscn").instantiate()
	root.add_child(_main)
	await process_frame
	_main.eye.edge_pans = false
	print("ready after %.1f s, %d trees, %d people" % [(Time.get_ticks_msec() - began) / 1000.0, _main.forest.count(), _main.sim.settlers.size()])
	var jobs := String(_options["do"]).split(",")
	if jobs.has("shots"):
		await _take_shots()
	if jobs.has("controls"):
		await _try_controls()
	if jobs.has("clicks"):
		await _check_clicks()
	if jobs.has("costs"):
		await _find_costs()
	if jobs.has("speed"):
		await _measure()
	quit()


func _take_shots() -> void:
	DirAccess.make_dir_recursive_absolute(_options["out"])
	for i in 700:
		_main.people.remember_positions(_main.sim)
		_main.sim.tick()
	var town := Vector2(_main.sim.map.landing + _main.sim.map.inland() * 7)
	var hills := _highest()
	for shot: Array in [
		["town", town, 4, 0], ["town_close", town + Vector2(1, 0), 6, 0], ["town_turned", town, 4, 1], ["town_behind", town, 4, 2],
		["hills", hills, 3, 0], ["hills_turned", hills, 3, 2], ["far", town - Vector2(12, 0), 0, 0], ["middle", town - Vector2(8, 0), 2, 0],
	]:
		_main.eye.look(_main.land.place(shot[1]), shot[2], shot[3])
		for i in 12:
			await process_frame
		root.get_texture().get_image().save_png("%s/%s.png" % [_options["out"], shot[0]])
		print("saved ", shot[0])


func _highest() -> Vector2:
	var best := Vector2i(40, 40)
	for y in range(12, WorldMap.SIZE - 12):
		for x in range(12, WorldMap.SIZE - 12):
			if _main.land.step_at(x, y) > _main.land.step_at(best.x, best.y):
				best = Vector2i(x, y)
	return Vector2(best)


## Plays with the mouse and keyboard, as a person would.
func _try_controls() -> void:
	_main.set_speed(0)
	_main.eye.look(_main.land.place(Vector2(_main.sim.map.landing + _main.sim.map.inland() * 9)), 3, 0)
	await process_frame
	var middle := root.get_visible_rect().size / 2.0
	var ahead: Vector3 = _main.land.under(_main.eye.position, -_main.eye.basis.z)
	for turn in 4:
		_press(KEY_E)
		await create_timer(Eye.TURN_TIME + 0.1).timeout
		var at := _main.eye.unproject_position(ahead)
		_say(at.distance_to(middle) < 2.0, "turn %d keeps the middle in place" % (turn + 1))

	var corner := middle * Vector2(1.5, 0.6)
	var spot: Vector3 = _main.land.under(_main.eye.project_ray_origin(corner), _main.eye.project_ray_normal(corner))
	for wheel: MouseButton in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		_mouse(wheel, corner)
		await create_timer(Eye.ZOOM_TIME + 0.1).timeout
		_say(_main.eye.unproject_position(spot).distance_to(corner) < 2.0, "zooming keeps what is under the mouse in place")

	var who := _main.sim.settlers[3]
	_main.eye.look(_main.people.middle_of(who.id), 5, 1)
	await process_frame
	_mouse(MOUSE_BUTTON_LEFT, _main.eye.unproject_position(_main.people.middle_of(who.id)))
	await process_frame
	var found := _main.sim.settler_by_id(_main._person)
	_say(found != null and found.pos.distance_to(who.pos) < 1.0, "clicking someone picks them")

	# The first place with room for a storehouse, up on a hill.
	var before := _main.sim.buildings.size()
	for tile in WorldMap.cells_in(Rect2i(20, 15, WorldMap.SIZE - 60, WorldMap.SIZE - 30)):
		if _main.land.step_at(tile.x, tile.y) >= 2 and _main._problem(_main._footprint(tile)) == "":
			_main.eye.look(_main.land.place(Vector2(tile)), 4, 2)
			await process_frame
			_press(KEY_B)
			_mouse(MOUSE_BUTTON_LEFT, _main.eye.unproject_position(_main.land.place(Vector2(tile))))
			await process_frame
			_say(_main.sim.buildings.size() == before + 1 and _main.sim.buildings.back().rect().has_point(tile), "placing a storehouse %d steps up" % _main.land.step_at(tile.x, tile.y))
			for i in 10:
				await process_frame
			DirAccess.make_dir_recursive_absolute(_options["out"])
			root.get_texture().get_image().save_png("%s/on_a_hill.png" % _options["out"])
			break


func _say(is_right: bool, what: String) -> void:
	print("  %s: %s" % ["ok" if is_right else "WRONG", what])


func _press(key: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.pressed = true
	root.push_input(event)


func _mouse(button: MouseButton, at: Vector2) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = button
	event.position = at
	event.pressed = true
	root.push_input(event, true)


## Asks what is under the middle of each tile on the screen, from each side. It
## must be that tile, unless a hill is in the way.
func _check_clicks() -> void:
	var asked := 0
	var hidden := 0
	var wrong := 0
	var edge_on := 0
	for side in 4:
		for step: int in [1, 4]:
			for middle in [Vector2(WorldMap.SIZE - 26, 48), Vector2(45, 30), _highest(), Vector2(25, WorldMap.SIZE - 26)]:
				_main.eye.look(_main.land.place(middle), step, side)
				await process_frame
				var screen := root.get_visible_rect()
				for cell in WorldMap.cells_in(Rect2i(Vector2i(middle) - Vector2i(9, 9), Vector2i(19, 19))):
					if not _main.sim.map.in_bounds(cell):
						continue
					var spot := _main.land.place(Vector2(cell))
					var at := _main.eye.unproject_position(spot)
					if not screen.has_point(at):
						continue
					asked += 1
					if _main.tile_under(at) == cell:
						continue
					var hit: Variant = _main.land.under(_main.eye.project_ray_origin(at), _main.eye.project_ray_normal(at))
					if hit != null and (hit - spot).dot(_main.eye.basis.z) > 0.05:
						hidden += 1
					else:
						# A tile that slopes away as steeply as the camera looks down is
						# only an edge on the screen. There is nothing of it to click.
						if _facing(cell) < 0.12:
							edge_on += 1
						else:
							wrong += 1
	print("clicks: %d tiles asked for, %d behind a hill, %d seen edge on, %d wrong" % [asked, hidden, edge_on, wrong])


## How squarely a tile faces the camera, from 1 to below 0.
func _facing(cell: Vector2i) -> float:
	var at := Vector2(cell)
	var most := 1.0
	for aside: Vector2 in [Vector2(0.1, 0.05), Vector2(-0.1, -0.05), Vector2(0.05, -0.1), Vector2(-0.05, 0.1)]:
		var x := _main.land.place(at + aside + Vector2(0.02, 0)) - _main.land.place(at + aside)
		var y := _main.land.place(at + aside + Vector2(0, 0.02)) - _main.land.place(at + aside)
		most = minf(most, y.cross(x).normalized().dot(_main.eye.basis.z))
	return most


## What each part of the drawing costs, by leaving it out.
func _find_costs() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	_main.eye.look(_main.land.place(Vector2(_main.sim.map.landing + _main.sim.map.inland() * 9)), 4, 0)
	print("window %s, picture %s, scale %s" % [root.size, root.get_texture().get_image().get_size(), root.scaling_3d_scale])
	var sun: DirectionalLight3D = _main.sun
	var parts := {
		"everything": func(_on: bool) -> void: pass,
		"no smoothing (MSAA)": func(on: bool) -> void: root.msaa_3d = Viewport.MSAA_4X if on else Viewport.MSAA_DISABLED,
		"MSAA 2x": func(on: bool) -> void: root.msaa_3d = Viewport.MSAA_4X if on else Viewport.MSAA_2X,
		"no shadows": func(on: bool) -> void: sun.shadow_enabled = on,
		"no forest": func(on: bool) -> void: _main.forest.visible = on,
		"no people": func(on: bool) -> void: _main.people.visible = on,
		"people not animated": func(on: bool) -> void: _main.people.each_player(func(player: AnimationPlayer) -> void: player.active = on),
		"people casting no shadow": func(on: bool) -> void: _main.people.each_body(func(body: MeshInstance3D) -> void: body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if on else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF),
		"bodies hidden": func(on: bool) -> void: _main.people.each_body(func(body: MeshInstance3D) -> void: body.visible = on),
		"no land or sea": func(on: bool) -> void: _main.land.visible = on,
		"half the pixels each way": func(on: bool) -> void: root.scaling_3d_scale = 1.0 if on else 0.5,
	}
	for part: String in parts:
		parts[part].call(false)
		for i in 5:
			await process_frame
		var began := Time.get_ticks_usec()
		for i in 25:
			await process_frame
		print("  %-26s %5.1f ms, scripts %4.1f" % [part, (Time.get_ticks_usec() - began) / 25000.0, Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0])
		parts[part].call(true)


func _measure() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	var town := _main.land.place(Vector2(_main.sim.map.landing + _main.sim.map.inland() * 9))
	print("drawing at ", root.get_texture().get_size())
	for speed: int in [1, 8]:
		_main.set_speed(speed)
		for step in Eye.SIZES.size():
			_main.eye.look(town, step, 0)
			for i in 20:
				await process_frame
			var times: Array[float] = []
			var total := 0.0
			var before := Time.get_ticks_usec()
			while total < MEASURED_FOR * 1000.0 / (1 if speed == 1 else 2):
				await process_frame
				var now := Time.get_ticks_usec()
				times.append((now - before) / 1000.0)
				total += times.back()
				before = now
			times.sort()
			print("speed %d, %4.1f tiles high: %5.1f ms a frame, %5.1f at worst (1 in 100), %d draw calls, %d triangles" % [
				speed, Eye.SIZES[step], total / times.size(), times[times.size() * 99 / 100],
				Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME),
			])
