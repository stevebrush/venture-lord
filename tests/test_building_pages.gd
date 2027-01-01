extends "res://tests/test_colony.gd"
## The pages of a building's window where people choose their own work, what is counted for them, and huts and brick walls.

const BarsView := preload("res://scripts/view/map/bars_view.gd")
const Asks := preload("res://scripts/view/asks.gd")
const Choosing := preload("res://scripts/sim/choosing.gd")
const Signs := preload("res://scripts/view/map/signs.gd")
const BuildingWindow := preload("res://scripts/view/building_window.gd")
const Cards := preload("res://scripts/sim/cards.gd")
const Clapboard := preload("res://scripts/sim/clapboard.gd")
const Crop := preload("res://scripts/sim/crop.gd")
const Crops := preload("res://scripts/sim/crops.gd")
const Dismantling := preload("res://scripts/sim/dismantling.gd")
const Fire := preload("res://scripts/sim/fire.gd")
const Needs := preload("res://scripts/sim/needs.gd")
const PeoplePage := preload("res://scripts/view/people_page.gd")
const UpgradeStrip := preload("res://scripts/view/upgrade_strip.gd")
const Tally := preload("res://scripts/sim/tally.gd")
const Winter := preload("res://scripts/sim/winter.gd")
const Water := preload("res://scripts/sim/water.gd")

const Tab := BuildingWindow.Tab


func _runs(method_name: String) -> bool:
	return method_name.begins_with("test_pages_")


func _with(kinds: Array[String]) -> Colony:
	var sim := _colony()
	sim.unlock_all = true
	sim.picks_work = true
	sim.needs_off = false
	sim.apply_command({"type": "dev_stock", "good": B.Good.TIMBER, "count": 300})
	for i in kinds.size():
		_place(sim, sim.map.landing + sim.map.inland() * (6 + i * 6), kinds[i])
	sim.apply_command({"type": "dev_finish", "id": 0})
	return sim


func _of(sim: Colony, kind: String) -> Building:
	return sim.buildings.filter(func(each: Building) -> bool: return each.kind == kind)[0]


func _window(sim: Colony, building: Building) -> BuildingWindow:
	var window := BuildingWindow.new()
	root.add_child(window)
	window.show()
	window.show_building(sim, building)
	window.refresh()
	return window


func _shown(window: BuildingWindow) -> Array:
	return window._tabs.keys().filter(func(tab: int) -> bool: return window._tabs[tab].visible)


func test_pages_huts() -> void:
	var hut: Dictionary = Defs.DEFS[Defs.HUT]
	var bunkhouse: Dictionary = Defs.DEFS[Defs.BUNKHOUSE]
	check(hut["timber"] * bunkhouse["homes"] > bunkhouse["timber"] * hut["homes"], "a hut is no dearer for each person")
	check_eq(Needs.REST_IN[Defs.HUT], Needs.REST_IN[Defs.BUNKHOUSE], "how well they sleep")
	var sim := _with([Defs.HUT, Defs.WORKSHOP])
	var home := _of(sim, Defs.HUT)
	check_eq(home.homes(), 8, "beds")
	var mud := Winter.burns(home, 250, false)
	for walls: Array in [["clapboard", Clapboard.BOARDS], ["brick", Clapboard.BRICKS]]:
		var had := sim.total_stored(B.Good.TIMBER)
		check_eq(sim.apply_command({"type": "board_walls", "id": home.id, "on": true}), "", "beginning with %s" % walls[0])
		check_eq(had - sim.total_stored(B.Good.TIMBER), walls[1][Defs.HUT], "the lumber for %s" % walls[0])
		_run_until(sim, func() -> bool: return not home.boarding, 40)
		check_eq([home.boarded, home.bricked], [true, walls[0] == "brick"], "the walls after %s" % walls[0])
	check(not Clapboard.may_board(sim, home), "there is something better than brick")
	check(not Fire.can_burn(home), "brick burns")
	check(absi(Winter.burns(home, 250, false) * 2 - mud) <= 2, "it burns %d and not half of %d" % [Winter.burns(home, 250, false), mud])
	check_eq(Dismantling.lumber_back(home), hut["timber"] / 2 + Clapboard.BOARDS[Defs.HUT] / 2, "lumber back")


