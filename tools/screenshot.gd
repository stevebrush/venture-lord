extends SceneTree
## Plays the real game for some days with a simple opening, saving a picture
## along the way. Opens a window, since headless runs can't draw.
##
##   Godot --path . --script res://tools/screenshot.gd -- --seed=1 \
##       --out=/tmp/shots --days=0,3,12 --zoom=1 --side=1
##
## zoom goes from -4, far off, to 2, close up. side is quarter turns of the map.

const B := preload("res://scripts/sim/balance.gd")
const Building := preload("res://scripts/sim/building.gd")
const Construction := preload("res://scripts/sim/construction.gd")
const Crews := preload("res://scripts/sim/crews.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Main := preload("res://scripts/view/main.gd")
const Woodcutting := preload("res://scripts/sim/woodcutting.gd")

var _options := {"out": "/tmp/venture-lord", "days": "0,3,6,12", "zoom": "0", "side": "0"}


func _initialize() -> void:
	for argument in OS.get_cmdline_user_args():
		var parts := argument.trim_prefix("--").split("=")
		if parts.size() == 2:
			_options[parts[0]] = parts[1]
	DirAccess.make_dir_recursive_absolute(_options["out"])
	_play()


func _play() -> void:
	Main.is_quiet = true
	var main: Main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	_give_orders(main)
	main._map.eye.edge_pans = false
	main._map.eye.look(main._map.land.place(main.sim.map.landing + main.sim.map.inland() * 6), 4 + int(_options["zoom"]), int(_options["side"]))
	for day in String(_options["days"]).split(","):
		while main.sim.tick_count < day.to_float() * B.TICKS_PER_DAY:
			main._map.remember_positions(main.sim)
			main.sim.tick()
		for i in 3:
			await process_frame
		var path := "%s/day_%s.png" % [_options["out"], day]
		root.get_texture().get_image().save_png(path)
		print("saved ", path)
	quit()


func _give_orders(main: Main) -> void:
	main.command({"type": "dev_unlock", "on": true})
	main.command({"type": "dev_stock", "good": B.Good.TIMBER, "count": 60})
	_place(main, Defs.LUMBER_CAMP, 11)
	var store := _place(main, Defs.STOREHOUSE, 6)
	_place(main, Defs.BUNKHOUSE, 5)
	var empty := _place(main, Defs.BUNKHOUSE, 5)  # To show a site waiting for people.
	main.command({"type": "send_workers", "id": empty.id, "workers": [] as Array[int]})
	main.open_building(store.id)


## Puts a building on the nearest free spot inland, leaving a gap round it.
func _place(main: Main, kind: String, nearest: int) -> Building:
	var sim := main.sim
	for away in range(nearest, 24):
		for along: int in [0, -4, 4, -8, 8]:
			var cell := sim.map.landing + sim.map.inland() * away + sim.map.leftward() * along
			var clear := true
			for other in sim.buildings:
				if other.rect().grow(1).intersects(Rect2i(cell, Vector2i(3, 2))):
					clear = false
			if clear and Construction.placement_problem(sim, kind, cell) == "":
				var plan := Construction.plan_building(sim, kind, cell)
				var trees: Array[Vector2i] = []
				if kind == Defs.LUMBER_CAMP:
					var woods := Rect2i(sim.map.landing + sim.map.inland() * 10 - Vector2i(8, 8), Vector2i(16, 16))
					trees = Woodcutting.trees_for(sim, plan, woods)
				main.command({"type": "place_building", "kind": kind, "cell": cell, "workers": Crews.suggest_workers(sim, plan), "trees": trees})
				return sim.buildings.back()
	return null
