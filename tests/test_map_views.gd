extends "res://tests/test_case.gd"
## What the map draws in Survival for the building that is chosen or being placed.

const B := preload("res://scripts/sim/balance.gd")
const Building := preload("res://scripts/sim/building.gd")
const Ranks := preload("res://scripts/sim/ranks.gd")
const Settler := preload("res://scripts/sim/settler.gd")
const GrumblesView := preload("res://scripts/view/map/grumbles_view.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Construction := preload("res://scripts/sim/construction.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Effectiveness := preload("res://scripts/sim/effectiveness.gd")
const Hud := preload("res://scripts/view/hud.gd")
const JobRating := preload("res://scripts/sim/job_rating.gd")
const Main := preload("res://scripts/view/main.gd")
const NeedToggles := preload("res://scripts/view/need_toggles.gd")
const Nuisance := preload("res://scripts/sim/nuisance.gd")
const Outline := preload("res://scripts/view/map/outline.gd")
const Palette := preload("res://scripts/view/palette.gd")
const Place := preload("res://scripts/sim/place.gd")
const Water := preload("res://scripts/sim/water.gd")
const Widgets := preload("res://scripts/view/widgets.gd")
const WorldMap := preload("res://scripts/sim/world_map.gd")

const REACH: Array[String] = [Defs.COOK_FIRE, Defs.BUNKHOUSE, Defs.SAIL_CHURCH, Defs.WELL, Defs.SMOKEHOUSE, Defs.PUBLIC_HOUSE, Defs.HOG_PEN]


## A white picture has to stand out on every color that a sign can have.
func test_signs_can_be_read() -> void:
	for ground: Color in [Palette.GOOD_SIGN, Palette.POOR_SIGN, Palette.BAD_SIGN, Palette.MISSING_SIGN, Palette.NEWS_SIGN]:
		var contrast := (Palette.ON_SIGN.srgb_to_linear().get_luminance() + 0.05) / (ground.srgb_to_linear().get_luminance() + 0.05)
		check(contrast >= 3.0, "white on %s is only %.1f times as bright" % [ground, contrast])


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
	for kind: String in [Defs.COOK_FIRE]:
		main._selected = sim.buildings.filter(func(each: Building) -> bool: return each.kind == kind)[0].id
		await process_frame
		await process_frame
		check(not main._helped.is_empty() and main._map.arcs.visible, "no arrows from a %s" % kind)
	# A store with next to no rats yet says whom they will bother, with one picture where its arrows begin.
	sim.rats_from = maxi(sim.rats_from, 0)
	var store := _put(sim, Defs.STOREHOUSE)
	var home := _put(sim, Defs.BUNKHOUSE, store.cell)
	for each: Building in [store, home]:
		main._selected = each.id
		main._effects_for = []
		await process_frame
		await process_frame
		var other := home if each == store else store
		if Nuisance.harmed_by(sim, store.kind, store.rect()).has(home):
			check(main._harmed.has(other.id) or main._harmed_by.has(other.id), "no red arrow between a store and a bunkhouse, with the %s chosen" % each.kind)
			check(main._map.arcs._pictures.any(func(picture: Sprite3D) -> bool: return picture.visible), "nothing says what the arrows are for")
		else:
			check(false, "the store and the bunkhouse are too far apart to test")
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
	_look_at_roads(main)
	_look_at_colors(main)
	main.queue_free()


## A spot that is only good once a planned road is laid says so.
func _look_at_roads(main: Main) -> void:
	var sim := main.sim
	var fire: Building = sim.buildings.filter(func(each: Building) -> bool: return each.kind == Defs.COOK_FIRE)[0]
	var plan := Building.new()
	plan.kind = Defs.LUMBER_CAMP
	plan.cell = fire.cell + Vector2i(20, 0)
	check(not main._is_for_a_road(plan), "it needs a road that nobody has planned")
	var cells: Array[Vector2i] = []
	for x in range(fire.cell.x - 1, plan.cell.x + 6):
		cells.append(Vector2i(x, fire.rect().end.y))
	sim.map.plan_road(cells)
	plan.cell.y = fire.rect().end.y + 1
	check(main._is_for_a_road(plan), "nothing says that it needs the planned road")
	for cell in cells:
		sim.map.lay_road(cell)
	check(not main._is_for_a_road(plan), "it still needs a road that is there")
	for cell in cells:
		sim.map.drop_road(cell)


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
	main._show_effects(fire.cell + sim.map.inland() * 3)
	check(main._map.bands._bands[JobRating.Part.FOOD]["torn"] < 0.0, "a band doesn't catch again")
	main.set_tool(Hud.Tool.BUILD, Defs.COOK_FIRE)
	main._show_effects(fire.cell + sim.map.inland() * 3)
	check(not main._map.bands.visible, "a cook fire has bands")
	main.set_tool(Hud.Tool.LOOK)
	main._selected = _put(sim, Defs.LUMBER_CAMP).id
	main._show_effects(Vector2i.ZERO)
	check_eq(main._map.bands._bands.size(), 3, "how many bands a work site that is chosen has")
	sim.buildings.assign(sim.buildings.filter(func(each: Building) -> bool: return each.kind != Defs.SAIL_CHURCH))
	sim.revision += 1
	main._show_effects(Vector2i.ZERO)
	check(main._map.bands._bands[JobRating.Part.FAITH]["torn"] >= 0.0, "a church that isn't there has no snapped band")
	# With none of the three anywhere, all of them can still be told apart.
	sim.buildings.assign(sim.buildings.filter(func(each: Building) -> bool: return JobRating.part_of(each.kind) < 0))
	sim.revision += 1
	main._show_effects(Vector2i.ZERO)
	var angles := main._map.bands._bands.values().map(func(band: Dictionary) -> float: return band["angle"])
	check_eq(angles.size(), 3, "how many bands there are with none of the three")
	for i in angles.size():
		for j in i:
			check(absf(angle_difference(angles[i], angles[j])) > 0.5, "two bands cover each other: %s" % [angles])
	sim.buildings.append(fire)
	main._selected = fire.id
	main._show_effects(Vector2i.ZERO)
	check(not main._map.bands.visible, "a cook fire that is chosen has bands")
	main.set_process(true)


## A place is only yellow for what is wrong with the ground or what stands there: not for rats, nor for foul water, which a well mends.
func _look_at_colors(main: Main) -> void:
	var sim := main.sim
	var store := _put(sim, Defs.STOREHOUSE)
	sim.rats_from = maxi(sim.rats_from, 0)
	for each in sim.buildings:
		each.dismantling = each.kind in [Defs.WELL, Defs.HOG_PEN, Defs.SMOKEHOUSE]
	var plan := Building.new()
	plan.kind = Defs.BUNKHOUSE
	plan.cell = store.cell + Vector2i(store.rect().size.x + 1, 0)
	check(Widgets.too_close(sim, plan) == "" and Widgets.nearby(sim, plan) != "" and Nuisance.at(sim, plan, true).has(Nuisance.Kind.RATS), "there are no rats by the store")
	check_eq(main._color_for(plan), Outline.GOOD, "a bunkhouse on dry ground, with rats")
	plan.boggy = true
	check_eq(main._color_for(plan), Outline.POOR, "a bunkhouse on marsh")
	plan.boggy = false
	plan.kind = Defs.STOREHOUSE
	plan.cell = _put(sim, Defs.BUNKHOUSE).cell + Vector2i(0, 5)
	check(not Nuisance.harmed_by(sim, plan.kind, plan.rect()).is_empty() and Widgets.nearby(sim, plan) != "", "its rats would get into nothing")
	check_eq(main._color_for(plan), Outline.GOOD, "a store on dry ground whose rats would harm others")
	plan.kind = Defs.BUNKHOUSE
	plan.boggy = true
	plan.kind = Defs.COOK_FIRE
	check_eq(main._color_for(plan), Outline.POOR, "a cook fire on marsh")
	plan.boggy = false
	sim.tick_count = 75 * B.TICKS_PER_DAY  # The end of July.
	for far in range(2, 20):  # By the shore, where the water is salt, and with food near enough.
		plan.cell = sim.map.landing + sim.map.inland() * far
		var source := Water.water_for(sim, plan)
		if not source.is_empty() and source["water"] >= B.Water.FOUL:
			break
	var reasons := Effectiveness.of_spot(sim, plan)
	check(reasons.any(func(each: Dictionary) -> bool: return each["why"] == Effectiveness.Why.FOUL_WATER), "the water is good")
	check_eq(main._color_for(plan), Outline.GOOD, "a cook fire with foul water")


## Close by some cell, or else anywhere inland.
func _put(sim: Colony, kind: String, by := -Vector2i.ONE) -> Building:
	var round_it := Rect2i(sim.map.landing + sim.map.inland() * 14, Vector2i.ONE).grow(16) if by == -Vector2i.ONE else Rect2i(by, Vector2i.ONE).grow(7)
	for cell in WorldMap.cells_in(round_it):
		if Construction.placement_problem(sim, kind, cell) == "":
			var built := Construction.add_building(sim, kind, cell, 0)
			built.delivered = int(built.def()["timber"])
			Construction.finish(sim, built)
			return built
	return null


## The pictures round the small map choose what the big one shows, and the numbers on them go to the places with none.
func test_buttons_round_the_small_map() -> void:
	var main: Main = load("res://scenes/main.tscn").instantiate()
	main.place = Place.survival(1)
	main.place.picks_work = true
	root.add_child(main)
	for i in 3:
		await process_frame
	var needs := main._hud.needs
	var small := main._hud.overview
	check(needs.is_visible_in_tree(), "there are no buttons round the map")
	check(root.get_visible_rect().encloses(small.get_global_rect()), "the small map runs off the screen")
	for view: int in needs.buttons:
		check(small.get_global_rect().encloses(needs.buttons[view].get_global_rect()), "%s isn't on the map" % needs.NAMES[view])
		needs.buttons[view].button_pressed = true
		needs.buttons[view].pressed.emit()
		check_eq(main._view, view, "what the map shows")
	needs.buttons[main._view].button_pressed = false
	needs.buttons[main._view].pressed.emit()
	check_eq(main._view, NeedToggles.NONE, "after a second click")
	needs.show_state(NeedToggles.NONE, {JobRating.Part.FOOD: 2} as Dictionary[int, int])
	check(needs.gaps[JobRating.Part.FOOD].visible and needs.gaps[JobRating.Part.FOOD].text == "2" and not needs.gaps[JobRating.Part.BED].visible, "the numbers are wrong")
	check_eq(main._hud._rank.text, "Camp", "the rank at the top")
	# A click on it says what the next takes, and stops the game until it is closed.
	var at: Vector2 = main._hud._rank_plate.get_global_rect().get_center()
	for is_down: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = is_down
		event.position = at
		event.global_position = at
		root.push_input(event, true)
		await process_frame
	check(main._hud.rank.visible and main._hud.rank._goals.get_child_count() == Ranks.goals(main.sim).size(), "nothing says what the next rank takes")
	main._hud.rank.done.pressed.emit()
	check(not main._hud.rank.visible and not main._map.eye.locked, "it can't be closed")
	# Whoever has something to complain of may have a cloud, but not while something is being placed.
	var one: Settler = main.sim.settlers[0]
	one.site = 0
	one.hunger = B.HUNGRY_AT
	check(GrumblesView.has_a_complaint(main.sim, one), "nobody minds being hungry")
	var grumbles: GrumblesView = main._map.grumbles
	grumbles.show_over(one.id)
	grumbles.show_state(main.sim, main._map.eye, main._map.people, 0.1, true, false)
	check(grumbles.shown.is_empty(), "there are clouds while something is being placed")
	main.queue_free()
	for i in 2:
		await process_frame