func test_pages_brick_takes_a_mason() -> void:
	var sim := _with([Defs.BUNKHOUSE, Defs.WORKSHOP])
	var home := _of(sim, Defs.BUNKHOUSE)
	home.boarded = true
	sim.unlock_all = false
	check(not Clapboard.may_board(sim, home), "nobody knows how to lay bricks")
	sim.cards.append(Cards.Card.MASON)
	check(Clapboard.may_board(sim, home), "the mason doesn't")


func test_pages_count() -> void:
	var sim := _with([Defs.COOK_FIRE, Defs.LUMBER_CAMP])
	var fire := _of(sim, Defs.COOK_FIRE)
	var camp := _of(sim, Defs.LUMBER_CAMP)
	var cut := sim.loads_cut
	_run(sim, 6)
	check(Tally.of(fire, Tally.What.MEALS, Tally.When.EVER) > 0 and Tally.of(fire, Tally.What.FOOD, Tally.When.EVER) > 0, "no meals are counted")
	check_eq(Tally.of(camp, Tally.What.LUMBER, Tally.When.EVER), sim.loads_cut - cut, "lumber cut")
	check(not fire.guests.is_empty() and fire.guests.size() <= Tally.GUESTS, "%d who ate there" % fire.guests.size())
	check(Tally.fullness(fire, Tally.When.THIS_MONTH) > 0, "nobody was ever seen cooking")
	var before := Tally.of(camp, Tally.What.LUMBER, Tally.When.EVER)
	_run(sim, 30)
	check(Tally.of(camp, Tally.What.LUMBER, Tally.When.LAST_MONTH) >= before, "last month")
	check(Tally.of(camp, Tally.What.LUMBER, Tally.When.THIS_MONTH) < Tally.of(camp, Tally.What.LUMBER, Tally.When.EVER), "this month")
	var again := Building.new()
	again.from_dict(JSON.parse_string(JSON.stringify(camp.to_dict())))
	check_eq([again.tally, again.guests], [camp.tally, camp.guests], "what is saved")


func test_pages_in_the_window() -> void:
	var sim := _with([Defs.COOK_FIRE, Defs.BUNKHOUSE, Defs.WORKSHOP, Defs.STOREHOUSE])
	_run(sim, 3)
	var window := _window(sim, _of(sim, Defs.BUNKHOUSE))
	check_eq(_shown(window), [Tab.OVERVIEW, Tab.PEOPLE, Tab.OUTPUT, Tab.UPKEEP], "pages of a bunkhouse")
	check(window._about.visible, "it doesn't say what it is")
	check(window.upgrades.visible and window.upgrades.buttons["Clapboard walls"].visible, "the walls aren't among the upgrades")
	sim.buildings[0].add(B.Good.TIMBER, 100)
	window.ordered.connect(sim.apply_command)
	window.refresh()
	# With a real click: the window is brought up to date while the button is down, which mustn't undo it.
	for i in 3:
		await process_frame
	var at := window.upgrades.buttons["Clapboard walls"].get_global_rect().get_center()
	for is_down: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = is_down
		event.position = at
		event.global_position = at
		root.push_input(event, true)
		window.refresh()
	window.refresh()
	check(_of(sim, Defs.BUNKHOUSE).boarding and not window.upgrades.buttons["Clapboard walls"].visible and window.upgrades.bars["Clapboard walls"].get_parent().visible, "no bar in its place")
	window._tab = Tab.PEOPLE
	window.refresh()
	check(window._people._who.rows.has("Living here"), "nobody lives there: %s" % [window._people._who.rows.keys()])
	var shown: Array[int] = []
	window.person_shown.connect(func(id: int) -> void: shown.append(id))
	for i in 2:
		window._people._who.chosen.emit("Living here")
	check(shown.size() == 2 and shown[0] != shown[1], "a click doesn't go on to the next")
	window._tab = Tab.SETTINGS
	window.show_building(sim, _of(sim, Defs.STOREHOUSE))
	window.refresh()
	check_eq(_shown(window), [Tab.OVERVIEW, Tab.OUTPUT, Tab.UPKEEP], "pages of a storehouse")
	window.show_building(sim, _of(sim, Defs.COOK_FIRE))
	window._tab = Tab.SETTINGS
	window.refresh()
	check_eq(_shown(window), [Tab.OVERVIEW, Tab.SETTINGS, Tab.PEOPLE, Tab.OUTPUT, Tab.UPKEEP], "pages of a cook fire")
	check(window._staffed.visible, "nowhere to say how many may cook")
	window.show_building(sim, sim.buildings[0])
	window.refresh()
	check(not _shown(window).has(Tab.PEOPLE) and not _shown(window).has(Tab.UPKEEP), "pages of the landing place: %s" % [_shown(window)])
	window.queue_free()


