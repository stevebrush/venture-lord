extends "res://tests/test_case.gd"
## Plays the real game through mouse and keyboard events, as a player would.

const Pace := preload("res://scripts/view/pace.gd")
const B := preload("res://scripts/sim/balance.gd")
const Building := preload("res://scripts/sim/building.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Construction := preload("res://scripts/sim/construction.gd")
const Crews := preload("res://scripts/sim/crews.gd")
const Crop := preload("res://scripts/sim/crop.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Exploring := preload("res://scripts/sim/exploring.gd")
const Farming := preload("res://scripts/sim/farming.gd")
const Fire := preload("res://scripts/sim/fire.gd")
const Fishing := preload("res://scripts/sim/fishing.gd")
const Food := preload("res://scripts/sim/food.gd")
const Hauling := preload("res://scripts/sim/hauling.gd")
const Hud := preload("res://scripts/view/hud.gd")
const Main := preload("res://scripts/view/main.gd")
const Neighbors := preload("res://scripts/sim/neighbors.gd")
const Orders := preload("res://scripts/sim/orders.gd")
const Outline := preload("res://scripts/view/map/outline.gd")
const Place := preload("res://scripts/sim/place.gd")
const Research := preload("res://scripts/sim/research.gd")
const Saves := preload("res://scripts/view/saves.gd")
const Settler := preload("res://scripts/sim/settler.gd")
const Sight := preload("res://scripts/sim/sight.gd")
const Tools := preload("res://scripts/sim/tools.gd")
const Ticker := preload("res://scripts/view/ticker.gd")
const Trading := preload("res://scripts/sim/trading.gd")
const Ship := preload("res://scripts/sim/ship.gd")
const Sailors := preload("res://scripts/sim/sailors.gd")
const Warnings := preload("res://scripts/sim/warnings.gd")
const Widgets := preload("res://scripts/view/widgets.gd")
const Woodcutting := preload("res://scripts/sim/woodcutting.gd")
const WorldMap := preload("res://scripts/sim/world_map.gd")

var _main: Main


## The advisers only stop the game in the test of that.
func _init() -> void:
	Main.is_quiet = true


## Lets a test build whatever it likes, with plenty to pay for it.
func _stock_up(sim: Colony) -> void:
	sim.apply_command({"type": "dev_reveal"})
	sim.apply_command({"type": "dev_unlock", "on": true})
	sim.apply_command({"type": "dev_stock", "good": B.Good.TIMBER, "count": 200})


func test_playing_with_mouse_and_keyboard() -> void:
	for map_seed in 4:
		await _play(map_seed)


func test_an_adviser_stops_the_game() -> void:
	_main = load("res://scenes/main.tscn").instantiate()
	_main.map_seed = 1
	root.add_child(_main)
	await _frames(3)
	_hold_still()
	Main.is_quiet = false
	var sim := _main.sim
	var window := _main._hud.warning
	sim.barrels_gone_bad = B.WARN_ROT  # Which is only on the Advice page, as there is nothing new to do about it.
	sim.tick_count = (B.ADVISERS_FROM - 1) * B.TICKS_PER_DAY
	_main.skip_days(1)
	await _frames(2)
	check(not window.visible and sim.warnings.any(func(given: Dictionary) -> bool: return given["kind"] == Warnings.Kind.ROT), "the game stops for the rot")
	for settler in sim.settlers:
		settler.morale = 40
	_main.skip_days(4)
	await _frames(2)
	check(window.visible, "nobody spoke up about the men's spirits")
	check(window._words.text.contains("old sail"), "he says '%s'" % window._words.text)
	check(window.building.visible and window.building._picture.texture != null, "it doesn't show what can be built now")
	check(window._portrait.texture != null, "there is no likeness of him")
	check(root.get_visible_rect().encloses(window.panel.get_global_rect()), "it runs off the screen")
	_main.set_speed(3)
	var ticks := sim.tick_count
	await _frames(30)
	check_eq(sim.tick_count, ticks, "the clock while he speaks")
	await _click(_button("Okay"))
	check(not window.visible, "it stayed open")
	await _frames(30)
	check(sim.tick_count > ticks, "the clock didn't go on")
	_main.set_speed(0)
	await _click(_button("Desk"))
	await _click(_button("Advice"))
	await _frames(2)
	var kept := _main._hud.desk._advisers
	check(kept[0]["row"].is_visible_in_tree() and kept[0]["face"].texture != null, "nobody is shown beside the advice")
	check(kept[0]["dot"].visible, "no dot by advice that is new")
	await _click(_button("Orders"))
	await _click(_button("Advice"))
	await _frames(2)
	check(not kept[0]["dot"].visible, "the dot stays by advice that has been read")
	check(root.get_visible_rect().encloses(_main._hud.desk.get_global_rect()), "the desk runs off the screen")
	Main.is_quiet = true
	_main.queue_free()
	await _frames(2)


## The coast has to wait for the shallop, and only one party can have it.
func test_going_in_the_shallop() -> void:
	_main = load("res://scenes/main.tscn").instantiate()
	_main.map_seed = 1
	root.add_child(_main)
	await _frames(3)
	_hold_still()
	var sim := _main.sim
	var explore := _main._hud.explore
	var west := explore._quests[1]
	check(not _main._map.boats.shallop.visible, "the shallop is there before it is put together")
	await _click(_button("Explore"))
	var river := explore._quests[3]
	check(river["row"].visible and not river["send"].visible and river["state"].text.contains("Find its mouth"), "of a river nobody has seen it says '%s'" % river["state"].text)
	check(west["send"].disabled and west["state"].text.contains("put together"), "on the first day it says '%s'" % west["state"].text)
	await _key(KEY_X)
	_main.skip_days(2)
	await _frames(3)
	check(_main._map.boats.shallop.visible, "nobody can see the shallop")
	await _click(_button("Explore"))
	check(not west["send"].disabled and not west["state"].visible, "they still can't go: '%s'" % west["state"].text)
	await _click(_middle(west["send"]))
	await _frames(2)
	check(sim.parties[0].by_boat, "they walked")
	check(explore.visible and west["show"].visible and west["state"].text.contains("gathering"), "the card says '%s'" % west["state"].text)
	var east := explore._quests[2]
	check(east["send"].disabled and east["state"].text.contains("out with another party"), "for the next party it says '%s'" % east["state"].text)
	check(east["terms"].modulate.a < 0.6 and explore._quests[0]["terms"].modulate.a == 1.0, "what is greyed out while the shallop is away")
	check(not explore._quests[0]["send"].disabled, "nobody can go to the smoke on foot")
	_main.skip_days(1)
	await _frames(3)
	var one := sim.settler_by_id(sim.parties[0].members[5])
	check(_main._map.people.place_of(one).distance_to(one.pos) < 1.5, "he isn't sitting in it")
	check(west["state"].text.contains("back in about"), "the card says '%s'" % west["state"].text)
	_main.queue_free()
	await _frames(2)


## An outpost: placed like anything else, and emptied into a storehouse.
func test_only_one_window_is_open() -> void:
	_main = load("res://scenes/main.tscn").instantiate()
	_main.map_seed = 1
	root.add_child(_main)
	await _frames(3)
	_hold_still()
	var hud := _main._hud
	_main.sim.apply_command({"type": "dev_unlock", "on": true})
	var windows: Array[Control] = [hud.build, hud.people, hud.stores, hud.explore, hud.desk, hud.window]
	var open := func() -> int: return windows.filter(func(each: Control) -> bool: return each.visible).size()
	var openers: Array[Callable] = [
		_main.toggle_build, _main.toggle_people, _main.toggle_stores, _main.toggle_explore, _main.toggle_desk,
		_main.open_building.bind(_main.sim.buildings[0].id),
	]
	_main.open_building(0)
	for first in openers.size():
		for second in openers.size():
			if first == second:
				continue
			for each: Callable in [openers[first], openers[second]]:
				if not windows[openers.find(each)].visible:
					each.call()
				await _frames(1)
				check(windows[openers.find(each)].visible and open.call() == 1, "%d windows are open, %d after %d" % [open.call(), second, first])
	_main.queue_free()
	await _frames(2)


func test_an_outpost() -> void:
	_main = load("res://scenes/main.tscn").instantiate()
	_main.map_seed = 1
	root.add_child(_main)
	await _frames(3)
	_hold_still()
	var sim := _main.sim
	await _pick(Defs.OUTPOST)
	check(_main._hud._hint.text.contains("Click where"), "the hint says '%s'" % _main._hud._hint.text)
	var spot := Vector2i(-1, -1)
	for cell in WorldMap.cells_in(Rect2i(sim.map.landing, Vector2i.ONE).grow(24)):
		if spot.x < 0 and Construction.placement_problem(sim, Defs.OUTPOST, cell) == "":
			spot = cell
	_look(spot)
	await _frames(2)
	await _move(_on_screen(spot + Vector2i(1, 1)))
	check(_main._map.reach.visible, "no ring shows what they would see")
	await _click(_on_screen(spot + Vector2i(1, 1)))
	var post: Building = sim.buildings.back()
	check_eq([post.kind, post.cell], [Defs.OUTPOST, spot], "what was started")
	check_eq(_count("food"), B.START_FOOD, "food in the top bar")
	sim.apply_command({"type": "dev_finish", "id": post.id})
	_main.open_building(post.id)
	await _frames(2)
	check(root.get_visible_rect().encloses(_main._hud.window.get_global_rect()), "its window runs off the screen")
	# What is there can go to a storehouse.
	check(not _shows_button("Move to storehouse"), "it can be moved with no storehouse to go to")
	sim.apply_command({"type": "dev_stock", "good": B.Good.TIMBER, "count": 100})
	sim.apply_command({"type": "dev_reveal"})
	for cell in WorldMap.cells_in(Rect2i(post.cell, Vector2i.ONE).grow(12)):
		if sim.buildings.back() == post and Construction.placement_problem(sim, Defs.STOREHOUSE, cell) == "":
			sim.apply_command({
				"type": "place_building", "kind": Defs.STOREHOUSE, "cell": cell,
				"workers": Crews.suggest_workers(sim, Construction.plan_building(sim, Defs.STOREHOUSE, cell)),
				"trees": Array([], TYPE_VECTOR2I, "", null),
			})
	check_eq(sim.buildings.back().kind, Defs.STOREHOUSE, "what was built beside it")
	sim.apply_command({"type": "dev_finish", "id": sim.buildings.back().id})
	await _frames(2)
	check(not _shows_button("Move everything out"), "it has two buttons for the same thing")
	await _click(_button("Move to storehouse"))
	await _frames(2)
	check(not _main._hud.window.is_choosing_workers(), "it asks who should go")
	check(sim.workers_at(post.id).size() > 0 and sim.idle_count() == 0, "%d people were left idle" % sim.idle_count())
	check(not post.emptying, "it is out of use")
	_main.queue_free()
	await _frames(2)


func test_the_dev_panel_and_the_rain() -> void:
	_main = load("res://scenes/main.tscn").instantiate()
	_main.map_seed = 1
	root.add_child(_main)
	await _frames(3)
	_hold_still()
	var sim := _main.sim
	var panel := _main._hud.dev
	check(not panel.visible, "the dev panel is open from the start")
	await _key(KEY_BACKSLASH)
	check(panel.visible, "the key didn't open the dev panel")
	await _click(_button("Dev"))
	check(not panel.visible, "the button didn't close the dev panel")
	await _click(_button("Dev"))

	# Stores go up and down.
	await _press_dev("+10")
	check_eq(Construction.lumber_to_spare(sim), B.START_LUMBER + 10, "lumber after adding some")
	await _press_dev("+50")
	await _press_dev("+5")
	check_eq(sim.total_stored(B.Good.FOOD), B.START_FOOD + 50, "food after adding some")
	check_eq(Tools.total(sim, B.Good.AXE), B.START_AXES + 5, "axes after adding some")
	await _press_dev("−50")
	check_eq(sim.total_stored(B.Good.FOOD), B.START_FOOD, "food after taking it away")

	# Finish a camp, then start a storehouse and rain on it.
	_look(sim.map.landing - Vector2i(12, 0))
	await _frames(2)
	var kinds := {Defs.LUMBER_CAMP: "Lumber camp", Defs.STOREHOUSE: "Storehouse"}
	for kind: String in kinds:
		panel.hide()
		await _build(kind)
		if kind == Defs.LUMBER_CAMP:
			_main.command({"type": "mark_trees", "camp": _main._selected, "rect": Rect2i(sim.map.landing - Vector2i(18, 8), Vector2i(12, 12)), "marked": true})
			_main.put_tool_away()
		panel.show()
		await _frames(2)
		if kind == Defs.LUMBER_CAMP:
			await _press_dev("This building")
			check(sim.buildings.back().done, "the camp isn't finished")
			check(_button_named("This building").disabled, "it can't be finished twice")
			for i in 3:
				await _press_dev("+10")
			check_eq(Construction.lumber_to_spare(sim), B.START_LUMBER + 40, "lumber after starting a camp and adding some")
	var store: Building = sim.buildings.back()
	await _press_dev("Always rain")  # Or it would be finished by then.
	await _press_dev("10 days")
	check_eq(sim.day(), 10, "days after skipping ten")
	await _press_dev("Always dry")
	for i in 15:  # There may be trees to clear first.
		if store.work < B.TICKS_PER_DAY:
			await _press_dev("1 day")
	check(store.work > 0 and not store.done, "it should be part built by now")
	await _press_dev("Rain in a day")
	check(_main._hud._date.text.contains("Rain coming"), "no warning in the top bar")
	await _press_dev("Always rain")
	check(_main._hud._date.text.contains("Raining"), "the top bar doesn't say it's raining")
	check(_main._hud.window._status.text.contains("rain"), "the window doesn't say why work is slow")
	await create_timer(1.5).timeout
	check(_main._weather._wet > 0.9, "no rain is drawn")
	var before := store.work
	await _press_dev("1 day")
	check(store.work > before and not store.done, "%d work done in the rain, from %d" % [store.work, before])
	# How long a day lasts can be tried out.
	var usual := Pace.ticks_per_second()
	panel._day_slider.value = B.SECONDS_PER_DAY * 2
	check(is_equal_approx(Pace.ticks_per_second(), usual / 2), "a day twice as long goes by at %.1f ticks a second" % Pace.ticks_per_second())
	await _press_dev("Reset")
	check_eq(Pace.seconds_per_day, B.SECONDS_PER_DAY, "the length of a day once it is reset")
	panel._work_slider.value = 200
	await _frames(2)
	check_eq([sim.work_speed, panel._work_text.text], [200, "200%"], "how fast people work")
	await _press_dev("Usual")
	check_eq([sim.work_speed, Pace.work_speed], [100, 100], "how fast people work once it is reset")

	await _press_dev("Natural")
	check(_button_named("Natural").button_pressed, "the panel should show the weather is natural")
	await _press_dev("Always dry")
	await create_timer(1.5).timeout
	check(not _main._weather._rain.visible, "rain is still drawn after it stopped")
	await _press_dev("Every site")
	check(store.done, "the storehouse isn't finished")

	# The longest the top bar ever has to be must still fit.
	_main.sim.tick_count = 139 * B.TICKS_PER_DAY
	sim.buildings[0].add(B.Good.FOOD, 1500)
	sim.buildings[1].add(B.Good.TIMBER, 800)
	Hauling.add_pile(sim, sim.map.landing - Vector2i(3, 0), B.Good.TIMBER, 150)
	sim.apply_command({"type": "dev_bring_rain"})
	await _frames(3)
	var bar := _main._hud._stores.get_global_rect()
	check(bar.end.x <= root.get_visible_rect().end.x, "the top bar runs off the screen")
	_main.queue_free()
	await _frames(2)


## What the Build window doesn't show at the landing.
const LATER: Array[String] = [
	Defs.SAIL_CHURCH, Defs.MEETING_HOUSE, Defs.CLAPBOARD_YARD,
	Defs.HUT, Defs.HOMESTEAD, Defs.WORKSHOP, Defs.PUBLIC_HOUSE, Defs.SICK_TENT, Defs.SICK_HOUSE, Defs.TAR_KILN, Defs.NINE_PINS,  # Only where people have needs.
	Defs.FIELD, Defs.GRAVEYARD, Defs.WELL, Defs.KITCHEN, Defs.SMOKEHOUSE, Defs.HOUSE, Defs.CHAPEL, Defs.WATCH_HOUSE, Defs.COOPERAGE,
	Defs.DIGGINGS, Defs.HOG_PEN, Defs.PALISADE, Defs.WATER_HOUSE, Defs.WATCHTOWER,
]


## The kinds that show on a tab, from left to right.
func _tiles_on(tab: int) -> Array[String]:
	var build := _main._hud.build
	await _click(_middle(build.tabs[tab]))
	await _frames(2)
	var shown: Array[String] = []
	shown.assign(build.tiles.keys().filter(func(each: String) -> bool: return build.tiles[each]["button"].visible))
	shown.sort_custom(func(a: String, b: String) -> bool: return build.tiles[a]["button"].global_position.x < build.tiles[b]["button"].global_position.x)
	return shown


## An adviser suggests something, and only then does it show, after what can be built. The
## player asks the engineer for it, and it takes its place when he is done.
func test_building_what_an_adviser_suggests() -> void:
	_main = load("res://scenes/main.tscn").instantiate()
	_main.map_seed = 1
	root.add_child(_main)
	await _frames(3)
	_hold_still()
	var sim := _main.sim
	var hud := _main._hud
	var build := hud.build
	var tabs := build.TAB_OF
	await _click(_button("Build"))
	var plain: Array[String] = [Defs.COOK_FIRE, Defs.FISHING_STAGE, Defs.HUNTING_CAMP]
	check_eq(await _tiles_on(tabs[Defs.WELL]), plain, "food at the landing")
	check(not build.tiles[Defs.CHAPEL]["button"].visible and build.tabs[tabs[Defs.BUNKHOUSE]].visible, "what there is to live in at the landing")
	check(not build.engineer.is_visible_in_tree() and not hud._build_dot.visible, "the engineer is there with nothing to do")
	await _key(KEY_ESCAPE)

	sim.warnings.append({"kind": Warnings.Kind.WATER, "day": 0, "had_store": 0, "kept_bad": 1, "sick_of": 0, "building": Defs.WELL})
	Main.is_quiet = false
	_main._stop_for_player()
	Main.is_quiet = true
	await _frames(2)
	check(hud.warning.visible and hud.warning.go_button.visible, "nobody stops the game to suggest it")
	await _click(_middle(hud.warning.go_button))
	await _frames(2)
	check(not hud.warning.visible and build.visible and build.chosen == Defs.WELL, "the button doesn't go to the well")
	check(build.engineer.is_visible_in_tree() and hud._build_dot.visible, "nothing says that the engineer is waiting")
	check_eq(await _tiles_on(tabs[Defs.WELL]), plain + ([Defs.WELL] as Array[String]), "food once a well is suggested")
	await _describe(Defs.WELL)
	check_eq([build.build_button.text, build.build_button.disabled], ["Ask the engineer", false], "the button")
	await _click(_middle(build.build_button))
	await _frames(2)
	check(build.visible and sim.studying == Defs.WELL and build.build_button.disabled, "the engineer wasn't asked")
	check(build.engineer.text.contains("a well") and not hud._build_dot.visible, "of the engineer it says '%s'" % build.engineer.text)
	sim.studied[Defs.WELL] = int(Defs.DEFS[Defs.WELL]["study"])
	check_eq(await _tiles_on(tabs[Defs.WELL]), [Defs.COOK_FIRE, Defs.FISHING_STAGE, Defs.HUNTING_CAMP, Defs.WELL], "food once a well can be dug, with the newest last")
	_main.queue_free()
	await _frames(2)


## What can be done about the sows and the sailors' trade is chosen where the game stops for them,
## and the trade can be thought better of at the desk.
func test_choosing_what_an_adviser_offers() -> void:
	_main = load("res://scenes/main.tscn").instantiate()
	_main.place = Place.jamestown()
	root.add_child(_main)
	await _frames(3)
	_hold_still()
	var sim := _main.sim
	var hud := _main._hud
	_main._close_windows()
	sim.apply_command({"type": "dev_unlock", "on": true})
	var stop := func(order: Dictionary) -> void:
		check_eq(sim.apply_command(order), "", "what brings it up")
		Main.is_quiet = false
		_main._stop_for_player()
		Main.is_quiet = true
	stop.call({"type": "dev_hogs", "count": 3})
	await _frames(2)
	check(hud.warning.visible and hud.warning.go_button.visible and not hud.warning.send_button.visible, "what can be done about the sows")
	await _click(_middle(hud.warning.eat_button))
	await _frames(2)
	check(not hud.warning.visible and sim.hogs == 0, "the sows aren't eaten")

	sim.ship.landings.append({"day": 0, "met": [], "missed": [], "food": 0, "axes": 0, "hooks": 0, "muskets": 0, "copper": 0, "people": 0, "wives": 0, "bonus": 0})
	_main._ships_met = 1
	sim.ship.at = Ship.At.HERE
	sim.ship.ticks_left = 5 * B.TICKS_PER_DAY
	sim.ship.trades = true
	sim.ship.sails_by = 60
	stop.call({"type": "dev_sailors"})
	await _frames(2)
	check(hud.warning.visible and hud.warning.forbid_button.disabled and not hud.warning.eat_button.visible, "it can be forbidden with no watch")
	await _click(_middle(hud.warning._done))
	await _frames(2)
	check(not hud.warning.visible and Sailors.keep_her(sim) and not sim.ship.forbids_trade, "letting it be changes something")
	await _click(_button("Desk"))
	await _frames(2)
	check(not hud.desk.load_button.visible, "there is a button to load her")
	await _click(_button("Send her home"))
	await _frames(2)
	check(sim.ship.was_hurried and not hud.desk.send_button.visible, "she isn't sent home")
	_main.queue_free()
	await _frames(2)


func test_building_unlocks_a_step_at_a_time() -> void:
	_main = load("res://scenes/main.tscn").instantiate()
	_main.map_seed = 1
	root.add_child(_main)
	await _frames(3)
	_hold_still()
	var sim := _main.sim
	sim.apply_command({"type": "dev_reveal"})
	var build := _main._hud.build
	await _click(_button("Build"))
	for tab: int in [build.Tab.LIVING, build.Tab.FOOD, build.Tab.WORK]:
		await _click(_middle(build.tabs[tab]))
		await _frames(2)
		check_eq(build.TAB_OF[build.chosen], tab, "what is described on tab %d" % tab)
		for kind: String in build.tiles:
			if kind in LATER:
				check(not build.tiles[kind]["button"].visible, "a %s shows at the landing" % kind)
			else:
				check_eq(build.tiles[kind]["button"].visible, build.TAB_OF[kind] == tab, "whether a %s shows on tab %d" % [kind, tab])
		check(root.get_visible_rect().encloses(build.get_global_rect()), "tab %d runs off the screen" % tab)
	check_eq([_count("lumber"), _count("food"), _count("idle")], [B.START_LUMBER, B.START_FOOD, 100], "the top bar")
	check(_main._hud._counts["food"].get_parent().tooltip_text.contains("days"), "nothing says how long the food would last")

	# Choosing one says what it takes. The button only works for what can be started.
	var wide := build.size.x
	for kind: String in build.tiles:
		if kind in LATER:
			continue
		await _describe(kind)
		check_eq(build._name.text, Defs.DEFS[kind]["name"], "what is described")
		check(not build.build_button.disabled, "a %s is locked at the start: '%s'" % [kind, build.problem.text])
		check_eq(build.size.x, wide, "how wide the window is for a %s" % kind)
		check_eq(build.size.y, build.get_combined_minimum_size().y, "how tall it is, against what is in it")
	await _key(KEY_ESCAPE)

	# There are more than fit, and the wheel scrolls to them. The button is always in reach.
	await _click(_button("Build"))
	sim.apply_command({"type": "dev_unlock", "on": true})
	await _describe(Defs.COOK_FIRE)
	check_eq(build._strip.scroll_horizontal, 0, "how far it is scrolled for the first")
	for i in 20:
		await _wheel(_middle(build._strip), MOUSE_BUTTON_WHEEL_DOWN)
	check(build._strip.scroll_horizontal > 100, "the wheel doesn't scroll it")
	await _describe(Defs.FIELD)
	check_eq(build.size.x, wide, "how wide the window is with every building in it")
	check(root.get_visible_rect().encloses(build.build_button.get_global_rect()), "the Build button is off the screen")
	sim.apply_command({"type": "dev_unlock", "on": false})
	await _key(KEY_ESCAPE)

	# Two clicks on a picture do what the button does.
	await _click(_button("Build"))
	await _describe(Defs.STOREHOUSE)
	await _click(_middle(build.tiles[Defs.LUMBER_CAMP]["button"]))
	await _frames(30)  # Long enough not to be a double click.
	var built := sim.buildings.size()
	var tile := _middle(build.tiles[Defs.STOREHOUSE]["button"])
	await _click(tile)
	check(build.visible, "one click closes it")
	await _move(tile)
	_press(tile, true, true)
	await process_frame
	_press(tile, false)
	await _frames(3)
	check(not build.visible and _main._tool == Hud.Tool.BUILD and _main._kind == Defs.STOREHOUSE, "a second click doesn't build it")
	check_eq([sim.buildings.size(), _main._plan], [built, null], "what was put down by it")
	await _key(KEY_ESCAPE)

	# Opened again, it starts from the first tab.
	await _click(_button("Build"))
	await _describe(Defs.COOK_FIRE)
	_main.toggle_build()
	_main.toggle_build()
	await _frames(2)
	check_eq(build.tab, build.TABS.keys()[0], "the tab it opens at")
	check_eq(build.chosen, Defs.COOK_FIRE, "what is described when it opens")

	# A camp and a storehouse use up what the ship left.
	await _place_at(Defs.LUMBER_CAMP)
	_main.command({"type": "mark_trees", "camp": _main._selected, "rect": Rect2i(sim.map.landing - Vector2i(18, 8), Vector2i(12, 12)), "marked": true})
	await _frames(2)
	check_eq(_count("lumber"), B.START_LUMBER, "lumber after starting a camp")
	await _place_at(Defs.STOREHOUSE)
	await _click(_button("Build"))
	await _describe(Defs.STOREHOUSE)
	check_eq(build.problem.text, "", "what the window says, with the lumber it takes beside it")
	check(build.build_button.disabled, "a second storehouse can be started with no lumber")
	await _key(KEY_ESCAPE)
	sim.apply_command({"type": "dev_finish", "id": 0})
	sim.apply_command({"type": "dev_stock", "good": B.Good.TIMBER, "count": 50})

	# Only the fish near the landing place are known. Explorers find the rest.
	var shoals := _main._map.sea.shoals
	check(shoals.keys().all(func(spot: Vector2i) -> bool: return shoals[spot].visible == Fishing.knows_fish(sim, spot)), "fish are shown before they are found")
	check(shoals.values().any(func(each: Node3D) -> bool: return each.visible), "no fish known near the landing place")
	await _key(KEY_X)
	var explore := _main._hud.explore
	check(explore.visible, "the key didn't open the window")
	check(root.get_visible_rect().encloses(explore.get_global_rect()), "the window runs off the screen")

	# Each card says what the trip costs, and not what it brings. Nobody is at risk for now.
	var town := explore._quests[0]
	var north := explore._quests[1]
	check(not town.has("Gain") and not town["Risk"].visible and not north["Risk"].visible, "a card gives away more than the cost")
	check(north["Cost"].text.contains("12 people for about") and north["Cost"].text.contains("barrels of food"), "the coast costs '%s'" % north["Cost"].text)
	sim.apply_command({"type": "dev_boat"})
	await _frames(2)
	var stored := sim.total_food()
	var idle := sim.idle_count()
	var food: int = explore._trips[1]["food"]
	await _click(_middle(north["send"]))
	check_eq([idle - sim.idle_count(), stored - sim.total_food()], [12, food], "people and food it took")
	await _frames(2)
	check(not north["send"].is_visible_in_tree() and north["show"].is_visible_in_tree(), "they can be sent twice")
	await _click(_middle(north["show"]))
	check(_main._map.pointed_at >= 0, "the player isn't shown where they are")
	await _key(KEY_ESCAPE)
	_main.set_speed(0)
	_main.skip_days(2)
	await _frames(2)
	check_eq(sim.away_count(), 12, "people away")
	check(_main._map.signs.has("party 1"), "nothing shows where they are")
	_main.skip_days(30)
	await _frames(2)
	var report := _main._hud.report
	check(report.visible and report._text.text.contains("fish"), "the report says '%s'" % report._text.text)
	check(sim.day() < 25, "skipped past the report, to day %d" % sim.day())
	await _key(KEY_ESCAPE)
	await _click(_button("Build"))
	check(report.visible and not build.visible, "something worked behind the report")
	await _click(_button("Very good"))
	check(not report.visible and not _main._map.eye.locked, "the report stayed open")
	check(shoals.values().any(func(each: Node3D) -> bool: return each.visible), "the fish aren't shown")

	# The smoke takes another party.
	await _click(_button("Explore"))
	await _frames(2)
	check(north["title"].text.begins_with("Farther along the coast"), "the rest of the coast is '%s'" % north["title"].text)
	await _click(_middle(town["send"]))
	var looking := _main._map.eye.focus
	var zoom: float = _main._map.eye.size
	sim.apply_command({"type": "dev_return"})
	await _frames(3)
	var welcome := _main._hud.welcome
	check(welcome.visible and not report.visible, "nobody introduced the neighbors")
	check(welcome._title.text == "The Blackwater people" and sim.neighbors.regard == B.REGARD, "it says '%s'" % welcome._title.text)
	check(root.get_visible_rect().encloses(welcome.panel.get_global_rect()), "the welcome runs off the screen")
	await _wait_for(func() -> bool: return is_equal_approx(_main._map.eye.size, _main._map.eye.SIZES[_main.TOWN_ZOOM]))
	var town_at := _main._map.screen_at(Vector2(sim.map.town))
	check(town_at.x > 0 and town_at.x < welcome.panel.get_global_rect().position.x, "the town is at %s, and not beside the window" % town_at)
	await _key(KEY_ESCAPE)
	await _key(KEY_SPACE)
	check(welcome.visible, "a key closed the welcome")
	await _click(_button("Well met"))
	await _wait_for(func() -> bool: return is_equal_approx(_main._map.eye.size, zoom))
	check(not welcome.visible and _main._map.eye.focus.distance_to(looking) < 0.1, "it didn't go back to where the player was looking")
	check(report.visible and report._next.text.contains("come and trade"), "a report while paused: '%s'" % report._next.text)
	await _click(_button("Very good"))
	await _frames(2)
	check_eq(town["title"].text, "To trade with the Blackwater people", "what the smoke is called now")
	check(town["Cost"].text.contains("12 people"), "going back: '%s'" % town["Cost"].text)
	check(root.get_visible_rect().encloses(explore.get_global_rect()), "the window runs off the screen")
	await _key(KEY_ESCAPE)

	# Corn from the neighbors opens up fields.
	sim.apply_command({"type": "dev_finish", "id": 0})
	sim.apply_command({"type": "dev_visit"})
	_main.skip_days(20)
	await _frames(2)
	check_eq(Construction.waits_for(sim, Defs.FIELD), Defs.Unlock.SEED, "what fields wait for before any corn was bought")
	sim.neighbors.gifts.assign([3, 0, 1])  # A gift comes first.
	_main._hud.trade.open(sim)
	await _frames(2)
	check(not _main._hud.trade._bargain.visible and _shows_button("Accept"), "there are no gifts to choose from")
	await _click(_middle(_main._hud.trade._gifts.get_child(0).get_child(0)))
	await _frames(2)
	check(sim.learned == [3] and _main._hud.trade._bargain.visible, "the gift wasn't taken: %s" % [sim.learned])
	await _click(_middle(_main._hud.trade._seed_row["more"]))
	await _click(_button("Trade"))
	await _frames(2)
	await _click(_button("Build"))
	await _describe(Defs.FIELD)
	check(root.get_visible_rect().encloses(build.get_global_rect()), "the window runs off the screen")
	check(build.tiles[Defs.FIELD]["button"].visible and not build.build_button.disabled, "fields are still locked")
	check(root.get_visible_rect().encloses(_main._hud._tools.get_global_rect()), "the toolbar runs off the screen")
	check(build.needs.get_child_count() > 0, "nothing says what a field takes")
	check(_main._hud.news_text().contains("dig fields"), "the news is '%s'" % _main._hud.news_text())
	_main.queue_free()
	await _frames(2)


func test_outlines_show_where_food_would_spoil() -> void:
	_main = load("res://scenes/main.tscn").instantiate()
	_main.map_seed = 1
	root.add_child(_main)
	await _frames(3)
	_hold_still()
	var sim := _main.sim
	_stock_up(sim)
	var dry := Vector2i(-1, -1)
	var damp := Vector2i(-1, -1)
	for cell in WorldMap.cells_in(Rect2i(sim.map.landing - Vector2i(20, 20), Vector2i(20, 40))):
		if Construction.placement_problem(sim, Defs.STOREHOUSE, cell) == "":
			if Construction.plan_building(sim, Defs.STOREHOUSE, cell).is_damp_store():
				damp = cell
			else:
				dry = cell
	check(dry.x >= 0 and damp.x >= 0, "no spots to test with")
	for spot: Vector2i in [dry, damp]:
		var expected := Outline.POOR if spot == damp else Outline.GOOD
		_look(spot)
		await _frames(2)
		await _pick(Defs.STOREHOUSE)
		check_eq(_main._color_for(Construction.plan_building(sim, Defs.STOREHOUSE, spot)), expected, "outline while placing")
		_main._show_mouse(_on_screen(spot + Vector2i(1, 1)))
		check_eq(_main._map.cursor.color, expected, "outline under the mouse at %s" % spot)
		check(_main._map._ghost.visible, "nothing shows how it would look")
		# It is only marked out until the player says so, and nothing is spent.
		var before := [sim.buildings.size(), sim.idle_count(), Construction.lumber_to_spare(sim)]
		_main._place(Defs.STOREHOUSE, spot)
		await _frames(2)
		check(_main._map._pegs.visible and _main._map._ghost.visible, "the site isn't marked out")
		check_eq(_main._map.selection.color, expected, "the outline of what is marked out")
		check(_main._hud.window._drawback.text.begins_with("Marsh nearby" if spot == damp else "Dry ground"), "what is said of how food would keep: %s" % _main._hud.window._drawback.text)
		check_eq([sim.buildings.size(), sim.idle_count(), Construction.lumber_to_spare(sim)], before, "buildings, idle and lumber with a site marked out")
		await _click(_button("Move it"))
		check(_main._tool == Hud.Tool.BUILD and _main._kind == Defs.STOREHOUSE and not _main._map._pegs.visible, "it can't be put somewhere else")
		_main._place(Defs.STOREHOUSE, spot)
		await _frames(2)
		await _key(KEY_ESCAPE)
		check(_main._plan == null and not _main._hud.window.visible and not _main._map._pegs.visible, "it is still marked out")
		_main._place(Defs.STOREHOUSE, spot)
		await _frames(2)
		var team := _main._hud.window.crew.duplicate()
		await _click(_button("Choose workers"))
		await _click(_row(0))
		await _click(_button("Use %d people" % (team.size() - 1)))
		check_eq(_main._hud.window.crew.size(), team.size() - 1, "people chosen for it")
		await _click(_button("Build here"))
		check_eq(sim.workers_at(sim.buildings.back().id).size(), team.size() - 1, "people who started it")
		check(not _main._map._pegs.visible and not _main._map._ghost.visible, "the pegs are still there")
		_main.open_building(sim.buildings.back().id)
		await _frames(2)
		await _click(_button("Cancel construction"))
	_main.queue_free()
	await _frames(2)


func test_the_unknown_country() -> void:
	_main = load("res://scenes/main.tscn").instantiate()
	_main.map_seed = 1
	root.add_child(_main)
	await _frames(3)
	_hold_still()
	var sim := _main.sim
	var far := sim.map.landing - Vector2i(45, 0)
	_look(far)
	await _move(_on_screen(far))
	await _frames(2)
	check_eq(_main._describe(far, _on_screen(far)), "Nobody has been there yet", "what is said of it")
	await _pick(Defs.LUMBER_CAMP)
	await _click(_on_screen(far))
	check_eq(sim.buildings.size(), 1, "buildings after clicking where nobody has been")
	await _key(KEY_ESCAPE)
	var texture := _main._map.fog.explored
	check_eq(texture.get_width(), WorldMap.SIZE, "dots across the mist")
	await _click(_button("Dev"))
	await _press_dev("Show the whole map")
	check(sim.map.is_explored(far), "the button didn't show it")
	await _click(_button("Dev"))
	await _frames(2)
	check(_main._describe(far, _on_screen(far)) != "Nobody has been there yet", "it is still unknown")
	_main.queue_free()
	await _frames(2)


## He stops the game when he is done, and his button goes straight to the building.
func test_the_engineer_says_when_he_is_done() -> void:
	_main = load("res://scenes/main.tscn").instantiate()
	_main.map_seed = 1
	root.add_child(_main)
	await _frames(3)
	_hold_still()
	var sim := _main.sim
	var hud := _main._hud
	sim.warnings.append({"kind": Warnings.Kind.PLANS, "day": sim.day(), "building": Defs.CHAPEL})
	sim.studied[Defs.CHAPEL] = int(Defs.DEFS[Defs.CHAPEL]["study"])
	Main.is_quiet = false
	_main._stop_for_player()
	Main.is_quiet = true
	await _frames(2)
	check(hud.warning.visible and hud.warning.go_button.visible, "he doesn't stop the game")
	await _click(_middle(hud.warning.go_button))
	await _frames(2)
	check(not hud.warning.visible and hud.build.visible and not _main._map.eye.locked, "the button doesn't go to the Build window")
	check_eq(hud.build.chosen, Defs.CHAPEL, "what it shows")
	check(hud.build.build_button.text.begins_with("Build"), "the button says '%s'" % hud.build.build_button.text)
	_main.queue_free()
	await _frames(2)


## The engineer has worked out everything that he can.
func _know_everything(sim: Colony) -> void:
	for kind in Research.KINDS:
		sim.studied[kind] = int(Defs.DEFS[kind]["study"])


## News comes one thing at a time, in order, stays long enough to be read, and is kept on the desk.
func test_news_one_at_a_time() -> void:
	_main = load("res://scenes/main.tscn").instantiate()
	_main.map_seed = 1
	root.add_child(_main)
	await _frames(3)
	await _hold_still()
	var hud := _main._hud
	var sim := _main.sim
	var bar := hud.messages
	hud.skip_news(sim)
	bar.set_process(false)
	sim.tell({"kind": "ship_left"})
	sim.tell({"kind": "food_bad", "at": sim.buildings[0].title()}, sim.buildings[0])
	hud._show_news(sim)
	check(bar.visible and String(bar.now["text"]).contains("sailed") and bar.waiting.size() == 1, "the first is '%s'" % bar.now)
	check(not bar.button.visible, "there is something to show of a ship that has gone")
	for part: float in [bar.MOVES, bar.HURRIES * 0.9]:
		bar._process(part)
	check(String(bar.now["text"]).contains("sailed"), "it goes too soon")
	bar._process(bar.HURRIES * 0.2)
	bar._process(bar.MOVES)
	check(String(bar.now["text"]).contains("go bad") and bar.waiting.is_empty(), "the next is '%s'" % bar.now)
	check(bar.button.visible, "it can't be shown")
	bar._process(bar.MOVES)
	bar.is_held = true
	bar._process(bar.STAYS * 3.0)
	check(bar.visible, "it goes while a window covers the game")
	bar.is_held = false
	await _frames(2)
	await _click(_middle(bar.button))
	check_eq(_main._selected, sim.buildings[0].id, "what it shows")
	bar._process(bar.MOVES)
	check(not bar.visible, "it never goes")

	# What is too long slides along, and stays until its end has shown.
	sim.tell({"kind": "families"})
	hud._show_news(sim)
	check(bar._line.overrun() > 0.0 and bar._panel.size.x < bar.WIDEST + 60.0, "it is %d wide" % bar._panel.size.x)
	bar._process(bar.MOVES)
	bar._process(bar.STAYS * 1.1)
	check(bar.visible and bar._phase == bar.Phase.STAYING, "it goes before its end has shown")
	bar.clear()

	# Too many at once are left to the desk, the good news first.
	sim.tell({"kind": "rats", "name": "Storehouse", "weekly": 3})
	for i in bar.MOST + 4:
		sim.tell({"kind": "ship_left"})
	sim.tell({"kind": "food_bad", "at": "Storehouse"})
	hud._show_news(sim)
	check_eq(bar.waiting.size(), bar.MOST, "how many wait")
	check(String(bar.now["text"]).contains("rats") and String(bar.waiting.back()["text"]).contains("go bad"), "bad news is left out")
	bar.clear()

	# All of it is on the desk, the newest first, with a button where there is something to show.
	hud.desk._tab = hud.desk.Tab.MESSAGES
	if not hud.desk.visible:
		_main.toggle_desk()
	hud.desk._tab = hud.desk.Tab.MESSAGES
	await _frames(3)
	check_eq(hud.desk._messages.get_child_count(), hud.told.size(), "messages on the desk")
	check(hud.told.size() >= bar.MOST + 9, "some are missing: %d" % hud.told.size())
	check(root.get_visible_rect().encloses(hud.desk.get_global_rect()), "the desk runs off the screen")
	var shown: Array[Dictionary] = []
	hud.news_followed.connect(func(entry: Dictionary) -> void: shown.append(entry))
	for row in hud.desk._messages.get_children():
		if row.get_child_count() > 1:
			(row.get_child(1) as Button).pressed.emit()
			break
	check(shown.size() == 1 and shown[0]["item"].has("id"), "the button on the desk does nothing")
	_main.queue_free()
	await _frames(2)


func test_wells_and_the_sick() -> void:
	_main = load("res://scenes/main.tscn").instantiate()
	_main.map_seed = 1
	root.add_child(_main)
	await _frames(3)
	_hold_still()
	var sim := _main.sim
	_know_everything(sim)
	sim.apply_command({"type": "dev_reveal"})
	var hud := _main._hud
	var ordinary := Vector2i(-1, -1)
	var hollow := Vector2i(-1, -1)
	for cell in WorldMap.cells_in(Rect2i(0, 10, WorldMap.SIZE - 2, WorldMap.SIZE - 20)):
		if Construction.placement_problem(sim, Defs.WELL, cell) == "":
			if Construction.plan_building(sim, Defs.WELL, cell).sweet:
				hollow = cell
			else:
				ordinary = cell

	# Yellow on ordinary ground and green in a hollow, with the reason.
	for spot: Vector2i in [ordinary, hollow]:
		var expected := Outline.POOR if spot == ordinary else Outline.GOOD
		_look(spot)
		await _frames(2)
		await _pick(Defs.WELL)
		check_eq(_main._color_for(Construction.plan_building(sim, Defs.WELL, spot)), expected, "outline while placing")
		_main._place(Defs.WELL, spot)
		await _frames(2)
		await _click(_button("Build here"))
		_main.open_building(sim.buildings.back().id)
		await _frames(2)
		check_eq(hud.window._drawback.visible, spot == ordinary, "the warning about July")
		if spot == ordinary:
			await _click(_button("Cancel construction"))
	check_eq(sim.buildings.back().kind, Defs.WELL, "what was started")
	sim.apply_command({"type": "dev_finish", "id": 0})
	await _frames(2)
	check(hud.news_text().contains("The well is dug"), "the news is '%s'" % hud.news_text())

	# Pointing at the sea or a well says how good the water is, to compare them.
	var well := sim.buildings.back() as Building
	var sea := sim.map.landing
	while not sim.map.is_water(sea):
		sea.x += 1
	var began := sim.tick_count
	for wanted: Array in [[0, "poor, and getting worse"], [31, "foul, and getting worse"], [61, "barely fit to drink"], [92, "barely fit to drink, but getting better"], [184, "poor"]]:
		sim.tick_count = wanted[0] * B.TICKS_PER_DAY
		check_eq(_main._describe(sea, _on_screen(sea)), "Shallows: the water is %s" % wanted[1], "the sea on day %d" % wanted[0])
		check_eq(Widgets.site_line(sim, well), "Well: the water is sweet", "the well on day %d" % wanted[0])
	well.sweet = false
	sim.tick_count = 48 * B.TICKS_PER_DAY
	check_eq(Widgets.site_line(sim, well), "Well: the water is foul", "an ordinary well in July")
	sim.tick_count = began

	# The sick show up on the button, in a list of their own and on the map.
	sim.apply_command({"type": "dev_sick", "count": 5})
	await _frames(2)
	check_eq(hud._people_button.text, "People", "the People button")
	await _click(_button("People"))
	await _click(_button("Sick"))
	check_eq(hud.people._rows.size(), 5, "people listed as sick")
	check(root.get_visible_rect().encloses(hud.people.get_global_rect()), "the people window runs off the screen")
	await _click(_button("Idle"))
	check_eq(hud.people._rows.size(), 95, "people listed as idle")
	await _key(KEY_P)
	await _click(_button("Desk"))
	await _click(_button("Advice"))
	await _frames(2)
	_main.queue_free()
	await _frames(2)


## Two sorts of frost: the first, which kills corn, and the hard ones in winter.
func test_news_of_frost() -> void:
	_main = load("res://scenes/main.tscn").instantiate()
	_main.map_seed = 1
	root.add_child(_main)
	await _frames(3)
	_hold_still()
	var hud := _main._hud
	for told: Array in [
		[{"kind": "frost", "name": "Corn field", "corn": 12}, "Frost has killed the last of the corn"],
		[{"kind": "hard_frost", "exposed": 0}, "with snow"],
		[{"kind": "hard_frost", "exposed": 1}, "One person is with no roof"],
		[{"kind": "hard_frost", "exposed": 14}, "14 people are with no roof"],
	]:
		_main.sim.tell(told[0])
		await _frames(3)
		check(hud.news_text().contains(told[1]), "of %s, the news is '%s'" % [told[0], hud.news_text()])
	_main.queue_free()
	await _frames(2)


## With Shift held, a click starts one at once and leaves the next in hand, until it is let go. With no lumber left it shows red.
func test_placing_more_with_shift() -> void:
	_main = load("res://scenes/main.tscn").instantiate()
	_main.map_seed = 1
	root.add_child(_main)
	await _frames(3)
	_hold_still()
	var sim := _main.sim
	sim.apply_command({"type": "dev_reveal"})
	var landing := sim.buildings[0]
	var cost: int = Defs.DEFS[Defs.STOREHOUSE]["timber"]
	landing.add(B.Good.TIMBER, cost * 3 - Construction.lumber_to_spare(sim))
	await _frames(2)
	var before := sim.buildings.size()
	await _pick(Defs.STOREHOUSE)
	_hold_shift(true)
	for i in 3:
		check_eq([_main._tool, _main._kind], [Hud.Tool.BUILD, Defs.STOREHOUSE], "what is in hand before number %d" % (i + 1))
		await _click(_on_screen(_free_spot(Defs.STOREHOUSE) + Vector2i(1, 1)))
		await _frames(2)
		check(_main._plan == null and sim.buildings.size() == before + i + 1, "number %d wasn't started" % (i + 1))
	var spot := Vector2i(-1, -1)
	for cell in WorldMap.cells_in(Rect2i(sim.map.landing, Vector2i.ONE).grow(25)):
		if spot.x < 0 and Construction.placement_problem(sim, Defs.STOREHOUSE, cell) == "":
			spot = cell
	_look(spot + Vector2i(1, 1))
	await _frames(2)
	await _click(_on_screen(spot + Vector2i(1, 1)))
	await _frames(2)
	check_eq(_main._tool, Hud.Tool.BUILD, "what is in hand with no lumber left")
	_main._show_mouse(_on_screen(spot + Vector2i(1, 1)))
	check(_main._spot_problem.contains("lumber") and _main._map._ghost.visible and sim.buildings.size() == before + 3, "it doesn't say that there is no lumber: %s" % _main._spot_problem)
	_hold_shift(false)
	await _frames(2)
	check_eq(_main._tool, Hud.Tool.LOOK, "what is in hand once it is let go")
	_hold_shift(true)
	sim.apply_command({"type": "dev_finish", "id": 0})  # Or there would be nobody left to build it.
	landing.add(B.Good.TIMBER, cost * 2)
	await _frames(2)
	await _pick(Defs.STOREHOUSE)
	await _click(_on_screen(_free_spot(Defs.STOREHOUSE) + Vector2i(1, 1)))
	await _frames(2)
	check_eq(_main._tool, Hud.Tool.BUILD, "what is in hand while it is held")
	_hold_shift(false)
	await _frames(2)
	check_eq(_main._tool, Hud.Tool.LOOK, "what is in hand once it is let go")


## Two clicks in one place put up a building, as if by "Build here". One that can't be paid for stays marked out.
func test_placing_with_a_double_click() -> void:
	_main = load("res://scenes/main.tscn").instantiate()
	_main.map_seed = 1
	root.add_child(_main)
	await _frames(3)
	_hold_still()
	var sim := _main.sim
	var landing := sim.buildings[0]
	landing.add(B.Good.TIMBER, 100)
	await _frames(2)
	var before := sim.buildings.size()
	await _pick(Defs.STOREHOUSE)
	var at := _on_screen(_free_spot(Defs.STOREHOUSE) + Vector2i(1, 1))
	await _click(at)
	await _frames(2)
	check(_main._plan != null and sim.buildings.size() == before, "the first click doesn't mark it out")
	var had := landing.amount(B.Good.TIMBER)
	landing.add(B.Good.TIMBER, -had)
	await _click(at)
	await _frames(2)
	check(_main._plan != null and sim.buildings.size() == before, "it was started with no lumber")
	landing.add(B.Good.TIMBER, had)
	await _click(at)
	await _frames(2)
	check(_main._plan == null and sim.buildings.size() == before + 1, "the second click doesn't start it")
	check(not _main._hud.window.visible and _main._tool == Hud.Tool.LOOK, "the window stays open")


func _hold_shift(on: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = KEY_SHIFT
	event.pressed = on
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func test_turning_a_building_round() -> void:
	_main = load("res://scenes/main.tscn").instantiate()
	root.add_child(_main)
	await _hold_still()
	var sim := _main.sim
	_stock_up(sim)
	await _frames(2)
	await _pick(Defs.CHAPEL)
	check_eq(_main._footprint(Vector2i(50, 50)).size, Vector2i(5, 2), "how a chapel starts")
	await _key(KEY_R)
	check_eq(_main._footprint(Vector2i(50, 50)).size, Vector2i(2, 5), "after pressing R")
	await _click(_button("Turn it round (R)"))
	check(_main._facing == 2 and _main._tool == Hud.Tool.BUILD, "the button didn't turn it, or put it down")
	await _key(KEY_R)
	var spot := Vector2i(-1, -1)
	for cell in WorldMap.cells_in(Rect2i(sim.map.landing, Vector2i.ONE).grow(25)):
		if sim.map.in_bounds(cell) and Construction.placement_problem(sim, Defs.CHAPEL, cell, false, 3) == "":
			spot = cell
			break
	_look(spot + Vector2i(1, 2))
	await _frames(3)
	_main._show_mouse(_on_screen(spot + Vector2i(1, 2)))
	check(_main._map._ghost.visible and is_equal_approx(_main._map._ghost.rotation.y, 3 * PI / 2.0), "the picture of it isn't turned")
	await _click(_on_screen(spot + Vector2i(1, 2)))
	var chapel: Building = sim.buildings.back()
	check(chapel.kind == Defs.CHAPEL and chapel.facing == 3 and chapel.rect() == Rect2i(spot, Vector2i(2, 5)), "what was placed: a %s, turned %d, at %s" % [chapel.kind, chapel.facing, chapel.rect()])
	await _frames(2)
	check(is_equal_approx(_main._map.buildings.drawn[chapel.id].body.rotation.y, 3 * PI / 2.0), "it isn't drawn turned")
	# The next one starts the same way, and what has no front can't be turned.
	check(not _main._hud.window.visible, "its window opens by itself")
	await _pick(Defs.BUNKHOUSE)
	check_eq(_main._footprint(Vector2i(50, 50)).size, Vector2i(2, 4), "how the next one starts")
	await _key(KEY_ESCAPE)
	await _frames(2)
	check(not _main._hud._turn_button.visible, "the button is still there with nothing to turn")
	await _pick(Defs.FISHING_STAGE)
	await _key(KEY_R)
	check(_main._facing == 3 and not _main._hud._turn_button.visible, "a fishing stage can be turned")
	_main.queue_free()
	await _frames(2)


func test_taking_buildings_down() -> void:
	_main = load("res://scenes/main.tscn").instantiate()
	_main.map_seed = 1
	root.add_child(_main)
	await _frames(3)
	_hold_still()
	var sim := _main.sim
	_stock_up(sim)
	sim.apply_command({"type": "dev_needs", "on": false})
	var window := _main._hud.window
	_main.open_building(sim.buildings[0].id)
	await _frames(2)
	check(not _shows_button("Dismantle"), "the landing place can be dismantled")
	await _place_at(Defs.STOREHOUSE)
	check(not _shows_button("Dismantle"), "a site can be dismantled")
	sim.apply_command({"type": "dev_finish", "id": 0})
	var store: Building = sim.buildings.back()
	store.add(B.Good.FOOD, 20)
	_main._go_to(store.id)
	await _frames(2)
	check(not _button_named("Dismantle").disabled, "a storehouse with food in it can't be dismantled")

	# What is inside is laid out in slots, tools before barrels and bad ones last.
	store.add(B.Good.BAD, 2)
	store.add(B.Good.AXE, 3)
	await _frames(2)
	var case := window._inventory.slots
	check(case.is_visible_in_tree(), "the storehouse doesn't show what is in it")
	check_eq(case.count, 200, "slots in a storehouse")
	check_eq(case.inside.size(), 25, "slots filled")
	check_eq([case.inside[0], case.inside[2], case.inside[3], case.inside[23]], [B.Good.AXE, B.Good.AXE, B.Good.FOOD, B.Good.BAD], "the order they are in")
	check_eq(case._get_tooltip(Vector2(4.5, 0.5) * window._inventory.SLOT), "Barrel of provisions", "what the fifth slot says")
	check_eq(case._get_tooltip(Vector2(4.5, 1.5) * window._inventory.SLOT), "Barrel of rotten provisions", "what the 25th slot says")
	check_eq(case._get_tooltip(Vector2(4.5, 5.5) * window._inventory.SLOT), "", "what an empty slot says")
	store.add(B.Good.BAD, -2)
	store.add(B.Good.AXE, -3)
	_main.open_building(sim.buildings[0].id)
	await _frames(2)
	check_eq(case.inside.size(), sim.buildings[0].slots_taken(), "slots filled at the landing place")
	check(root.get_visible_rect().encloses(window.get_global_rect()), "the window runs off the screen")
	_main._go_to(store.id)
	await _frames(2)

	# Everyone goes at once.
	await _click(_button("Move everything out"))
	check(store.emptying and not window.is_choosing_workers() and sim.idle_count() == 0, "not everyone was sent")
	await _frames(2)
	check(window._status.text.begins_with("Moving everything out"), "the window says '%s'" % window._status.text)
	_main.skip_days(12)
	await _frames(2)
	check_eq(store.slots_taken(), 0, "barrels left inside")
	check(_shows_button("Use it again"), "it can't be taken back into use")

	# It asks first, and says what it will cost.
	await _click(_button("Dismantle"))
	await _frames(2)
	check(_main._hud.dismantling.text().contains("20 of the 40 lumber"), "it asks '%s'" % _main._hud.dismantling.text())
	check(_main._hud.dismantling.text().contains("only storehouse"), "it asks '%s'" % _main._hud.dismantling.text())
	check(_main._hud.is_telling(), "the clock goes on")
	await _click(_button("Keep it"))
	await _frames(2)
	check(sim.building_by_id(store.id) != null and not _shows_button("Take it down"), "keeping it didn't work")
	await _click(_button("Dismantle"))
	await _frames(2)
	await _click(_button("Take it down"))
	await _frames(3)
	check(not window.visible and _main._selected == 0, "its window stays open")
	_main._go_to(store.id)
	await _frames(2)
	check(window.visible and window._status.text.contains("taken down") and not _shows_button("Dismantle"), "the window says '%s'" % window._status.text)
	check(_main._map.buildings.drawn[store.id].look.contains(" 5 "), "it is drawn as '%s'" % _main._map.buildings.drawn[store.id].look)
	_main.skip_days(6)
	await _frames(3)
	check(sim.building_by_id(store.id) == null, "the storehouse is still there")
	check(not window.visible and _main._selected == 0, "its window is still open")
	check(not _main._map.buildings.drawn.has(store.id), "it is still drawn")
	_main.queue_free()
	await _frames(2)


func test_trading_with_the_neighbors() -> void:
	_main = load("res://scenes/main.tscn").instantiate()
	_main.map_seed = 1
	root.add_child(_main)
	await _frames(3)
	_hold_still()
	var sim := _main.sim
	_stock_up(sim)
	var bar := _main._hud._tools
	check(bar.get_global_rect().end.x <= root.get_visible_rect().end.x, "the toolbar runs off the screen")
	await _place_at(Defs.STOREHOUSE)
	sim.apply_command({"type": "dev_finish", "id": 0})
	var post: Building = sim.buildings.back()
	_main.open_building(0)
	check(not _main._hud.trade.visible, "the trade window is open with nobody here")
	check(not _main._map.people.visitors[0].root.visible, "visitors are drawn before they come")
	sim.apply_command({"type": "dev_visit"})
	await _frames(2)
	check(not _main._map.people.visitors[0].root.visible, "they can be seen before they are near anyone")
	for i in 40:  # They walk out of the woods.
		if not Sight.can_see(sim, Vector2i(sim.neighbors.pos.round())):
			for tick in 20:
				sim.tick()
	await _frames(2)
	check(_main._map.people.visitors[0].root.visible, "nobody can be seen coming")

	# Keep the post in view below the window, to see that it can't be clicked.
	_look(post.cell - Vector2i(4, 4))

	# Skipping ahead stops for them, and so does everything else.
	_main.skip_days(30)
	await _frames(3)
	var window := _main._hud.trade
	check(window.visible, "the trade window didn't open")
	check(sim.day() < 25, "skipped past the visit, to day %d" % sim.day())
	var ticks := sim.tick_count
	_main.set_speed(8)
	await _frames(40)
	check_eq(sim.tick_count, ticks, "time passed while trading")
	var view := _main._map.eye.focus
	await _click(_button("Build"))
	check(not _main._hud.build.visible, "a button behind the window worked")
	var behind := _on_screen(post.cell + Vector2i(1, 1))
	check(root.get_visible_rect().has_point(behind), "the storehouse is at %s" % behind)
	await _click(behind)
	check_eq(_main._selected, 0, "a click went through the window")
	for key: Key in [KEY_ESCAPE, KEY_SPACE, KEY_P, KEY_B]:
		await _key(key)
	check(window.visible, "a key closed the window")
	check(_main._speed == 8 and not _main._hud.people.visible, "a key worked behind the window")
	check_eq(_main._map.eye.focus, view, "the map moved behind the window")

	# Choose, see what it comes to, and agree.
	if window._gifts.visible:
		await _click(_middle(window._gifts.get_child(0).get_child(0)))
		await _frames(2)
	post.stock.clear()
	check(_button_named("Trade").disabled, "nothing can be traded")
	await _click(_middle(window._copper_row["more"]))
	await _click(_middle(window._copper_row["more"]))
	await _click(_middle(window._copper_row["fewer"]))
	await _click(_middle(window._gift_button))
	check_eq([window._barrels, window._gift], [1, true], "what was chosen")
	var price := sim.neighbors.copper_price(sim.day())
	check_eq(window._totals["copper"].text, str(B.START_COPPER - price - B.GIFT), "copper left")
	_main.set_speed(0)
	await _click(_button("Trade"))
	check(not window.visible, "the window stayed open")
	check_eq(sim.copper, B.START_COPPER - price - B.GIFT, "copper after trading")
	check_eq(post.amount(B.Good.CORN), 1, "corn after trading")
	check_eq(sim.neighbors.visit, 3, "the visitors should be going home")
	check(not _main._map.eye.locked, "the map is still stuck")

	# Turning them away closes it too.
	for i in 14000:
		if sim.neighbors.visit == 2:
			break
		sim.tick()
	sim.neighbors.gifts.clear()
	_main._start_trading()
	await _frames(2)
	await _click(_button("Not this time"))
	check(not window.visible and sim.neighbors.visit == 3, "turning them away didn't work")
	_main.queue_free()
	await _frames(2)


## Waits for something that takes a moment, but not for ever.
func _wait_for(is_done: Callable) -> void:
	for i in 300:
		if is_done.call():
			return
		await process_frame


func _middle(control: Control) -> Vector2:
	return control.get_global_rect().get_center()


func test_a_hundred_armed_men() -> void:
	_main = load("res://scenes/main.tscn").instantiate()
	_main.place = Place.jamestown()
	root.add_child(_main)
	await _frames(3)
	_hold_still()
	var sim := _main.sim
	var map := _main._map
	var step := func() -> void:
		map.remember_positions(sim)
		sim.tick()
		map.show_state(sim, 1.0, 0.08, 1.0, 0, false)
	var most := 0
	for i in 8 * B.TICKS_PER_DAY:
		if sim.neighbors.is_met:
			break
		step.call()
		most = maxi(most, map.band.men.filter(func(man: RefCounted) -> bool: return man.figure.root.visible).size())
	check(sim.neighbors.is_met, "nobody came")
	check(most > 10, "only %d could be seen coming" % most)
	check_eq(map.band.men.size() + map.people.visitors.size(), 100, "how many are drawn")
	for i in 400:  # They close in while the game stands still.
		map.show_state(sim, 1.0, 0.05, 0.0, 0, false)
	var spots: Dictionary[Vector2, bool] = {}
	for man in map.band.men:
		var cell := Vector2i(man.at.round())
		check(man.figure.root.visible and man.at.distance_to(man.spot) < 0.01, "one is still at %s" % man.at)
		check(sim.map.is_walkable(cell) and not sim.map.is_water(cell), "one stands in the water at %s" % cell)
		check(not map.camp.has_tent(cell), "one stands in a tent at %s" % cell)
		spots[man.spot] = true
	check_eq(spots.size(), map.band.men.size(), "how many have a place of their own")
	# Someone who loads the game now finds them there already.
	map.band._send_away()
	check(map.people.others.is_empty(), "some are left behind")
	map.show_state(sim, 1.0, 0.05, 0.0, 0, false)
	check(map.band.men.size() == 97 and map.band.men.all(func(man: RefCounted) -> bool: return man.at == man.spot), "they aren't there on loading")
	Trading.end_visit(sim)
	var last_seen := 0
	for i in 10 * B.TICKS_PER_DAY:
		if sim.neighbors.visit == Neighbors.Visit.AWAY:
			break
		last_seen = map.band.men.filter(func(man: RefCounted) -> bool: return man.figure.root.visible).size()
		step.call()
	map.show_state(sim, 1.0, 0.05, 1.0, 0, false)
	check_eq(last_seen, 0, "how many vanish before anyone's eyes")
	check(map.band.men.is_empty() and map.people.others.is_empty(), "they never went home")
	_main.queue_free()
	await _frames(2)


func test_growing_corn() -> void:
	_main = load("res://scenes/main.tscn").instantiate()
	_main.map_seed = 1
	root.add_child(_main)
	await _frames(3)
	_hold_still()
	var sim := _main.sim
	_stock_up(sim)
	sim.apply_command({"type": "dev_needs", "on": false})
	var window := _main._hud.window
	await _click(_button("Build"))
	await _describe(Defs.FIELD)
	check(_main._hud.build.build_button.disabled, "a field can be started with no seed corn")
	await _key(KEY_ESCAPE)
	sim.apply_command({"type": "dev_stock", "good": B.Good.SEED, "count": 6})
	var rich := Vector2i(-1, -1)
	for cell: Vector2i in sim.map.dark:
		if Construction.placement_problem(sim, Defs.FIELD, cell) == "" and Construction.plan_building(sim, Defs.FIELD, cell).crop.soil >= B.GOOD_SOIL:
			rich = cell
	check_eq(_main._color_for(Construction.plan_building(sim, Defs.FIELD, rich)), Outline.GOOD, "the outline on dark earth")
	await _place_at(Defs.FIELD)
	check(not window._drawback.text.contains("year"), "a warning in May: %s" % window._drawback.text)
	check_eq(window._drawback.visible, sim.buildings.back().crop.soil < B.GOOD_SOIL, "the warning about the soil")
	var field: Building = sim.buildings.back()
	check_eq(field.kind, Defs.FIELD, "what was started")
	check_eq(sim.workers_at(field.id).size(), 5, "people digging")

	# It is dug, sown and hoed, and the corn can be seen growing.
	_main.skip_days(16)
	await _frames(2)
	check_eq(field.crop.state, Crop.State.GROWING, "the field after 16 days")
	check_eq(_main._map.buildings.drawn[field.id].corn.size(), 16, "tiles of corn")
	var young: Mesh = _main._map.buildings.drawn[field.id].corn[5].mesh
	_main.skip_days(30)
	_main.skip_days(30)
	await _frames(2)
	check(_main._map.buildings.drawn[field.id].corn[5].mesh != young, "the corn doesn't look any older")
	_look(field.cell + Vector2i(3, 0))
	await _frames(2)
	await _click(_on_screen(field.cell + Vector2i(2, 2)))
	check_eq(_main._selected, field.id, "what clicking the corn opened")
	check(window._status.text.begins_with("Growing, ripe in"), "the window says '%s'" % window._status.text)
	check(window.size.x < 520, "the window is %d wide" % window.size.x)
	check(root.get_visible_rect().encloses(window.get_global_rect()), "the window runs off the screen")

	# Once the harvest is in, its people are free and the seed is kept back.
	sim.apply_command({"type": "dev_ripen"})
	_main.skip_days(35)
	await _frames(2)
	check_eq(field.crop.state, Crop.State.NONE, "the field after the harvest")
	check(_main._hud.news_text().contains("The harvest is in"), "the news is '%s'" % _main._hud.news_text())
	check_eq(sim.workers_at(field.id).size(), 0, "people still there")
	check(not _shows_button("Choose workers"), "it offers work when there is none")
	check_eq(field.amount(B.Good.SEED), B.SEED_PER_FIELD, "seed kept for next year")
	check(Farming.seed_to_spare(sim) > 0, "no seed kept for another field")
	check_eq(_main._hud._people_button.text, "People", "the People button, with nothing asked")
	check(window._status.text.begins_with("Seeded"), "the window says '%s'" % window._status.text)
	await _key(KEY_ESCAPE)

	# It is too late in the year for another, but it can be dug for next spring.
	await _place_at(Defs.FIELD)
	check(window._drawback.text.contains("1 April"), "the warning says '%s'" % window._drawback.text)
	check_eq(_main._color_for(sim.buildings.back()), Outline.POOR, "the outline of a field that won't grow this year")
	await _click(_button("Cancel construction"))

	# Scrolling a list to its end leaves the map behind it alone.
	_main.toggle_people()
	await _frames(3)
	var list := _main._hud.people.find_children("*", "ScrollContainer", true, false)[0] as ScrollContainer
	var zoom := _main._map.eye.size
	for i in 80:
		await _wheel(_middle(list), MOUSE_BUTTON_WHEEL_DOWN)
	check(list.scroll_vertical > 500, "the list didn't scroll")
	for i in 80:
		await _wheel(_middle(list), MOUSE_BUTTON_WHEEL_UP)
	check_eq(list.scroll_vertical, 0, "where the list is")
	check_eq(_main._map.eye.size, zoom, "the map moved behind the list")
	_main.toggle_people()
	await _wheel(_on_screen(_open_ground()), MOUSE_BUTTON_WHEEL_UP)
	await create_timer(0.3).timeout
	check(_main._map.eye.size != zoom, "the wheel doesn't work over the map")
	_main.queue_free()
	await _frames(2)


func test_fishing_spots() -> void:
	_main = load("res://scenes/main.tscn").instantiate()
	_main.map_seed = 1
	root.add_child(_main)
	await _frames(3)
	_hold_still()
	var sim := _main.sim
	_stock_up(sim)
	check_eq(_main._map.sea.shoals.size(), sim.map.fish.size(), "spots with ripples")
	var spot: Vector2i = sim.map.fish.keys()[0]
	_look(spot - Vector2i(5, 0))
	await _frames(2)
	var fish_sign := "fish %d %d" % [spot.x, spot.y]
	check(not _main._map.signs.has(fish_sign), "signs over the fish while looking about")
	await _pick(Defs.FISHING_STAGE)
	await _frames(2)
	check(_main._map.signs.has(fish_sign), "no signs over the fish while placing a stage")

	# Clicking the beach away from any fish only explains why not.
	var away := spot
	while sim.map.is_water(away) or Construction.placement_problem(sim, Defs.FISHING_STAGE, away) == "":
		away.x -= 1
	await _click(_on_screen(away - Vector2i(3, 0)))
	check_eq(sim.buildings.size(), 1, "buildings after clicking where there are no fish")
	var dock_at := Vector2i(-1, -1)
	for cell in WorldMap.cells_in(Rect2i(spot - Vector2i(6, 4), Vector2i(8, 8))):
		if Construction.placement_problem(sim, Defs.FISHING_STAGE, cell) == "" and Fishing.spot_beside(sim, Rect2i(cell, Vector2i(2, 2))) == spot:
			dock_at = cell
	await _click(_on_screen(dock_at + Vector2i(1, 1)))
	await _frames(2)
	check(not _main._map.signs.has(fish_sign), "the signs are still up")
	var dock: Building = sim.buildings.back()
	check_eq(dock.kind, Defs.FISHING_STAGE, "what was started beside the fish")
	_main.open_building(dock.id)
	await _click(_button("Dev"))
	await _click(_button("This building"))
	check(dock.done and dock.spot == spot, "the stage isn't fishing there")
	for state: Array in [["100%", "Plenty"], ["40%", "thinning"], ["0%", "Fished out"]]:
		await _click(_button(state[0]))
		var shown := false
		for label: Label in _main._hud.window._rows.find_children("*", "Label", true, false):
			shown = shown or label.text.contains(state[1])
		check(shown, "the window doesn't say '%s' at %s" % [state[1], state[0]])
	_main.queue_free()
	await _frames(2)


func test_rations_and_the_people_window() -> void:
	_main = load("res://scenes/main.tscn").instantiate()
	_main.map_seed = 1
	root.add_child(_main)
	await _frames(3)
	_hold_still()
	var sim := _main.sim
	_know_everything(sim)
	var people := _main._hud.people
	_look(sim.map.landing - Vector2i(8, 0))
	await _frames(2)
	var desk := _main._hud.desk
	await _click(_button("Desk"))
	await _click(_button("Rules"))
	await _frames(2)
	check(not _main._hud._desk_dot.visible, "there is advice from the start")
	sim.tick_count += B.ADVISERS_FROM * B.TICKS_PER_DAY
	await _frames(2)
	check(_main._hud._desk_dot.visible, "nothing shows that there is new advice")
	await _click(_button("Advice"))
	await _frames(2)
	check(not _main._hud._desk_dot.visible and not desk._advice_dot.visible, "the dot stays once the advice is read")
	await _click(_button("Rules"))
	await _frames(2)
	check(desk._no_rules.visible, "there are rules before any can be kept")
	check(root.get_visible_rect().encloses(desk.get_global_rect()), "the desk runs off the screen")
	await _click(_button("Desk"))
	check(not desk.visible, "the button didn't close the desk")

	# What has gone bad can be cleared out where it lies, though people do it by themselves once a day.
	sim.buildings[0].add(B.Good.BAD, 5)
	sim.buildings[0].add(B.Good.BAD_CATCH, 4)
	await _frames(3)
	_main.open_building(sim.buildings[0].id)
	await _frames(2)
	var spoilage := _main._hud.spoilage
	await _click(_button("i"))
	check(spoilage.visible and _main._is_stopped(), "nothing explains why it goes bad")
	check(root.get_visible_rect().encloses(spoilage.panel.get_global_rect()), "that window runs off the screen")
	await _key(KEY_ESCAPE)
	check(not spoilage.visible and _main._hud.window.visible, "Escape closes more or less than that window")
	await _click(_button("i"))
	await _click(_button("Okay"))
	check(not spoilage.visible and not _main._map.eye.locked, "it stays open")
	Food.new_day(sim)
	check_eq(sim.buildings[0].bad(), 0, "bad barrels the next day")
	_main.open_building(0)

	# A cook fire needs people and nothing else.
	await _place_at(Defs.COOK_FIRE)
	var fire: Building = sim.buildings.back()
	check_eq(fire.kind, Defs.COOK_FIRE, "what was built")
	sim.apply_command({"type": "dev_weather", "hold": 1})
	_main.skip_days(2)
	sim.apply_command({"type": "dev_finish", "id": fire.id})
	fire.add(B.Good.TIMBER, 50)
	_main.skip_days(6)
	await _frames(2)
	check(fire.done, "the fire at %s isn't built, by %s" % [fire.cell, Crews.work_under_way(sim, fire)])
	check(Food.meals_ready(sim) > 0, "no meals after eight days, %s" % Crews.work_under_way(sim, fire))

	# The desk says how long the meals will last, and sets the rations.
	_main.open_building(0)
	await _key(KEY_O)
	await _frames(2)
	check_eq(desk._tab, desk.Tab.ORDERS, "the page it opens at")
	await _click(_button("Rules"))
	await _frames(2)
	check_eq(desk.switches["rations"].visible, Food.can_cut_rations(sim), "whether rations can be cut")
	_give_storehouse(sim)
	await _frames(2)
	check(desk.switches["rations"].visible and not desk.switches["sabbath"].visible, "the rules there are, with a storehouse and no chapel")
	var before := Food.days_of_meals(sim)
	for wanted: bool in [true, false]:
		await _click(_middle(desk.switches["rations"]))
		await _frames(2)
		check_eq(sim.ration, B.Ration.SHORT if wanted else B.Ration.FULL, "the rations")
		check_eq(desk.switches["rations"].button_pressed, wanted, "how the switch stands")
		check(not wanted or Food.days_of_meals(sim) > before, "meals last no longer when rations are cut")
	_main.skip_days(6)
	await _frames(2)
	check(sim.settlers.any(func(each: Settler) -> bool: return each.since_meal < 6 * B.TICKS_PER_DAY), "nobody has eaten")

	# Everyone is in the people window, and can be found from there.
	_main.open_building(0)
	await _click(_middle(_main._hud._people_button))
	check(people.visible, "the people window didn't open")
	await _click(_button("Everyone"))
	check_eq(people._rows.size(), 100, "people listed")
	await _click(_button("Working"))
	check_eq(people._rows.size(), 4, "people working")
	var row: Button = people._list.get_child(1)
	await _click(row.get_global_rect().get_center())
	var found := _main._map.pointed_at
	check_eq(sim.settler_by_id(found).site, fire.id, "who was pointed out")
	await _frames(2)
	var at := _main._map.screen_at(sim.settler_by_id(found).pos)
	check(at.x > people.get_global_rect().end.x, "they aren't beside the window")
	check(root.get_visible_rect().has_point(at), "they are off the screen")

	# Nobody with a job can be given another, until they are made idle.
	var cook := sim.settler_by_id(found)
	_main.open_building(sim.buildings[1].id)
	sim.buildings[0].add(B.Good.TIMBER, 10)
	await _place_at(Defs.WELL)
	await _click(_button("Choose workers"))
	var list := _main._hud.window._roster
	check(list._rows[cook.id]["button"].disabled, "a cook can be ticked for a well")
	list._toggle(cook.id)
	check(not list._picked.has(cook.id), "a cook was picked for a well")
	await _click(_button("Back"))
	await _click(_button("Cancel construction"))
	_main.open_building(fire.id)
	await _frames(2)
	await _click(_button("Choose workers"))
	list._toggle(cook.id)
	# With one fewer, by choice, it goes on without asking for another.
	await _click(_button("Use 3 people"))
	check_eq(sim.workers_at(fire.id).size(), 3, "cooks once one is left out")
	check_eq(Crews.people_short(sim, fire), 0, "how many it is short of what was chosen")
	await _click(_button("Choose workers"))
	check_eq(list._picked.size(), 3, "people ticked for a crew of three")
	list._toggle(sim.workers_at(0)[0])
	await _click(_button("Use 4 people"))
	check_eq(cook.site, 0, "where the cook works once taken off the job")
	check_eq(sim.workers_at(fire.id).size(), 4, "cooks after swapping one")

	# When one is gone, the window says so, and it is for the player to pick another.
	sim.settler_by_id(sim.workers_at(fire.id)[0]).site = 0
	await _frames(2)
	check(_main._hud.window._status.text.contains("1 person short"), "it says '%s'" % _main._hud.window._status.text)
	await _click(_button("Choose workers"))
	check_eq(list._picked.size(), 3, "people ticked, with one missing")
	list._toggle(sim.workers_at(0)[0])
	await _click(_button("Use 4 people"))
	check_eq(sim.workers_at(fire.id).size(), 4, "cooks after filling the gap")
	await _click(_button("Send everyone home"))
	check_eq(sim.workers_at(fire.id).size(), 0, "cooks after sending them home")
	check(not _shows_button("Send everyone home"), "the button is there with nobody to send")
	await _click(_middle(_main._hud._people_button))
	await _click(_button("Everyone"))

	# Hungry people show up as they get hungry, and the dead are remembered.
	await _click(_button("Hungry"))
	check_eq(people._rows.size(), 0, "people hungry")
	fire.cooked = 0
	# They would eat what its cooks left, cold, or were still bringing.
	for good in B.FOODS:
		fire.stock[good] = 0
	for settler in sim.settlers:
		if settler.carrying in B.FOODS:
			settler.carrying = B.Good.NONE
			settler.clear_task()
	sim.buildings[0].opened = 0  # There may be something left in an open barrel.
	for building in sim.buildings:
		building.add(B.Good.BAD, -building.amount(B.Good.BAD))
	sim.apply_command({"type": "dev_stock", "good": B.Good.FOOD, "count": -1000})
	sim.apply_command({"type": "dev_hunger", "days": 30})
	sim.apply_command({"type": "dev_morale", "percent": 5})
	await create_timer(0.4).timeout
	check_eq(people._rows.size(), 100, "people hungry after a month")
	# Everyone says the same thing, so it can be seen how many do.
	await _click(_button("Thoughts"))
	var group: Button = people._list.get_child(0)
	check_eq(group.text, "100 people:  “I'm starving”", "the worst complaint")
	await _click(_middle(group))
	check_eq(people._rows.size(), 100, "people with that complaint")
	await _click(_middle(people._list.get_child(1)))
	check(people._mood.text.contains("by nature") and people._mood.text.contains("“I'm starving.”"), "they say '%s'" % people._mood.text)
	await _click(_button("‹ All thoughts"))
	check(people._rows.is_empty(), "still a list of people")
	check(root.get_visible_rect().encloses(people.get_global_rect()), "the people window runs off the screen")
	for i in 4:  # A few find something to eat, and last longer.
		if not sim.is_lost():
			sim.apply_command({"type": "dev_stock", "good": B.Good.FOOD, "count": -1000})
			_main.skip_days(14)
	await _frames(2)
	check(_main._hud.ending.visible, "the game didn't say the colony is lost")
	await _click(_button("Look around"))
	if not people.visible:
		await _key(KEY_P)
	await _click(_button("Died"))
	check_eq(people._list.get_child_count(), people._died_of().size() + 1 + 100, "people who died, under how many of what")
	check_eq(_main._map.people.count(), 0, "people still drawn")
	await _key(KEY_P)
	check(not people.visible, "P didn't close the people window")
	check_eq(_main._map.pointed_at, -1, "someone is still pointed out")
	_main.queue_free()
	await _frames(2)


func test_moving_barrels_from_the_landing_place() -> void:
	_main = load("res://scenes/main.tscn").instantiate()
	_main.map_seed = 1
	root.add_child(_main)
	await _frames(3)
	_hold_still()
	var sim := _main.sim
	_stock_up(sim)
	var beach := sim.buildings[0]
	beach.add(B.Good.FOOD, 140 - B.START_FOOD)  # So that there is a slot for everything.
	_look(sim.map.landing - Vector2i(3, 0))
	await _frames(2)
	await _click(_on_screen(beach.cell + Vector2i(1, 1)))
	check_eq(_main._selected, beach.id, "shown after clicking the landing place")
	check(not _shows_button("Move to storehouse"), "a button to move barrels nowhere")

	# Once there is a storehouse, the player is told, and shown where to click.
	var spot := _spot_for(Defs.STOREHOUSE)
	sim.apply_command({
		"type": "place_building", "kind": Defs.STOREHOUSE, "cell": spot, "trees": [] as Array[Vector2i],
		"workers": Crews.suggest_workers(sim, Construction.plan_building(sim, Defs.STOREHOUSE, spot)),
	})
	sim.apply_command({"type": "dev_finish", "id": 0})
	await _frames(3)
	check(_main._hud.news_text().contains("140 barrels are still"), "said '%s'" % _main._hud.news_text())
	check(_main._map.signs.has("people %d" % beach.id), "no sign over the landing place")
	# It stays on the screen when the landing place isn't, and takes the player there.
	var sign := "people %d" % beach.id
	check(not _main._map.signs.is_pinned(sign), "the sign is at the edge with the landing place in view")
	_look(beach.cell + sim.map.inland() * 60)
	await _frames(3)
	check(_main._map.signs.is_pinned(sign), "the sign went with the landing place")
	var edge: Vector2 = _main._map.signs._pinned.get(sign, Vector2.ZERO)
	check(root.get_visible_rect().grow(-20).has_point(edge), "it is at %s" % edge)
	_main.open_building(0)
	await _click(edge)
	await _frames(3)
	check(_main._selected == beach.id and not _main._map.signs.is_pinned(sign), "clicking it at %s did nothing: %s, %s, over %s" % [edge, _main._selected, _main._map.signs.is_pinned(sign), root.gui_get_hovered_control()])
	await _click(_button("Move to storehouse"))
	check_eq(sim.workers_at(beach.id).size(), 100, "people moving barrels")
	await _frames(2)
	check(not _main._map.signs.has("people %d" % beach.id), "the sign is still up")
	_main.skip_days(6)
	await _frames(2)
	check_eq(beach.amount(B.Good.FOOD), 0, "barrels left at the landing place")
	check_eq(sim.idle_count(), 100, "idle once it is done")
	check(not _shows_button("Move to storehouse"), "the button is there with nothing to move")
	_main.queue_free()
	await _frames(2)


## Starts a building on the first good spot near the landing place.
## The foot of the screen: a line too long for it slides along to its end, and begins again.
func test_long_lines_slide_along() -> void:
	var line := Ticker.new()
	root.add_child(line)
	line.size = Vector2(300, 24)
	line.text = "Short"
	check(line.overrun() == 0.0 and line._label.position.x > 50, "a short one is in the middle")
	line.text = "A line that goes on for a good deal longer than there is any room for at the foot of the screen"
	check(line.overrun() > 0.0 and line._label.position.x == 0.0, "a long one starts at the left")
	line._process(Ticker.WAITS - 0.1)
	check_eq(line._label.position.x, 0.0, "and waits there")
	line._process(1.0)
	check(line._label.position.x < 0.0 and line._label.position.x > -line.overrun() and not line.is_read(), "then it slides")
	line._process(line.overrun() / Ticker.SPEED)
	check_eq(line._label.position.x, -roundf(line.overrun()), "to its end")
	line._process(Ticker.WAITS)
	check_eq(line._label.position.x, 0.0, "and begins again")
	check(line.is_read(), "there was time to read it")
	line.queue_free()
	await _frames(1)


func _place_at(kind: String) -> void:
	_main._place(kind, _spot_for(kind))
	await _frames(2)
	if _main._plan != null:
		await _click(_button("Build here"))
	check_eq(_main.sim.buildings.back().kind, kind, "what was started")
	_main.open_building(_main.sim.buildings.back().id)
	await _frames(2)


## A number in the top bar.
func _count(what: String) -> int:
	return _main._hud._counts[what].text.to_int()


func _spot_for(kind: String) -> Vector2i:
	for away in range(4, 30):
		for along: int in [0, 4, -4, 8, -8] if away < 20 else range(-15, 16):
			var cell := _main.sim.map.landing - Vector2i(away, along)
			if Construction.placement_problem(_main.sim, kind, cell) == "":
				return cell
	check(false, "no room for a %s" % kind)
	return Vector2i.ZERO


func _shows_button(text: String) -> bool:
	for button: Button in _main._hud.find_children("*", "Button", true, false):
		if button.text == text and button.is_visible_in_tree():
			return true
	return false


func test_stores_and_jobs() -> void:
	_main = load("res://scenes/main.tscn").instantiate()
	_main.map_seed = 1
	root.add_child(_main)
	await _frames(3)
	_hold_still()
	var sim := _main.sim
	var hud := _main._hud
	var screen := root.get_visible_rect()
	_stock_up(sim)

	# Nothing needs the player yet, so the list of people opens on everyone.
	check_eq(hud._people_button.text, "People", "the People button")
	await _click(_button("People"))
	check(not hud.people._is_grouped() and hud.people._jobs.is_empty(), "it opened on jobs")
	await _click(_button("Jobs"))
	check(hud.people._nobody.visible, "someone has a job already")

	# Stores takes its place, and counts what there is.
	await _click(_button("Stores"))
	await _frames(2)
	check(hud.stores.visible and not hud.people.visible, "the two windows are on top of each other")
	check(screen.encloses(hud.stores.get_global_rect()), "the stores run off the screen")
	var goods := ""
	for label: Label in hud.stores._goods.find_children("*", "Label", true, false):
		goods += label.text + "\n"
	for wanted: String in ["Lumber", "Food", "Axes", "Copper", "60 pieces"]:
		check(goods.contains(wanted), "the goods don't mention '%s'" % wanted)
	check(not goods.contains("Seed corn"), "seed corn is given away")

	# A camp with nobody left to work it is on both lists, and the button says so.
	var plan := _free_spot(Defs.COOK_FIRE)
	var trees: Array[Vector2i] = []
	sim.apply_command({"type": "place_building", "kind": Defs.COOK_FIRE, "cell": plan, "workers": Crews.suggest_workers(sim, Construction.plan_building(sim, Defs.COOK_FIRE, plan)), "trees": trees})
	var fire := sim.buildings.back() as Building
	sim.apply_command({"type": "dev_finish", "id": fire.id})
	for id in sim.workers_at(fire.id):
		sim.settler_by_id(id).site = 0
	await _frames(2)
	check_eq(hud._people_button.text, "People", "the People button")
	await _click(_button("Buildings"))
	await _frames(2)
	check_eq(hud.stores.buildings.size(), sim.buildings.size(), "buildings listed")
	_look(Vector2i(20, 20))
	await _click(_middle(hud.stores.buildings[fire.id]["button"]))
	await _frames(2)
	check_eq(_main._selected, fire.id, "what clicking a building opened")
	check(_main._map.screen_at(fire.cell).distance_to(root.get_visible_rect().size / 2.0) < 3.0, "it didn't go to the building")
	check(hud.window.visible and not hud.stores.visible, "two windows are open at once")

	# People still opens on everyone, with the job that needs someone one click away.
	await _click(_button("People"))
	await _frames(2)
	check(not hud.people._is_grouped(), "it opened on jobs")
	await _click(_button("Jobs"))
	await _frames(2)
	check(not hud.stores.visible, "the stores are still open")
	check(hud.people._jobs.has(fire.id), "the fire isn't among the jobs")
	check_eq(hud.people._jobs[fire.id]["state"].text, "Needs people", "what the fire needs")
	await _click(_middle(hud.people._jobs[fire.id]["button"]))
	check_eq(_main._selected, fire.id, "what clicking a job opened")
	_main.queue_free()
	await _frames(2)


func test_the_desk_and_the_neighbors() -> void:
	_main = load("res://scenes/main.tscn").instantiate()
	_main.map_seed = 1
	root.add_child(_main)
	await _frames(3)
	_hold_still()
	var sim := _main.sim
	var desk := _main._hud.desk
	var explore := _main._hud.explore
	var screen := root.get_visible_rect()
	var ticked := func() -> Array:
		return Orders.current(sim).filter(func(order: int) -> bool:
			return desk._orders.get_child(Orders.current(sim).find(order)).get_child(0).texture == Widgets.icon("box_ticked")
		)

	# Nothing has been done yet, and the advisers leave the player in peace.
	await _click(_button("Desk"))
	await _frames(2)
	check_eq(ticked.call(), [], "orders met on the first day")
	for tab: String in ["Orders", "Standing", "Rules", "Advice"]:
		await _click(_button(tab))
		await _frames(2)
		check(screen.encloses(desk.get_global_rect()), "%s runs off the screen" % tab)
	var advice := "".join(desk._advice.map(func(each: Label) -> String: return each.text if each.is_visible_in_tree() else ""))
	check(advice.contains("Nothing to trouble you") and advice.contains("Pascoe"), "they say '%s'" % advice)
	check(not advice.contains("neighbors"), "they know of the neighbors already")

	# Looking around in Explore doesn't stop the clock.
	await _click(_button("Explore"))
	check(explore.visible and not _main._is_stopped(), "the clock stops for looking")
	await _click(_button("Neighbors"))
	await _frames(2)
	check(explore._strangers.is_visible_in_tree() and not explore._met.visible, "the neighbors are given away")
	await _click(_button("Reports"))
	await _frames(2)
	check_eq(explore._report_list.get_child_count(), 1, "reports before anyone has gone")
	await _click(_button("Expeditions"))
	await _click(_middle(explore._quests[0]["send"]))
	check(sim.parties.size() == 1 and not _main._is_stopped(), "nobody was sent, or the clock is stopped")

	# Once someone has been there, both tabs have something to show.
	sim.apply_command({"type": "dev_return"})
	await _frames(3)
	await _click(_button("Well met"))
	await _frames(2)
	await _click(_button("Very good"))
	await _frames(2)
	await _click(_button("Desk"))
	await _click(_button("Orders"))
	await _frames(2)
	check_eq(ticked.call(), [Orders.Order.COUNTRY] if Orders.current(sim).has(Orders.Order.COUNTRY) else [], "orders met after finding the town")
	await _click(_button("Explore"))
	await _click(_button("Reports"))
	await _frames(2)
	check_eq(explore._report_list.get_child_count(), 2, "lines for one report")
	check(explore._report_list.get_child(1).text.contains("met the Blackwater people"), "the report is '%s'" % explore._report_list.get_child(1).text)
	await _click(_button("Neighbors"))
	await _frames(2)
	check(explore._met.is_visible_in_tree(), "the neighbors aren't shown")
	check_eq(explore._about_neighbors().size(), 3, "facts before they have come to trade")
	sim.neighbors.arrive(sim.day())
	sim.neighbors.visit = 0
	check_eq(explore._about_neighbors().size(), 6, "facts after they have")
	check(screen.encloses(explore.get_global_rect()), "the window runs off the screen")
	_main.queue_free()
	await _frames(2)


func test_a_ship_comes_in() -> void:
	_main = load("res://scenes/main.tscn").instantiate()
	_main.map_seed = 1
	root.add_child(_main)
	await _frames(3)
	_hold_still()
	var sim := _main.sim
	var hud := _main._hud
	var screen := root.get_visible_rect()
	await _key(KEY_O)
	await _frames(2)
	check(hud.desk._ship.text.contains("expected between"), "the desk says '%s'" % hud.desk._ship.text)
	check(not _main._map.sea.ship.visible, "a ship is there from the start")
	_main.set_speed(1)
	sim.apply_command({"type": "dev_ship"})
	sim.tick()
	await _frames(3)
	check(_main._map.sea.ship.visible, "the ship isn't drawn")
	check(hud.news_text().contains("A sail!"), "the news is '%s'" % hud.news_text())

	# Everything stops for it, until its news has been read.
	sim.ship.ticks_left = 1
	await _frames(20)
	var letter := hud.evaluation
	check(letter.visible and not hud.ship.visible and _main._is_stopped(), "no letter came with it")
	check(screen.encloses(letter.panel.get_global_rect()), "the letter runs off the screen")
	var weighed := "\n".join(letter._matters.find_children("*", "Label", true, false).map(func(each: Label) -> String: return each.text))
	check(weighed.contains("3 of our orders not carried out") and weighed.contains("Nobody has died"), "it says '%s'" % weighed)
	await _key(KEY_ESCAPE)
	check(letter.visible, "Escape closed the letter")
	await _click(_button("Very good"))
	await _frames(2)
	check(not letter.visible, "the letter stayed open")
	check(hud.ship.visible and _main._is_stopped(), "nobody was told that it has landed")
	check(screen.encloses(hud.ship.panel.get_global_rect()), "its window runs off the screen")
	var told := "\n".join(hud.ship.find_children("*", "Label", true, false).map(func(each: Label) -> String: return each.text))
	for wanted: String in ["400 barrels of provisions", "20 new settlers", "Build a storehouse", "bundles of barrel staves", "a cooper with his tools"]:
		check(told.contains(wanted), "the window doesn't mention '%s'" % wanted)
	await _key(KEY_ESCAPE)
	check(hud.ship.visible and not hud.menu.visible, "Escape closed it")
	await _click(_button("Very good"))
	check(not hud.ship.visible and not _main._map.eye.locked, "the window stayed open")
	_main.set_speed(0)
	await _frames(3)
	check(not hud.ship.visible, "it was told twice")
	check_eq(_main._map.people.count(), 120, "people drawn")
	check(hud.desk._ship.text.contains("It sails in"), "the desk says '%s'" % hud.desk._ship.text)
	check_eq(hud.desk._orders.get_child_count(), Orders.LISTS[1].size(), "new orders on the desk")
	check(screen.encloses(hud.desk.get_global_rect()), "the desk runs off the screen")
	_main.queue_free()
	await _frames(2)


func test_the_first_supply() -> void:
	_main = load("res://scenes/main.tscn").instantiate()
	_main.place = Place.jamestown()
	_main.map_seed = 1
	root.add_child(_main)
	await _frames(3)
	_hold_still()
	var sim := _main.sim
	var hud := _main._hud
	var screen := root.get_visible_rect()
	_stock_up(sim)
	sim.tick_count = 227 * B.TICKS_PER_DAY
	while sim.ship.landings.is_empty():  # The one that brought them sails first.
		sim.apply_command({"type": "dev_ship"})
		sim.tick()
	_main.set_speed(1)
	await _frames(20)
	_main.set_speed(0)
	await _click(_button("Very good"))
	await _frames(2)
	var told := "\n".join(hud.ship.find_children("*", "Label", true, false).map(func(each: Label) -> String: return each.text))
	for wanted: String in ["The first supply", "Captain Newport", "She won't sail empty", "gold ore"]:
		check(told.contains(wanted), "the window doesn't mention '%s'" % wanted)
	check(screen.encloses(hud.ship.panel.get_global_rect()), "its window runs off the screen")
	await _click(_button("Very good"))
	await _key(KEY_O)
	await _frames(3)
	check(hud.desk._ship.text.contains("0 of 40 loads"), "the desk says '%s'" % hud.desk._ship.text)
	await _click(_middle(hud.desk.load_button))
	await _frames(3)
	check_eq(sim.ship.lumber, 5, "loads of lumber aboard")
	check(hud.desk._ship.text.contains("5 of 40 loads"), "then the desk says '%s'" % hud.desk._ship.text)
	await _key(KEY_O)

	# Three roofs close together. The first catches, and people can save one of the others.
	var row: Array[Building] = []
	var size := Defs.size_of(Defs.BUNKHOUSE)
	for cell in WorldMap.cells_in(Rect2i(sim.map.landing, Vector2i.ONE).grow(20)):
		var wall := range(3).map(func(i: int) -> Vector2i: return cell + Vector2i(0, size.y * i))
		if not row.is_empty() or not wall.all(func(at: Vector2i) -> bool: return Construction.placement_problem(sim, Defs.BUNKHOUSE, at) == ""):
			continue
		check(not Fire.jumps(Rect2i(cell, size), Rect2i(cell + Vector2i(0, size.y + 1), size)), "a raiders' fire jumps over a gap")
		for at: Vector2i in wall:
			row.append(Construction.add_building(sim, Defs.BUNKHOUSE, at))
			Construction.finish(sim, row[-1])
	check_eq(row.size(), 3, "bunkhouses in a row")
	for i in sim.settlers.size():
		sim.settlers[i].sick = 0 if i < B.FIRE_HANDS + 5 else 100
	Fire.start(sim, row[0])
	_main.set_speed(1)
	await _frames(20)
	check(hud.fire.visible and _main._is_stopped(), "nobody was told of the fire")
	check(screen.encloses(hud.fire.panel.get_global_rect()), "its window runs off the screen")
	check_eq(hud.fire.boxes.size(), 2, "roofs it could reach")
	await _key(KEY_ESCAPE)
	check(hud.fire.visible, "Escape closed it")
	var kept: int = hud.fire.chosen()[0]
	var other: int = hud.fire.boxes.keys().filter(func(id: int) -> bool: return id != kept)[0]
	check(hud.fire.boxes[other].disabled, "it lets them save more than they can")
	await _click(_middle(hud.fire.boxes[kept]))
	await _click(_middle(hud.fire.boxes[other]))
	check_eq(hud.fire.chosen(), [other], "what is ticked")
	await _click(_button("Go to it"))
	await _frames(2)
	check(not hud.fire.visible and not _main._map.eye.locked, "it stayed open")
	check_eq(sim.fire["saved"], [other], "what they save")
	_main.set_speed(0)
	for i in B.TICKS_PER_DAY * 3:
		sim.tick()
	await _frames(3)
	check(sim.building_by_id(other) != null, "what was saved burned")
	check(sim.building_by_id(row[0].id) == null, "the first still stands")
	check_eq(_main._map.buildings._ashes.size(), sim.ashes.size(), "burned ground drawn")
	check(hud.news_text().contains("burned itself out"), "the news is '%s'" % hud.news_text())

	# The Phoenix brings no letter, and changes no orders.
	while sim.ship.landings.size() < 2:
		sim.apply_command({"type": "dev_ship"})
		sim.tick()
	_main.set_speed(1)
	await _frames(20)
	check(hud.ship.visible and not hud.evaluation.visible, "she brought a letter")
	told = "\n".join(hud.ship.find_children("*", "Label", true, false).map(func(each: Label) -> String: return each.text))
	check(told.contains("Captain Nelson") and told.contains("Orders that still stand") and not told.contains("Your orders"), "her window says '%s'" % told)
	_main.queue_free()
	await _frames(2)


func test_the_cooperage_window() -> void:
	_main = load("res://scenes/main.tscn").instantiate()
	_main.map_seed = 1
	root.add_child(_main)
	await _frames(3)
	_hold_still()
	var sim := _main.sim
	sim.apply_command({"type": "dev_unlock", "on": true})
	sim.apply_command({"type": "dev_reveal"})
	for cell in WorldMap.cells_in(Rect2i(sim.map.landing, Vector2i.ONE).grow(10)):
		if Construction.placement_problem(sim, Defs.COOPERAGE, cell) == "":
			sim.apply_command({"type": "place_building", "kind": Defs.COOPERAGE, "cell": cell, "workers": [0, 1, 2] as Array[int], "trees": [] as Array[Vector2i]})
			break
	var house: Building = sim.buildings.back()
	sim.apply_command({"type": "dev_finish", "id": house.id})
	_main.open_building(house.id)
	await _frames(3)
	var said := "\n".join(_main._hud.window.find_children("*", "Label", true, false).map(func(each: Label) -> String: return each.text))
	for wanted: String in ["Cooperage", "in 1 store nearby", "0 bundles ready"]:
		check(said.contains(wanted), "the window doesn't mention '%s'" % wanted)
	_main.queue_free()
	await _frames(2)


func test_how_it_ends() -> void:
	_main = load("res://scenes/main.tscn").instantiate()
	_main.map_seed = 1
	root.add_child(_main)
	await _frames(3)
	_hold_still()
	var sim := _main.sim
	var hud := _main._hud
	var screen := root.get_visible_rect()

	# The desk says how things stand.
	await _click(_button("Desk"))
	await _click(_button("Standing"))
	await _frames(2)
	check_eq(hud.desk._thinks.text, "Undecided", "what London thinks on the first day")
	check(hud.desk._term.text.contains("14 May 1610"), "the desk says '%s'" % hud.desk._term.text)
	check(hud.desk._matters.get_child_count() >= 2, "nothing is weighed")
	check(screen.encloses(hud.desk.get_global_rect()), "the desk runs off the screen")
	sim.apply_command({"type": "dev_reputation", "reputation": 5})
	await _frames(2)
	check(hud.desk._would_be.text.contains("send for you"), "the desk says '%s'" % hud.desk._would_be.text)

	# Recalled: a letter, and then the end. Time stands still after that.
	sim.apply_command({"type": "dev_ship"})
	sim.tick()
	sim.ship.ticks_left = 1
	_main.set_speed(8)
	await _frames(20)
	check(hud.evaluation.visible and hud.evaluation._opening.text.contains("come home"), "the letter says '%s'" % hud.evaluation._opening.text)
	await _click(_button("Very good"))
	await _frames(2)
	check(hud.ending.visible and hud.ending._title.text.contains("recalled"), "the game didn't say it is over")
	check(screen.encloses(hud.ending.panel.get_global_rect()), "the ending runs off the screen")
	await _click(_button("Look around"))
	var ticks := sim.tick_count
	await _frames(20)
	check(not hud.ending.visible and sim.tick_count == ticks, "time goes on after being recalled")
	_main.queue_free()
	await _frames(2)

	# The end of the term, and playing on.
	_main = load("res://scenes/main.tscn").instantiate()
	_main.map_seed = 1
	root.add_child(_main)
	await _frames(3)
	_hold_still()
	sim = _main.sim
	hud = _main._hud
	sim.apply_command({"type": "dev_term"})
	_main.skip_days(1)
	await _frames(2)
	check(hud.evaluation.visible and hud.evaluation._opening.text.begins_with("Your three years"), "no letter at the end of the term")
	await _click(_button("Very good"))
	await _frames(2)
	check(hud.ending.visible and _shows_button("Play on"), "the player can't go on")
	await _click(_button("Play on"))
	ticks = sim.tick_count
	_main.skip_days(1)
	check(sim.tick_count > ticks and not hud.ending.visible, "the game can't go on")
	_main.queue_free()
	await _frames(2)


func test_saving_and_loading() -> void:
	var players := Saves.folder
	Saves.folder = "user://test_saves"
	for slot: String in [Saves.SAVED, Saves.AUTO]:
		DirAccess.remove_absolute(Saves._path(slot))
	_main = load("res://scenes/main.tscn").instantiate()
	_main.map_seed = 1
	root.add_child(_main)
	await _frames(3)
	var menu := _main._hud.menu
	var sim := _main.sim
	_main.set_speed(1)

	# Escape opens the menu when there is nothing else to leave, and the game waits.
	await _key(KEY_ESCAPE)
	check(menu.visible and _main._is_stopped(), "the menu didn't stop the game")
	check(menu._loads[Saves.SAVED].disabled and menu._loads[Saves.AUTO].disabled, "there is something to load")
	await _key(KEY_ESCAPE)
	check(not menu.visible and not _main._is_stopped(), "the menu didn't close")
	_main.set_speed(0)

	# With a report that has been read, which shouldn't be shown again.
	_stock_up(sim)
	_main.skip_days(3)
	sim.reports.append({
		"goal": 0, "went": 12, "back": 11, "lost": ["Tom Pike"], "fish": 0, "end": true, "turned": 0, "regard": 5, "day": 2, "days": 9, "seen": 500,
	})
	_main._reports_read = 1
	await _click(_button("Menu"))
	await _click(_button("Save"))
	check(not menu.visible and _main._hud._hint.text == "Saved.", "it says '%s'" % _main._hud._hint.text)
	var kept := sim.to_json()
	check_eq(Saves.describe(Saves.SAVED)["text"], "17 May 1607, 100 people", "what the save says")

	# Going on and then loading goes back, after asking.
	_main.skip_days(2)
	check(sim.to_json() != kept, "nothing happened in two days")
	await _click(_button("Menu"))
	await _click(_middle(menu._loads[Saves.SAVED]))
	check(menu._question.visible and menu.visible, "it loaded without asking")
	await _key(KEY_ESCAPE)
	check(menu.visible and not menu._question.visible, "Escape didn't go back from the question")
	await _click(_middle(menu._loads[Saves.SAVED]))
	await _click(_button("Load it"))
	await _swapped()
	check(_main.sim != sim, "the old game is still running")
	check(_main.sim.to_json() == kept, "the loaded game isn't the one that was saved")
	check(not _main._hud.report.visible and not _main._hud.messages.visible, "old news is told again")
	check_eq(_main._map.people.count(), 100, "people drawn after loading")
	_main.skip_days(2)
	await _frames(2)
	check_eq(_main.sim.day(), 5, "the day after going on")

	# Only a real game saves itself, at the start of a month.
	_main.skip_days(40)
	check(Saves.describe(Saves.AUTO).is_empty(), "a test saved itself")
	current_scene = _main
	_main.sim.tick_count = 18 * B.TICKS_PER_DAY
	_main._autosave()
	current_scene = null
	check(String(Saves.describe(Saves.AUTO)["text"]).begins_with("1 June 1607"), "the autosave is '%s'" % Saves.describe(Saves.AUTO)["text"])

	# Another colony doesn't replace the saved one without asking.
	await _click(_button("Menu"))
	await _click(_button("Start again"))
	await _click(_button("Start again"))
	await _swapped()
	check_eq(_main.sim.tick_count, 0, "the new colony's first tick")
	await _click(_button("Menu"))
	await _click(_button("Save"))
	check(_main._hud.menu._question.visible, "it replaced another colony without asking")
	await _click(_button("Back"))
	check_eq(Saves.describe(Saves.SAVED)["text"], "17 May 1607, 100 people", "the save after backing out")

	# Games from other versions, and broken ones, are refused.
	var file := FileAccess.open(Saves._path(Saves.SAVED), FileAccess.WRITE)
	file.store_line(JSON.stringify({"version": 1, "colony": "1", "day": 3, "people": 9}))
	file.close()
	check(not Saves.describe(Saves.SAVED)["fits"] and Saves.read(Saves.SAVED).is_empty(), "an old game was accepted")
	file = FileAccess.open(Saves._path(Saves.SAVED), FileAccess.WRITE)
	file.store_line("nonsense")
	file.close()
	check(Saves.describe(Saves.SAVED).is_empty() and Saves.read(Saves.SAVED).is_empty(), "nonsense was accepted")
	for slot: String in [Saves.SAVED, Saves.AUTO]:
		DirAccess.remove_absolute(Saves._path(slot))
	Saves.folder = players
	_main.queue_free()
	await _frames(2)


## Waits for another game to take this one's place.
func _swapped() -> void:
	await _frames(4)
	for child in root.get_children():
		if child is Main and not child.is_queued_for_deletion():
			_main = child
	_hold_still()


func test_the_overview_map() -> void:
	_main = load("res://scenes/main.tscn").instantiate()
	_main.map_seed = 1
	root.add_child(_main)
	await _frames(3)
	_hold_still()
	var overview := _main._hud.overview
	check(overview.is_visible_in_tree() and not overview.needs.visible, "the map isn't there, or has buttons for what nobody needs here")
	var canvas := overview._canvas
	check(root.get_visible_rect().encloses(overview.get_global_rect()), "the overview runs off the screen")
	for cell: Vector2i in [_main.sim.map.landing, Vector2i(20, 60), Vector2i(50, 12)]:
		await _click(canvas.get_global_rect().position + overview._to_canvas(cell))
		await _frames(2)
		var gap := _main._map.eye.at_sea_level().distance_to(cell)
		check(gap < 8.0, "clicking %s looked %.0f away from it" % [cell, gap])
		check(overview._view.has_point(overview._to_canvas(cell)), "the frame on the overview doesn't cover %s" % cell)
	# It turns with the view, and the buttons on it turn both.
	var before: Vector2 = overview._to_canvas(Vector2i(20, 60))
	await _click(_button("↺"))
	await create_timer(0.6).timeout
	check(overview._to_canvas(Vector2i(20, 60)).distance_to(before) > 20.0, "the overview didn't turn")
	await _click(canvas.get_global_rect().position + overview._to_canvas(Vector2i(50, 60)))
	await _frames(2)
	check(_main._map.eye.at_sea_level().distance_to(Vector2(50, 60)) < 8.0, "clicking it when turned looks somewhere else")
	await _key(KEY_Q)
	await create_timer(0.6).timeout
	check(overview._to_canvas(Vector2i(20, 60)).distance_to(before) < 1.0, "the key didn't turn it back")
	# Felled trees disappear from it.
	var tree: Vector2i = _main.sim.map.trees.keys()[0]
	var count := overview._drawn_trees.size()
	check_eq(count, _main.sim.map.trees.size(), "trees on the overview")
	_main.sim.map.fell_tree(tree)
	await create_timer(0.7).timeout
	check(not overview._drawn_trees.has(tree), "a felled tree is still on the overview")
	check_eq(_main._selected, 0, "clicking the overview picked something behind it")
	_main.queue_free()
	await _frames(2)


func _play(map_seed: int) -> void:
	_main = load("res://scenes/main.tscn").instantiate()
	_main.map_seed = map_seed
	root.add_child(_main)
	await _frames(3)
	_hold_still()
	var sim := _main.sim
	_stock_up(sim)

	# The game opens paused, and Space starts the clock.
	check_eq(sim.tick_count, 0, "ticks while paused")
	await _key(KEY_SPACE)
	await _frames(40)
	check(sim.tick_count > 0, "Space didn't start the clock")
	await _key(KEY_SPACE)
	var stopped := sim.tick_count
	await _frames(20)
	check_eq(sim.tick_count, stopped, "ticks after pausing again")

	# Placing a lumber camp starts it with the best people, and goes on to its trees.
	_look(sim.map.landing - Vector2i(12, 0))
	await _frames(2)
	var plan := Construction.plan_building(sim, Defs.LUMBER_CAMP, _free_spot(Defs.LUMBER_CAMP))
	var best := Crews.suggest_workers(sim, plan)
	var spot := await _build(Defs.LUMBER_CAMP)
	if sim.buildings.size() != 2:
		_main.queue_free()
		return
	var camp: Building = sim.buildings.back()
	check_eq([camp.kind, camp.cell], [Defs.LUMBER_CAMP, spot], "what was started")
	var there := sim.workers_at(camp.id)
	best.sort()
	there.sort()
	check_eq(there, best, "who was picked to start with")
	for id in there:
		check_eq(sim.settler_by_id(id).skill, B.Skill.WOODSMAN, "skill of who was picked")
	var corner := _woods(Vector2i(6, 5))
	var box := Rect2i(corner, Vector2i(6, 5))
	sim.apply_command({"type": "mark_trees", "camp": camp.id, "rect": box, "marked": true})
	check(Woodcutting.marked_count(sim, camp.id) > 0, "no trees for the camp")

	# The player can choose other people, or back out of it.
	await _click(_button("Choose workers"))
	await _click(_row(0))
	await _click(_button("Back"))
	check_eq(sim.workers_at(camp.id).size(), 5, "people after backing out")
	await _click(_button("Choose workers"))
	await _click(_row(0))
	check(not _button_named("Use 4 people").disabled, "a camp can't be left one short by choice")
	await _click(_row(5))
	await _click(_button("Use 5 people"))
	var swapped := sim.workers_at(camp.id)
	check(swapped.size() == 5 and swapped != there, "swapping one person gave %s" % [swapped])
	check_eq(_main._tool, Hud.Tool.LOOK, "tool after choosing people")
	_main.open_building(camp.id)
	await _frames(2)
	# Its trees are only marked while it is being looked at.
	var forest := _main._map.forest
	await _frames(2)
	check_eq(forest.marked.size(), Woodcutting.marked_count(sim, camp.id), "marks with the camp selected")
	_main.open_building(0)
	await _frames(2)
	check_eq(forest.marked.size(), 0, "marks with nothing selected")

	# A second camp asks for none until it is up.
	await _build(Defs.LUMBER_CAMP)
	check(not Woodcutting.needs_trees(sim, sim.buildings.back()), "it asks for trees before it is there")

	# A storehouse: pick people by name, and be held to the limits.
	await _build(Defs.STOREHOUSE)
	var store: Building = sim.buildings.back()
	check_eq(store.kind, Defs.STOREHOUSE, "what was built")
	check_eq(sim.workers_at(store.id).size(), 40, "people at the storehouse")
	await _click(_button("Choose workers"))
	check(not _button_named("Use 40 people").disabled, "forty should be ticked")
	await _click(_button("Untick all"))
	await _click(_button("Back"))
	check_eq(sim.workers_at(store.id).size(), 40, "people after unticking them and backing out")

	# Clicking away closes the window. Any part of the building you can see
	# brings it back.
	await _click(_on_screen(_open_ground()))
	check_eq(_main._selected, 0, "shown after clicking open ground")
	check(not _main._hud.window.visible, "the window is still open")
	await _click(_on_screen(store.cell + Vector2i(2, 0)))
	check_eq(_main._selected, store.id, "shown after clicking the site")
	check(_main._hud.window.visible, "the window didn't open")
	_main.open_building(0)
	store.done = true
	var view := _main._map.eye.focus
	_look(store.cell)
	await _frames(3)
	var roof := _main._map.eye.unproject_position(_main._map.buildings.middle_of(store.rect()) + Vector3.UP * 1.4)
	check(sim.building_at(_main._map.cell_at(roof)) != store, "the roof point is over its own ground")
	await _click(roof)
	check_eq(_main._selected, store.id, "shown after clicking the roof")

	# Trees in the way don't stop a click. The building shows through them, and so does
	# anyone behind them.
	_main.open_building(0)
	var real := sim.map.trees.duplicate()
	for cell in WorldMap.cells_in(store.rect().grow(4)):
		if not store.rect().has_point(cell):
			sim.map.trees[cell] = 0
	sim.revision += 1
	await _frames(2)
	await _click(roof)
	check_eq(_main._selected, store.id, "shown after clicking through trees")
	await _frames(2)
	var view_of := _main._map.buildings
	check(view_of.drawn[store.id].body.material_overlay == view_of._chosen, "the building doesn't show through the trees")
	# Whoever clicks the same spot again means what is behind it, and then the first again.
	var behind := Building.new()
	behind.id = 9000
	behind.kind = Defs.STOREHOUSE
	behind.done = true
	behind.cell = store.cell - Vector2i((_main._map.eye.toward() * 2.4).round())
	sim.buildings.append(behind)
	sim.revision += 1
	await _frames(40)  # Until the camera stands still.
	var low := roof
	for cell in WorldMap.cells_in(Rect2i(-20, -20, 40, 40)):  # Somewhere on the roof of one with a part of the other behind it.
		if [Vector2.ZERO, Vector2(5, 0), Vector2(-5, 0), Vector2(0, 5), Vector2(0, -5)].all(func(aside: Vector2) -> bool: return _main._map.buildings_at(sim, roof + Vector2(cell * 6) + aside) == ([store, behind] as Array[Building])):
			low = roof + Vector2(cell * 6)
			break
	check_eq(_main._map.buildings_at(sim, low), [store, behind] as Array[Building], "what is there, the nearest first")
	_main.open_building(0)
	for expected in [store.id, behind.id, store.id]:
		await _click(low)
		check_eq(_main._selected, expected, "shown after one more click on the same spot, %s with %s there, signs %d" % [low, _main._map.buildings_at(sim, low).map(func(each: Building) -> int: return each.id), _main._map.sign_clicked(low)])
	_main.open_building(behind.id)
	await _frames(20)
	check(view_of.drawn[store.id].faint > 0.0 and view_of.drawn[behind.id].faint == 0.0, "what hides it doesn't fade")
	sim.buildings.erase(behind)
	sim.revision += 1
	_main.open_building(store.id)
	await _frames(2)
	var people := _main._map.people
	check(people._may_be_hidden(Vector2(store.cell)), "nothing hides someone in the woods")
	sim.map.trees = real
	sim.revision += 1
	store.done = false
	_main._map.eye.focus = view
	await _frames(3)

	# Change who is there, then back out without changing anything.
	await _click(_button("Choose workers"))
	await _click(_row(0))
	await _click(_button("Back"))
	check_eq(sim.workers_at(store.id).size(), 40, "people after backing out")
	await _click(_button("Choose workers"))
	await _click(_button("Untick all"))
	await _click(_button("Send everyone home"))
	check_eq(sim.workers_at(store.id).size(), 0, "people after sending them home")

	# Closing the window on the list of people must not leave the clock stopped.
	await _click(_button("Choose workers"))
	await _click(_button("×"))
	await _key(KEY_SPACE)
	await _frames(40)
	check(sim.tick_count > stopped, "the clock is stuck")
	await _key(KEY_SPACE)
	check_eq(_main._speed, 0, "the speed once stopped with Space")
	await _key(KEY_QUOTELEFT)
	check(_main._speed > 0, "~ didn't start the clock")
	await _key(KEY_QUOTELEFT)
	check_eq(_main._speed, 0, "the speed once stopped with ~")

	# The window can be dragged, but not off the screen.
	_main.open_building(store.id)
	await _frames(2)
	var window := _main._hud.window
	var bar := window.position + Vector2(60, 22)
	var was := window.position
	await _drag(bar, bar + Vector2(-200, 90))
	check_eq(window.position, was + Vector2(-200, 90), "the window after dragging it")
	bar = window.position + Vector2(60, 22)
	await _drag(bar, Vector2(-900, -900))
	var screen := root.get_visible_rect()
	check(screen.encloses(window.get_global_rect()), "the window went off the screen")

	# Abandon everything that isn't finished.
	for i in 3:
		_main.open_building(sim.buildings.back().id)
		await _frames(2)
		await _click(_button("Cancel construction"))
		check(not window.visible, "the window is open on an abandoned site")
	check_eq(sim.buildings.size(), 1, "buildings after abandoning them")
	check_eq(sim.idle_count(), 100, "idle after abandoning them")
	check(sim.map.marked.is_empty(), "trees are still marked")
	_main.queue_free()
	await _frames(2)


func _frames(count: int) -> void:
	for i in count:
		await process_frame


func _key(code: Key) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = pressed
		root.push_input(event, true)
		await process_frame


func _click(at: Vector2) -> void:
	await _drag(at, at)


func _drag(from: Vector2, to: Vector2) -> void:
	await _move(from)
	_press(from, true)
	await process_frame
	await _move(to)
	_press(to, false)
	await _frames(2)


func _move(to: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.position = to
	event.global_position = to
	event.shift_pressed = Input.is_key_pressed(KEY_SHIFT)
	root.push_input(event, true)
	await process_frame


func _wheel(at: Vector2, way: MouseButton) -> void:
	await _move(at)
	for pressed: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = way
		event.pressed = pressed
		event.position = at
		event.global_position = at
		root.push_input(event, true)
	await process_frame


func _press(at: Vector2, pressed: bool, is_second := false) -> void:
	var event := InputEventMouseButton.new()
	event.double_click = is_second
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = pressed
	event.position = at
	event.global_position = at
	event.shift_pressed = Input.is_key_pressed(KEY_SHIFT)
	root.push_input(event, true)


## A spot for a building that is on screen and clear of the panels.
func _free_spot(kind: String, avoid := Vector2i(-1, -1)) -> Vector2i:
	var screen := root.get_visible_rect().size
	var open := Rect2(Vector2(290, 80), screen - Vector2(290 + 530, 80 + 80))
	for cell in WorldMap.cells_in(Rect2i(0, 0, WorldMap.SIZE, WorldMap.SIZE)):
		var middle := cell + Vector2i(1, 1)
		if open.has_point(_on_screen(middle)) and _main._map.cell_at(_on_screen(middle)) == middle:
			if cell != avoid and Construction.placement_problem(_main.sim, kind, cell) == "":
				return cell
	var elsewhere := _spot_for(kind)
	_look(elsewhere)
	return elsewhere


## The first corner of an area on screen with some trees in it.
func _woods(size: Vector2i) -> Vector2i:
	var screen := root.get_visible_rect().size
	var open := Rect2(Vector2(290, 80), screen - Vector2(290 + 530, 80 + 80))
	for cell in WorldMap.cells_in(Rect2i(_main.sim.map.landing - Vector2i(30, 20), Vector2i(30, 40))):
		if open.has_point(_on_screen(cell)) and open.has_point(_on_screen(cell + size - Vector2i.ONE)):
			if Woodcutting.trees_for(_main.sim, null, Rect2i(cell, size)).size() >= 5:
				return cell
	for away in range(14, 40):  # Or else goes to look at some.
		var cell := _main.sim.map.landing - Vector2i(away, 0)
		if Woodcutting.trees_for(_main.sim, null, Rect2i(cell, size)).size() >= 5:
			_look(cell + size / 2)
			return cell
	check(false, "no woods to be found")
	return Vector2i.ZERO


## Somewhere on screen that is well away from every building.
func _open_ground() -> Vector2i:
	var screen := root.get_visible_rect().size
	var open := Rect2(Vector2(290, 80), screen - Vector2(290 + 530, 80 + 80))
	for cell in WorldMap.cells_in(Rect2i(0, 0, WorldMap.SIZE, WorldMap.SIZE)):
		if open.has_point(_on_screen(cell)) and _main.sim.buildings.all(func(other: Building) -> bool:
			return WorldMap.distance(other.cell, cell) > 6.0
		):
			return cell
	check(false, "no open ground on screen")
	return Vector2i.ZERO


## Has the open Build window describe a kind of building.
func _describe(kind: String) -> void:
	var build := _main._hud.build
	await _click(_middle(build.tabs[build.TAB_OF[kind]]))  # Its tab first.
	await _frames(2)
	build._strip.ensure_control_visible(build.tiles[kind]["button"])  # Scrolled to, like a player would.
	await _frames(2)
	await _click(_middle(build.tiles[kind]["button"]))
	await _frames(2)
	check(build._strip.get_global_rect().encloses(build.tiles[kind]["button"].get_global_rect()), "a %s is only partly in sight once chosen" % kind)


## Opens the Build window, chooses a kind of building and presses Build.
func _pick(kind: String) -> void:
	if not _main._hud.build.visible:
		await _click(_button("Build"))
	await _describe(kind)
	await _click(_middle(_main._hud.build.build_button))
	check(_main._tool == Hud.Tool.BUILD and not _main._hud.build.visible, "Build didn't go on to placing a %s" % kind)


## Builds one the way a player would, on a spot that is on screen. Returns where it went.
func _build(kind: String) -> Vector2i:
	await _pick(kind)
	var spot := _free_spot(kind)
	await _click(_on_screen(spot + Vector2i(1, 1)))
	await _frames(2)
	if _main._plan != null:
		await _click(_button("Build here"))
	check_eq(_main.sim.buildings.back().kind, kind, "what was started")
	check(not _main._hud.window.visible and _main._tool == Hud.Tool.LOOK, "the window stays open once a %s is started" % kind)
	_main.open_building(_main.sim.buildings.back().id)
	await _frames(2)
	return spot


## The middle of a visible button with this text, or text that starts this way.
func _button(text: String, starts := false) -> Vector2:
	var found := _button_named(text, starts)
	return found.get_global_rect().get_center() if found != null else Vector2.ZERO


## Clicks a button on the dev panel, which may have to be scrolled to.
func _press_dev(text: String) -> void:
	_main._hud.dev._scroll.ensure_control_visible(_button_named(text))
	await _frames(2)
	await _click(_button(text))


func _button_named(text: String, starts := false) -> Button:
	for button: Button in _main._hud.find_children("*", "Button", true, false):
		var matches := button.text.begins_with(text + "\n") if starts else button.text == text
		if matches and button.is_visible_in_tree():
			return button
	check(false, "no button says '%s'" % text)
	return null


## The middle of one of the rows showing in the roster.
func _row(index: int) -> Vector2:
	for row: Button in _main._hud.window._roster._list.get_children():
		if row.visible:
			if index == 0:
				return row.get_global_rect().get_center()
			index -= 1
	check(false, "the roster is too short")
	return Vector2.ZERO


func _on_screen(cell: Vector2i) -> Vector2:
	return _main._map.screen_at(cell)


## Puts a place in the middle of the screen.
func _look(cell: Vector2i) -> void:
	_main._map.eye.look_at_place(cell)


## With no real mouse, it seems to sit in the corner and scroll the map. Also draws back
## a little, to have room to build.
func _hold_still() -> void:
	_main._map.eye.edge_pans = false
	_main._map.eye.look(_main._map.eye.focus, 3, 0)


## A storehouse, near enough to the landing place, without waiting for one.
func _give_storehouse(sim: Colony) -> void:
	for cell in WorldMap.cells_in(Rect2i(sim.map.landing, Vector2i.ONE).grow(24)):
		if Construction.placement_problem(sim, Defs.STOREHOUSE, cell) == "":
			sim.apply_command({"type": "dev_finish", "id": Construction.add_building(sim, Defs.STOREHOUSE, cell).id})
			return
	check(false, "there is no room for a storehouse")
