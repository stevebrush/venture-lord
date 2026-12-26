extends SceneTree
## Checks the map as it is drawn. Opens a window, since it has to draw.
##
##   Godot --path . --script res://tools/check_map.gd -- --do=shots,clicks,speed --out=/tmp/shots
##
## shots: pictures of a colony with one of everything. clicks: whether what is under the
## mouse is what is drawn there. speed: how long a frame takes at each zoom, with as many
## people as --people says.

const B := preload("res://scripts/sim/balance.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Construction := preload("res://scripts/sim/construction.gd")
const Crews := preload("res://scripts/sim/crews.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Eye := preload("res://scripts/view/map/eye.gd")
const Main := preload("res://scripts/view/main.gd")
const MapView := preload("res://scripts/view/map/map_view.gd")
const Newcomers := preload("res://scripts/sim/newcomers.gd")
const Woodcutting := preload("res://scripts/sim/woodcutting.gd")
const WorldMap := preload("res://scripts/sim/world_map.gd")

const MEASURED_FOR := 1.5  ## Seconds at each zoom.

var _options := {"do": "shots,clicks,speed", "out": "/tmp/map", "seed": "1", "people": "100", "sea": "east"}
var _main: Main
var _map: MapView


func _initialize() -> void:
	for argument in OS.get_cmdline_user_args():
		var parts := argument.trim_prefix("--").split("=")
		if parts.size() == 2:
			_options[parts[0]] = parts[1]
	_run()


func _run() -> void:
	var began := Time.get_ticks_msec()
	Main.is_quiet = true
	_main = load("res://scenes/main.tscn").instantiate()
	_main.map_seed = int(_options["seed"])
	root.add_child(_main)
	await process_frame
	_map = _main._map
	_map.eye.edge_pans = false
	print("ready after %.1f s, %d trees, %d people" % [(Time.get_ticks_msec() - began) / 1000.0, _main.sim.map.trees.size(), _main.sim.settlers.size()])
	var jobs := String(_options["do"]).split(",")
	if jobs.has("clicks"):
		await _check_clicks()
	if jobs.has("speed"):
		await _measure()
	if jobs.has("shots"):
		await _take_shots()
	quit()


func _take_shots() -> void:
	DirAccess.make_dir_recursive_absolute(_options["out"])
	var sim := _main.sim
	_one_of_everything(sim)
	var town: Vector2 = sim.map.landing + sim.map.inland() * 7
	_main._hud.hide()
	for shot: Array in [["town", town, 3, 0], ["turned", town, 3, 1], ["behind", town, 3, 2], ["far", town, 0, 0]]:
		_map.eye.look(_map.land.place(shot[1]), shot[2], shot[3])
		(await _picture()).save_png("%s/%s.png" % [_options["out"], shot[0]])
	var close: Array[Image] = []
	for building in sim.buildings:
		close.append(await _close_up(Vector2(building.cell) + Vector2(building.rect().size) / 2.0))
	close.append(await _close_up(sim.neighbors.pos))
	close.append(await _close_up(Vector2(_map.sea.ship.position.x, _map.sea.ship.position.z)))
	for sheet in ceili(close.size() / 6.0):
		_save_sheet(close.slice(sheet * 6, sheet * 6 + 6), "close_%d" % (sheet + 1))


func _picture() -> Image:
	for i in 8:
		await process_frame
	return root.get_texture().get_image()


func _close_up(at: Vector2) -> Image:
	_map.eye.look(_map.land.place(at), 6, 0)
	var whole := await _picture()
	var size := whole.get_size()
	var part := whole.get_region(Rect2i(size.x * 27 / 100, size.y * 17 / 100, size.x * 46 / 100, size.y * 66 / 100))
	part.resize(500, 500 * part.get_height() / part.get_width(), Image.INTERPOLATE_LANCZOS)
	return part


## Six close-ups on one picture.
func _save_sheet(parts: Array, title: String) -> void:
	var size: Vector2i = parts[0].get_size()
	var sheet := Image.create_empty(size.x * 3, size.y * 2, false, parts[0].get_format())
	for i in parts.size():
		sheet.blit_rect(parts[i], Rect2i(Vector2i.ZERO, size), Vector2i(i % 3 * size.x, i / 3 * size.y))
	sheet.save_png("%s/%s.png" % [_options["out"], title])


## Every kind of building, some of them half built, corn, visitors and a ship.
func _one_of_everything(sim: Colony) -> void:
	sim.apply_command({"type": "dev_unlock", "on": true})
	sim.apply_command({"type": "dev_reveal"})
	sim.apply_command({"type": "dev_weather", "hold": 1})
	sim.apply_command({"type": "dev_needs", "on": false})
	sim.apply_command({"type": "dev_axes", "count": 20})
	Newcomers.bring_settlers(sim, 60)
	for kind: String in [Defs.STOREHOUSE, Defs.COOK_FIRE, Defs.KITCHEN, Defs.LUMBER_CAMP, Defs.WELL, Defs.BUNKHOUSE, Defs.HOUSE, Defs.CHAPEL, Defs.GRAVEYARD, Defs.HUNTING_CAMP, Defs.WATCH_HOUSE, Defs.OUTPOST, Defs.FIELD, Defs.FISHING_STAGE, Defs.HOG_PEN]:
		_place(sim, kind)
		sim.apply_command({"type": "dev_finish", "id": 0})
	for kind: String in [Defs.BUNKHOUSE, Defs.STOREHOUSE, Defs.LUMBER_CAMP]:
		_place(sim, kind)
	sim.apply_command({"type": "dev_visit"})
	for i in 7 * B.TICKS_PER_DAY:
		_map.remember_positions(sim)
		sim.tick()
	for building in sim.buildings:
		if building.is_field():
			building.crop.state = 2
			building.crop.days = 75
			building.crop.hoed = 100000
	sim.apply_command({"type": "dev_ship"})
	for i in int(1.2 * B.TICKS_PER_DAY):
		_map.remember_positions(sim)
		sim.tick()


func _place(sim: Colony, kind: String) -> void:
	sim.apply_command({"type": "dev_stock", "good": B.Good.TIMBER, "count": 60})
	sim.apply_command({"type": "dev_stock", "good": B.Good.SEED, "count": 1})
	for away in range(0 if kind == Defs.FISHING_STAGE else 4, 30):
		for along in range(-14, 15, 1 if kind == Defs.FISHING_STAGE else 3):
			var cell := sim.map.landing + sim.map.inland() * away + sim.map.leftward() * along
			if Construction.placement_problem(sim, kind, cell) != "":
				continue
			var plan := Construction.plan_building(sim, kind, cell)
			var trees: Array[Vector2i] = []
			if kind == Defs.LUMBER_CAMP:
				trees = Woodcutting.trees_for(sim, plan, Rect2i(cell - Vector2i(7, 7), Vector2i(16, 16)))
			var problem := sim.apply_command({
				"type": "place_building", "kind": kind, "cell": cell, "workers": Crews.suggest_workers(sim, plan), "trees": trees,
			})
			if problem != "":
				print(kind, ": ", problem)
			return


func _highest() -> Vector2:
	var best := Vector2i(40, 40)
	for y in range(12, WorldMap.SIZE - 12):
		for x in range(12, WorldMap.SIZE - 12):
			if _main.sim.map.step_at(Vector2i(x, y)) > _main.sim.map.step_at(best):
				best = Vector2i(x, y)
	return Vector2(best)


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
				_map.eye.look(_map.land.place(middle), step, side)
				await process_frame
				var screen := root.get_visible_rect()
				for cell in WorldMap.cells_in(Rect2i(Vector2i(middle) - Vector2i(9, 9), Vector2i(19, 19))):
					if not _main.sim.map.in_bounds(cell):
						continue
					var spot := _map.land.place(Vector2(cell))
					var at := _map.eye.unproject_position(spot)
					if not screen.has_point(at):
						continue
					asked += 1
					if _map.cell_at(at) == cell:
						continue
					var hit: Variant = _map.land.under(_map.eye.project_ray_origin(at), _map.eye.project_ray_normal(at))
					if hit != null and (hit - spot).dot(_map.eye.basis.z) > 0.05:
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
		var x := _map.land.place(at + aside + Vector2(0.02, 0)) - _map.land.place(at + aside)
		var y := _map.land.place(at + aside + Vector2(0, 0.02)) - _map.land.place(at + aside)
		most = minf(most, y.cross(x).normalized().dot(_map.eye.basis.z))
	return most


func _measure() -> void:
	Newcomers.bring_settlers(_main.sim, maxi(0, int(_options["people"]) - _main.sim.settlers.size()))
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	var town := _map.land.place(Vector2(_main.sim.map.landing + _main.sim.map.inland() * 9))
	print("%d people, drawn at %s" % [_main.sim.settlers.size(), root.size])
	for speed: int in [1, 8]:
		_main.set_speed(speed)
		for step in Eye.SIZES.size():
			_map.eye.look(town, step, 0)
			for i in 20:
				await process_frame
			var times: Array[float] = []
			var total := 0.0
			var before := Time.get_ticks_usec()
			while total < MEASURED_FOR * 1000.0:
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