func test_pages_for_every_kind() -> void:
	var sim := _with([])
	var window: BuildingWindow = null
	for kind: String in Defs.DEFS:
		if kind in Defs.NOT_THERE or kind in [Defs.LANDING, Defs.PALISADE, Defs.BULWARK]:
			continue
		var building := Building.new()
		building.id = 900 + sim.buildings.size()
		building.kind = kind
		building.cell = sim.map.landing + sim.map.inland() * 10
		building.done = true
		if building.is_field() or kind == Defs.HOMESTEAD:
			building.crop = Crop.new()
		sim.buildings.append(building)
		if window == null:
			window = _window(sim, building)
		window.show_building(sim, building)
		for tab in Tab.values():
			window._tab = tab
			window.refresh()
			check(window._tabs[Tab.OVERVIEW].visible or _shown(window).is_empty() or window._tab == tab, "%s" % kind)
	window.queue_free()


func test_pages_dot_for_a_field() -> void:
	var sim := _with([Defs.FIELD])
	sim.seeds[Crops.Kind.MAIZE] = 2
	var field := _of(sim, Defs.FIELD)
	var window := _window(sim, field)
	check(window._tab_dots[Tab.SETTINGS].visible, "nothing says that it wants a crop")
	window.turn_to_need()
	check(window._tab == Tab.SETTINGS and window._buttons["Plant seeds"].visible, "a sign doesn't lead to the seeds")
	window.queue_free()


## What it says changes from tick to tick, but the window mustn't jump about.
func test_pages_keep_their_height() -> void:
	var sim := _with([Defs.COOK_FIRE, Defs.STOREHOUSE, Defs.LUMBER_CAMP, Defs.WORKSHOP])
	_run(sim, 3)
	for kind: String in [Defs.COOK_FIRE, Defs.STOREHOUSE, Defs.LUMBER_CAMP, Defs.WORKSHOP]:
		var window := _window(sim, _of(sim, kind))
		for i in 10:
			window.refresh()
			await process_frame
		var before := window.size.y
		var shrank := 0
		for i in 40:
			for each in 20:
				sim.tick()
			window.refresh()
			await process_frame
			shrank += int(window.size.y < before)
			before = window.size.y
		check_eq(shrank, 0, "how often the window of a %s shrank" % kind)
		check_eq(window.upgrades.get_index(), 1, "the upgrades come right under the tabs")
		window.queue_free()


