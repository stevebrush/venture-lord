extends "res://tests/test_case.gd"
## What the map draws in Survival for the building that is chosen or being placed.

const Building := preload("res://scripts/sim/building.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Construction := preload("res://scripts/sim/construction.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Hud := preload("res://scripts/view/hud.gd")
const JobRating := preload("res://scripts/sim/job_rating.gd")
const Main := preload("res://scripts/view/main.gd")
const NeedToggles := preload("res://scripts/view/need_toggles.gd")
const Place := preload("res://scripts/sim/place.gd")
const WorldMap := preload("res://scripts/sim/world_map.gd")

const REACH: Array[String] = [Defs.COOK_FIRE, Defs.BUNKHOUSE, Defs.SAIL_CHURCH, Defs.WORKSHOP, Defs.WELL, Defs.SMOKEHOUSE, Defs.WATCH_HOUSE, Defs.PUBLIC_HOUSE, Defs.INFIRMARY, Defs.HOG_PEN]


## Whatever else the map is showing, a building that reaches others has a line round how far.
func test_map_lines() -> void:
	Main.is_quiet = true
	var main: Main = load("res://scenes/main.tscn").instantiate()
	main.place = Place.survival(42)
	main.place.picks_work = true
	main.game_seed = 42
	root.add_child(main)
	for i in 4:
		await process_frame
	main._hud.desk.hide()
	main.set_speed(0)
	var sim := main.sim
	sim.apply_command({"type": "dev_reveal"})
	sim.unlock_all = true
	for kind in REACH:
		var built := _put(sim, kind)
		if built == null:
			check(false, "no room for a %s" % kind)
			continue
		for view: int in [NeedToggles.NONE, JobRating.Part.BED, NeedToggles.ALL]:
			main.put_tool_away()
			main._view = view
			main._selected = built.id
			await process_frame
			await process_frame
			check(main._map.lit.visible, "no line round a %s that is chosen, with view %d" % [kind, view])
			check(not main._map.reached.visible and not main._map.worth.visible, "something else shows with a %s, with view %d" % [kind, view])
		main.put_tool_away()
		for walks: bool in [false, true]:
			main._shows_tracks = walks
			main.set_tool(Hud.Tool.BUILD, kind)
			await process_frame
			await process_frame
			check(main._map.lit.visible, "no line round a %s being placed, with footprints %s" % [kind, walks])
	# Arrows go to whatever it helps or harms, and nothing is tinted.
	main._shows_tracks = false
	main.put_tool_away()
	main._view = NeedToggles.NONE
	for kind: String in [Defs.COOK_FIRE, Defs.WORKSHOP]:
		main._selected = sim.buildings.filter(func(each: Building) -> bool: return each.kind == kind)[0].id
		await process_frame
		await process_frame
		check(not main._helped.is_empty() and main._map.arcs.visible, "no arrows from a %s" % kind)
	main.put_tool_away()
	main._selected = 0
	await process_frame
	await process_frame
	check(not main._map.arcs.visible, "arrows with nothing chosen")
	main._view = JobRating.Part.FOOD
	await process_frame
	await process_frame
	check(main._map.arcs.visible, "no arrows from the food")
	main._view = NeedToggles.NONE
	await _look_at_bands(main)
	main.queue_free()


## A place of work has a band to each thing it needs, which has snapped if that is out of reach. What only gives has none.
func _look_at_bands(main: Main) -> void:
	var sim := main.sim
	var fire: Building = sim.buildings.filter(func(each: Building) -> bool: return each.kind == Defs.COOK_FIRE)[0]
	main.set_process(false)
	main.set_tool(Hud.Tool.BUILD, Defs.LUMBER_CAMP)
	for far: int in [3, 40]:
		main._show_effects(fire.cell + sim.map.inland() * far)
		var band: Dictionary = main._map.bands._bands[JobRating.Part.FOOD]
		check_eq(band["torn"] >= 0.0, far == 40, "whether a band %d cells long has snapped" % far)
		check_eq(main._too_far.has(JobRating.Part.FOOD), far == 40, "whether food %d cells away is too far" % far)
	main._show_effects(fire.cell + sim.map.inland() * 3)
	check(main._map.bands._bands[JobRating.Part.FOOD]["torn"] < 0.0, "a band doesn't catch again")
	main.set_tool(Hud.Tool.BUILD, Defs.COOK_FIRE)
	main._show_effects(fire.cell + sim.map.inland() * 3)
	check(not main._map.bands.visible, "a cook fire has bands")
	main.set_process(true)


func _put(sim: Colony, kind: String) -> Building:
	for cell in WorldMap.cells_in(Rect2i(sim.map.landing + sim.map.inland() * 14, Vector2i.ONE).grow(16)):
		if Construction.placement_problem(sim, kind, cell) == "":
			var built := Construction.add_building(sim, kind, cell, 0)
			built.delivered = int(built.def()["timber"])
			Construction.finish(sim, built)
			return built
	return null