## Whatever sign hangs over a building, its window shows the same one, and says why.
func test_pages_say_what_the_sign_is_for() -> void:
	var sim := _with([Defs.WORKSHOP, Defs.COOK_FIRE, Defs.BUNKHOUSE])
	var shop := _of(sim, Defs.WORKSHOP)
	var fire := _of(sim, Defs.COOK_FIRE)
	var home := _of(sim, Defs.BUNKHOUSE)
	home.broken = true
	fire.missed = Choosing.MISSED
	shop.missed = Choosing.MISSED
	for id in sim.workers_at(fire.id):
		sim.settler_by_id(id).site = 0
	sim.revision += 1
	for each: Array in [[shop, Signs.Kind.NEEDS_PEOPLE, "Nobody has come"], [home, Signs.Kind.NEEDS_MENDING, "carpenter"], [fire, Signs.Kind.NEEDS_PEOPLE, "Nobody has come"]]:
		check_eq(Asks.of(sim, each[0]), [each[1]] as Array[Signs.Kind], "the sign over the %s" % each[0].kind)
		check(Asks.all(sim, []).any(func(one: Array) -> bool: return one[0] == each[1] and one[1] == each[0]), "the map has none over the %s" % each[0].kind)
		var window := _window(sim, each[0])
		check(window.asks.says().size() == 1 and window.asks.says()[0].contains(each[2]), "the %s's window says %s" % [each[0].kind, window.asks.says()])
		window.free()
	home.broken = false
	for count: int in [Asks.MANY_SICK - 1, Asks.MANY_SICK]:
		for i in count:
			sim.settlers[i].sick = 5
			sim.settlers[i].sick_of = Settler.Cause.MARSH
			sim.settlers[i].sick_at = home.id
		sim.revision += 1
		var is_on_map := Asks.all(sim, []).any(func(one: Array) -> bool: return one == [Signs.Kind.SICK_AIR, home, count])
		var with_them := _window(sim, home)
		check_eq([is_on_map, with_them.asks.says().size()], [count == Asks.MANY_SICK, int(count == Asks.MANY_SICK)], "a sign on the map, and in the window, with %d sick" % count)
		with_them.free()
	var window := _window(sim, home)
	check(window.asks.says()[0].contains("fell sick here from bad air"), "of the sick it says %s" % [window.asks.says()])
	for i in Asks.MANY_SICK:
		sim.settlers[i].sick = 0
	sim.revision += 1
	sim.tick()
	window.refresh()
	check(window.asks.says().is_empty(), "with nothing wrong it says %s" % [window.asks.says()])
	window.free()
	for kind: Signs.Kind in Asks.NAMES:
		if kind == Signs.Kind.UPGRADE:  # Nothing is wrong, and the box of upgrades has the arrow.
			continue
		check(Asks.why(sim, fire, kind) != "", "no reason for %s" % Signs.Kind.find_key(kind))


## However remote the landing place is, people empty it as soon as there is a storehouse with room.
func test_pages_landing_is_emptied() -> void:
	var sim := _with([Defs.LUMBER_CAMP])
	var landing := sim.buildings[0]
	landing.add(B.Good.FOOD, 60)
	_run(sim, 2)
	check(sim.workers_at(landing.id).is_empty(), "they carry food with nowhere to take it")
	_place(sim, sim.map.landing + sim.map.inland() * 20, Defs.STOREHOUSE)
	sim.apply_command({"type": "dev_finish", "id": 0})
	var had := landing.fresh()
	check(Choosing.is_urgent(sim, landing) and not Choosing.is_too_far(sim, landing), "it can wait, or is too remote")
	_run(sim, 1)
	check_eq(sim.workers_at(landing.id).size(), Choosing.CARRIERS, "people carrying from it a day later")
	_run(sim, 5)
	check(landing.fresh() <= had * 3 / 4, "%d of %d barrels still lie at the landing place" % [landing.fresh(), had])


## People who ate cold food at the landing place are sick for weeks, but the sign goes as soon as they eat hot.
func test_pages_cold_food_sign_goes_with_the_cause() -> void:
	var sim := _with([] as Array[String])
	var landing := sim.buildings[0]
	var poor := Water.shore_water(sim) < B.Water.FOUL  # It says what the map says of the shore.
	var sign := Signs.Kind.POOR_WATER if poor else Signs.Kind.SICK_WATER
	for i in Asks.MANY_SICK:
		var eater := sim.settlers[i]
		eater.sick = 9
		eater.sick_of = Settler.Cause.WATER
		eater.sick_at = landing.id
		eater.taint_from[Settler.Cause.WATER] = landing.id
		eater.last_meal = Settler.Meal.COLD
	sim.revision += 1
	check(Asks.of(sim, landing).has(sign), "no sign while they eat cold")
	check(poor and Asks.why(sim, landing, sign).contains("drank poor water"), "it says '%s'" % Asks.why(sim, landing, sign))
	for i in Asks.MANY_SICK:
		sim.settlers[i].last_meal = Settler.Meal.HOT
	sim.revision += 1
	check(not Asks.of(sim, landing).has(sign), "a sign though they eat hot meals now")


## Nor does it hang over a cook fire once there is a well, though those who drank from the shore are still sick.
func test_pages_well_takes_the_sign_away() -> void:
	var sim := _with([Defs.COOK_FIRE, Defs.WELL] as Array[String])
	sim.tick_count = 60 * B.TICKS_PER_DAY
	var fire := _of(sim, Defs.COOK_FIRE)
	sim.settlers[9].site = fire.id
	for i in Asks.MANY_SICK:
		sim.settlers[i].sick = 9
		sim.settlers[i].sick_of = Settler.Cause.WATER
		sim.settlers[i].sick_at = fire.id
	sim.revision += 1
	check(not Asks.still_sickens(sim, fire), "it still asks for a well")
	var window := _window(sim, fire)
	check(window.asks.says().is_empty(), "the window says %s" % [window.asks.says()])
	window.free()
	sim.buildings.erase(_of(sim, Defs.WELL))
	sim.revision += 1
	check(Asks.still_sickens(sim, fire), "nothing is wrong with the shore in July")


## The sign for a well that is foul in high summer hangs over the well, and counts those who drank from it. It goes in September.
func test_pages_foul_well() -> void:
	var sim := _with([Defs.COOK_FIRE, Defs.WELL] as Array[String])
	sim.tick_count = 75 * B.TICKS_PER_DAY
	var fire := _of(sim, Defs.COOK_FIRE)
	var well := _of(sim, Defs.WELL)
	well.sweet = false
	well.dug = sim.day()
	sim.settlers[9].site = fire.id
	sim.revision += 1
	check(Asks.of(sim, well).has(Signs.Kind.FOUL_WELL), "no sign over a foul well in July")
	check(not Asks.of(sim, fire).has(Signs.Kind.NEEDS_WELL), "the fire says it too")
	for i in Asks.MANY_SICK:
		sim.settlers[i].sick = 9
		sim.settlers[i].sick_of = Settler.Cause.WATER
		sim.settlers[i].sick_at = fire.id
	sim.revision += 1
	check_eq(Asks.of(sim, well), [Signs.Kind.FOUL_WELL] as Array[Signs.Kind], "one sign, with their number")
	check(Asks.why(sim, well, Signs.Kind.FOUL_WELL).begins_with("3 people fell sick from it"), Asks.why(sim, well, Signs.Kind.FOUL_WELL))
	check_eq(Asks.drank_before(sim, well), 0, "they drink it still")
	sim.tick_count = 130 * B.TICKS_PER_DAY
	sim.revision += 1
	check(Asks.of(sim, well).is_empty(), "it is still there in September")
	check_eq([Asks.drank_before(sim, well), Asks.drank_before(sim, fire)], [3, 3], "who is still sick from August, by the well and the fire")


## The gold bar for how full a place is.
func test_pages_people_bar() -> void:
	var sim := _with([Defs.COOK_FIRE] as Array[String])
	var fire := _of(sim, Defs.COOK_FIRE)
	var most := Choosing.limit(sim, fire)
	for settler in sim.settlers:
		settler.site = 0
	sim.settlers[9].site = fire.id
	sim.revision += 1
	check_eq(BarsView.people_in(sim, fire), Vector2i(1, most), "one cook")
	for i in most:
		sim.settlers[9 + i].site = fire.id
	sim.revision += 1
	check_eq(BarsView.people_in(sim, fire), Vector2i(most, most), "all of it when it is full")
	var tent := Building.new()  # Beds there, and not people at work.
	tent.kind = Defs.SICK_TENT
	tent.id = 900
	tent.done = true
	sim.buildings.append(tent)
	for i in 3:
		sim.settlers[i].task = Settler.Task.VISIT
		sim.settlers[i].seeks = Needs.Need.CARE
		sim.settlers[i].to_id = tent.id
	check_eq(BarsView.people_in(sim, tent), Vector2i(3, Needs.SEATS[Defs.SICK_TENT]), "beds taken in a sick tent")
	check_eq([BarsView.counts(fire), BarsView.counts(tent)], [BarsView.Counts.PEOPLE, BarsView.Counts.BEDS], "what they count")
	var store := Building.new()
	store.kind = Defs.STOREHOUSE
	store.done = true
	store.add(B.Good.FOOD, 50)
	check_eq([BarsView.counts(store), BarsView.people_in(sim, store)], [BarsView.Counts.GOODS, Vector2i(50, 200)], "how full a storehouse is")
	check_eq([BarsView.cut_up(Vector2i(3, 12)), BarsView.cut_up(Vector2i(29, 30)), BarsView.cut_up(Vector2i(1, 30)), BarsView.cut_up(Vector2i(0, 30))], [Vector2i(3, 12), Vector2i(14, 15), Vector2i(1, 15), Vector2i(0, 15)], "the parts")


## While cooks are at work near, people wait for a hot meal and leave the store alone, and the sign over the fire counts them. Those
## who have waited too long eat cold, and so does everyone if nobody cooks.
func test_pages_hungry_wait_for_the_cooks() -> void:
	var sim := _with([Defs.COOK_FIRE, Defs.STOREHOUSE] as Array[String])
	var fire := _of(sim, Defs.COOK_FIRE)
	var store := _of(sim, Defs.STOREHOUSE)
	store.add(B.Good.FOOD, 40)
	sim.settlers[9].site = fire.id
	fire.add(B.Good.FOOD, 4)
	fire.add(B.Good.TIMBER, 2)
	fire.cooked = 0
	for i in Asks.MANY_HUNGRY:
		sim.settlers[i].hunger = B.HUNGRY_AT + 10
		sim.settlers[i].pos = Vector2(fire.cell) + Vector2(-1, -1)
	sim.revision += 1
	check(not Food.go_to_eat(sim, sim.settlers[0]), "they eat cold beside a fire that is at work")
	check(Asks.of(sim, fire).has(Signs.Kind.NO_MEALS), "no sign over the fire")
	check(Asks.why(sim, fire, Signs.Kind.NO_MEALS).contains("%d hungry people are waiting" % Asks.MANY_HUNGRY), "it says %s" % Asks.why(sim, fire, Signs.Kind.NO_MEALS))
	sim.settlers[0].hunger = B.WAITS_UNTIL
	check(Food.go_to_eat(sim, sim.settlers[0]), "nobody ever gives up waiting")
	sim.settlers[0].clear_task()
	Crews.release(sim, fire)
	sim.revision += 1
	check(not Asks.of(sim, fire).has(Signs.Kind.NO_MEALS), "a sign with no cooks")
	Food.go_to_eat(sim, sim.settlers[1])  # It says whether they walk, and they may be there already.
	var place := sim.building_by_id(sim.settlers[1].to_id)
	check(sim.settlers[1].task == Settler.Task.EAT and place != null, "they wait though nobody cooks: task %d, to %d" % [sim.settlers[1].task, sim.settlers[1].to_id])


## A blue arrow hangs over what can be upgraded with the lumber there is, and is no complaint in its window.
func test_pages_upgrade_sign() -> void:
	var sim := _with([Defs.STOREHOUSE])
	sim.unlock_all = false
	var store := _of(sim, Defs.STOREHOUSE)
	var has_arrow := func() -> bool: return Asks.all(sim, []).any(func(one: Array) -> bool: return one[0] == Signs.Kind.UPGRADE and one[1] == store)
	check(not has_arrow.call(), "an arrow with nobody who knows how")
	sim.apply_command({"type": "dev_card", "card": Cards.Card.STOREKEEPER})
	sim.revision += 1
	check_eq(has_arrow.call(), UpgradeStrip.is_offered(sim, store), "the map and the window agree")
	check(has_arrow.call(), "no arrow once it can be done")
	check(not Asks.of(sim, store).has(Signs.Kind.UPGRADE), "it is told as something wrong")
	sim.apply_command({"type": "fit", "id": store.id, "on": true})
	check(not has_arrow.call(), "an arrow though it is begun")
