extends "res://tests/test_colony.gd"
## The first supply ship at Jamestown and what comes of it: ships on the days the real ones
## came, one that won't sail until she is loaded, digging for gold, and the fire. Shares the
## helpers of the other colony tests, but only runs its own.

const Warnings := preload("res://scripts/sim/warnings.gd")
const Calendar := preload("res://scripts/sim/calendar.gd")
const Fire := preload("res://scripts/sim/fire.gd")
const Lading := preload("res://scripts/sim/lading.gd")
const Mining := preload("res://scripts/sim/mining.gd")
const Orders := preload("res://scripts/sim/orders.gd")
const Place := preload("res://scripts/sim/place.gd")
const Ship := preload("res://scripts/sim/ship.gd")
const Standing := preload("res://scripts/sim/standing.gd")
const Voyages := preload("res://scripts/sim/voyages.gd")
const Winter := preload("res://scripts/sim/winter.gd")


func _runs(method_name: String) -> bool:
	return method_name.begins_with("test_supply_")


func _jamestown(is_hungry := false) -> Colony:
	var sim := Colony.new()
	sim.setup(1, Place.jamestown())
	sim.apply_command({"type": "dev_reveal"})
	sim.apply_command({"type": "dev_needs", "on": is_hungry})
	return sim


func _skip_to(sim: Colony, day: int) -> void:
	sim.tick_count += (day - sim.day()) * B.TICKS_PER_DAY


## Lands the next ship today, with nobody in London cross enough to end the game.
func _land(sim: Colony) -> void:
	sim.apply_command({"type": "dev_reputation", "reputation": 60})
	var before := sim.ship.landings.size()
	sim.ship.at = Ship.At.SEA
	sim.apply_command({"type": "dev_ship"})
	_run_until(sim, func() -> bool: return sim.ship.landings.size() > before, 3)
	check_eq(sim.ship.landings.size(), before + 1, "ships")


## As if the weeks after her had gone by, as far as this.
func _go_on(sim: Colony, step: Voyages.Step) -> void:
	while not sim.ship.has_reached(step):
		sim.apply_command({"type": "dev_arrival"})


func _reload(sim: Colony) -> Colony:
	var loaded := Colony.new()
	loaded.from_dict(JSON.parse_string(sim.to_json()))
	return loaded


func _told(sim: Colony, kind: String) -> bool:
	return sim.news.any(func(item: Dictionary) -> bool: return item["kind"] == kind)


func _pits(sim: Colony) -> Building:
	var pits := _place(sim, sim.map.landing, Defs.DIGGINGS)
	sim.apply_command({"type": "dev_finish", "id": pits.id})
	return pits


## A finished building that `suits`, close to somewhere.
func _roof(sim: Colony, kind: String, near: Vector2i, suits := func(_rect: Rect2i) -> bool: return true) -> Building:
	for reach in 30:
		for cell in WorldMap.cells_in(Rect2i(near, Vector2i.ONE).grow(reach)):
			if suits.call(Rect2i(cell, Defs.size_of(kind))) and Construction.placement_problem(sim, kind, cell) == "":
				var made := _place_at(sim, kind, cell)
				_supply(sim, made)
				sim.apply_command({"type": "dev_finish", "id": made.id})
				check(made.done, "%s not finished" % kind)
				return made
	check(false, "no room for a %s" % kind)
	return null


## Three in a row, each close enough to the next for a fire to jump, but not to the last.
func _row(sim: Colony) -> Array[Building]:
	var row: Array[Building] = [_roof(sim, Defs.BUNKHOUSE, sim.map.landing)]
	row.append(_roof(sim, Defs.STOREHOUSE, row[0].cell, func(rect: Rect2i) -> bool: return Fire.jumps(row[0].rect(), rect, B.FIRE_BLOWN) and not Fire.jumps(row[0].rect(), rect)))
	row.append(_roof(sim, Defs.WATCH_HOUSE, row[1].cell, func(rect: Rect2i) -> bool:
		return Fire.jumps(row[1].rect(), rect, B.FIRE_BLOWN) and not Fire.jumps(row[0].rect(), rect, B.FIRE_BLOWN)
	))
	return row


# --- When they come, and with what --------------------------------------------


func test_supply_ships_keep_to_history() -> void:
	for seed_value in 30:
		var ship := Ship.new()
		ship.is_real = true
		var today := 0
		var dates: Array[int] = []
		for voyage in Voyages.JAMESTOWN:
			ship.plan(seed_value, today)
			check(ship.due >= voyage["from"] and ship.due <= voyage["until"], "seed %d: due on day %d" % [seed_value, ship.due])
			dates.append(ship.due)
			today = maxi(ship.due + B.SHIP_STAYS, voyage.get("sails_by", 0))
			ship.landings.append({})
		check(dates[1] > Voyages.JAMESTOWN[0]["sails_by"], "the Phoenix came while Newport was here")
		ship.plan(seed_value, today)
		check(ship.due - today >= B.NEXT_SHIP.x and ship.due - today <= B.NEXT_SHIP.y, "no more ships after those")
	check_eq(Calendar.text(Voyages.JAMESTOWN[0]["sails_by"]), "10 April 1608", "when Newport sailed")
	check_eq(Calendar.text(Voyages.JAMESTOWN[2]["from"]), "15 September 1608", "the second supply")
	check_eq(Calendar.text(Voyages.JAMESTOWN[3]["until"]), "31 August 1609", "the third")
	check(Voyages.JAMESTOWN[4]["from"] > B.TERM_DAYS, "Gates came before the end")
	check(not _colony().ship.is_real, "they come like this everywhere")


func test_supply_cargoes() -> void:
	var sim := _jamestown()
	var people := sim.settlers.size()
	_land(sim)
	var landed: Dictionary = sim.ship.landings[0]
	check_eq(landed["food"], Voyages.JAMESTOWN[0]["food"], "food with the first, which nobody had judged")
	check_eq(sim.settlers.size() - people, 70, "people with the first")
	check_eq(landed["wives"], 0, "women with the first")
	sim.ship.landings[0]["met"] = []
	_land(sim)
	check_eq(sim.ship.landings[1]["food"], Voyages.JAMESTOWN[1]["food"], "food on the Phoenix, laden beside the first")
	_land(sim)
	check_eq(sim.ship.landings[2]["food"], Voyages.JAMESTOWN[2]["food"] * B.VOYAGE_LEAST / 100, "food for someone who did nothing")
	check_eq(sim.ship.landings[2]["people"], 70, "but everyone comes")
	check_eq(sim.ship.landings[2]["wives"], 2, "women with the second supply")
	var full := Voyages.cargo(Voyages.JAMESTOWN[1], Voyages.ALL_MET)
	check_eq(full["food"], Voyages.JAMESTOWN[1]["food"], "food for someone who did it all")


## One thing after another, each with a week or more to itself.
func test_supply_comes_a_step_at_a_time() -> void:
	var sim := _jamestown()
	_skip_to(sim, 232)
	_land(sim)
	var landed := sim.day()
	for kind: String in Voyages.OPENS:
		check(sim.ship.keeps_waiting(kind), "a %s on the day she lands" % kind)
	var days := {}
	for i in 100:
		_run(sim, 1)
		for step: Voyages.Step in Voyages.Step.values():
			if sim.ship.has_reached(step) and not days.has(step):
				days[step] = sim.day() - landed
		if i == 40:
			check_eq(_reload(sim).to_json(), sim.to_json(), "the game, once loaded")
	check_eq(days.size(), Voyages.Step.size(), "steps by the time she sails: %s" % days)
	for step: int in range(2, days.size()):
		check(days[step] - days[step - 1] >= 6, "too close together: %s" % days)
	var said := sim.warnings.map(func(given: Dictionary) -> int: return given["kind"])
	for kind: Warnings.Kind in [Warnings.Kind.GOLD, Warnings.Kind.SMOKE, Warnings.Kind.PLANTING]:
		check_eq(said.count(kind), 1, "times that anyone speaks of %s" % Warnings.Kind.keys()[kind])
	check(not sim.ship.keeps_waiting(Defs.FIELD) and sim.ship.keeps_waiting(Defs.OUTPOST), "what can be built by then")


## Whoever fills her with lumber at once is rid of her, and hears nothing of gold.
func test_supply_no_gold_if_she_is_full() -> void:
	var sim := _jamestown()
	_skip_to(sim, 232)
	_land(sim)
	_lend(sim, 100)
	for i in 8:
		sim.apply_command({"type": "load_lumber", "count": 5})
	_run(sim, B.GOLD_FROM + 2)
	check(sim.ship.at != Ship.At.HERE and sim.ship.has_reached(Voyages.Step.GOLD), "she is still here")
	check(not sim.warnings.any(func(given: Dictionary) -> bool: return given["kind"] == Warnings.Kind.GOLD), "the refiners speak of gold")
	_run(sim, B.SMOKE_FROM)
	check_eq(sim.neighbors.copper_worth, 100, "what copper is worth with no sailors to spoil it")


func test_supply_orders() -> void:
	var sim := _jamestown()
	check(not Orders.current(sim).has(Orders.Order.GOLD), "gold before the first ship")
	_land(sim)
	check(Orders.current(sim).has(Orders.Order.GOLD), "no gold asked for")
	check_eq(Orders.current(sim).size(), 4, "orders with the first supply")
	check_eq(Orders.newly_asked(sim), [Defs.CHAPEL] as Array[String], "what comes with the orders")
	check(not Orders.is_met(sim, Orders.Order.GOLD), "met already")
	sim.ship.ore = B.ORDER_ORE
	check(Orders.is_met(sim, Orders.Order.GOLD), "not met")
	var orders := Orders.current(sim)
	_land(sim)
	check_eq(sim.evaluations.size(), 1, "letters once the Phoenix is in, which left before she could know")
	check(sim.ship.landings[1]["met"].is_empty() and sim.ship.landings[1]["missed"].is_empty(), "she judged them")
	check_eq(Orders.current(sim), orders, "orders after her")
	_land(sim)
	check(sim.ship.landings[2]["met"].has(Orders.Order.GOLD), "it wasn't counted")
	check(Orders.newly_asked(sim).has(Defs.COOPERAGE) and Orders.newly_asked(sim).has(Defs.WATCH_HOUSE), "what comes with those of the autumn")
	check(Orders.current(sim).has(Orders.Order.HARVEST) and not Orders.current(sim).has(Orders.Order.GOLD), "the orders in autumn")


# --- The ship that waits -------------------------------------------------------


func test_supply_ship_waits() -> void:
	var sim := _jamestown()
	_skip_to(sim, 232)
	_land(sim)
	check(Lading.is_loading(sim), "she isn't waiting")
	_run(sim, B.SHIP_STAYS + 20)
	check_eq(sim.ship.at, Ship.At.HERE, "where she is after a month")
	check_eq(_reload(sim).ship.hold, 40, "her hold, on loading")
	_skip_to(sim, 330)
	_run_until(sim, func() -> bool: return sim.ship.at != Ship.At.HERE, 10)
	check_eq(sim.day(), Voyages.JAMESTOWN[0]["sails_by"], "the day she goes, empty")
	_run(sim, 2)
	check(not Lading.is_loading(sim) and sim.ship.at == Ship.At.SEA, "she is still about")
	check(sim.ship.due >= Voyages.JAMESTOWN[1]["from"], "the next is due on day %d" % sim.ship.due)
	_land(sim)


## She would be glad of cedar, and lies there until June, but costs nothing.
func test_supply_the_phoenix_takes_cedar() -> void:
	check_eq(Calendar.text(Voyages.JAMESTOWN[1]["sails_by"]), "2 June 1608", "when Nelson sailed")
	for given: int in [0, B.CEDAR]:
		var sim := _jamestown()
		_skip_to(sim, 337)
		sim.ship.landings.append({"day": 250, "met": [], "missed": [], "food": 0, "axes": 0, "hooks": 0, "muskets": 0, "copper": 0, "people": 0, "wives": 0, "bonus": 0})
		sim.ship.lumber = 12
		_land(sim)
		check(Lading.is_loading(sim) and not Lading.takes_ore(sim), "she waits for gold, or not at all")
		check_eq(Construction.waits_for(sim, Defs.DIGGINGS), Defs.Unlock.GOLD, "what digging waits for")
		check_eq(Lading.aboard(sim), 0, "aboard")
		_run(sim, 5)
		check_eq(sim.ship.eaten, 0, "barrels her sailors ate")
		_lend(sim, 100)
		sim.apply_command({"type": "load_lumber", "count": given})
		check_eq([sim.ship.cedar, sim.ship.lumber], [given, 12], "cedar, and what went home before")
		check_eq(Lading.is_loading(sim), given == 0, "whether she still waits")
		check_eq(_reload(sim).ship.cedar, given, "cedar, on loading")
		var said := Standing.weigh(sim, true).filter(func(each: Array) -> bool: return each[0] == Standing.Matter.CEDAR)
		check_eq(said, [] if given == 0 else [[Standing.Matter.CEDAR, B.FOR_CEDAR, B.CEDAR]], "what London will think")
		check(not Standing.weigh(sim).any(func(each: Array) -> bool: return each[0] == Standing.Matter.CEDAR), "people here know what it sold for")
		if given == 0:
			_skip_to(sim, 377)
			_run_until(sim, func() -> bool: return sim.ship.at != Ship.At.HERE, 10)
			check_eq(sim.day(), Voyages.JAMESTOWN[1]["sails_by"], "the day she goes, empty")
		_land(sim)
		check_eq(sim.ship.cedar, 0, "cedar left to judge")


func test_supply_lumber_fills_her() -> void:
	var sim := _jamestown()
	check(sim.apply_command({"type": "load_lumber", "count": 5}) != "", "loaded before there was a ship to load")
	_skip_to(sim, 232)
	_land(sim)
	_lend(sim, -1000)
	check(sim.apply_command({"type": "load_lumber", "count": 5}) != "", "loaded with none to spare")
	_lend(sim, 100)
	var before := Construction.lumber_to_spare(sim)
	check_eq(sim.apply_command({"type": "load_lumber", "count": 5}), "", "loading some")
	check_eq(before - Construction.lumber_to_spare(sim), 5, "lumber gone")
	check_eq(Lading.aboard(sim), 5, "aboard")
	for i in 7:
		sim.apply_command({"type": "load_lumber", "count": 5})
	check(not Lading.is_loading(sim), "she is full, and still loading")
	check(_told(sim, "ship_full"), "no word that she is full")
	check(sim.apply_command({"type": "load_lumber", "count": 5}) != "", "loaded when she was full")
	_run_until(sim, func() -> bool: return sim.ship.at != Ship.At.HERE, B.SHIP_STAYS + 3)
	check(sim.ship.at != Ship.At.HERE, "she is full, and won't go")


func test_supply_sailors_eat() -> void:
	var sim := _jamestown(true)
	_skip_to(sim, 232)
	_land(sim)
	_run(sim, 10)
	check_eq(sim.ship.eaten, 10 * B.SAILORS_EAT, "barrels in ten days")
	for building in sim.buildings:
		building.stock.clear()
	_run(sim, 3)
	check(sim.ship.eaten <= 10 * B.SAILORS_EAT + 1, "they eat what isn't there")
	check(sim.buildings.all(func(each: Building) -> bool: return each.food() >= 0), "less than nothing left")


# --- Gold ------------------------------------------------------------------------


func test_supply_digging() -> void:
	var sim := _jamestown()
	check(Construction.waits_for(sim, Defs.DIGGINGS) == Defs.Unlock.GOLD, "digging with no ship to load")
	_skip_to(sim, 232)
	_land(sim)
	check_eq(Construction.waits_for(sim, Defs.DIGGINGS), Defs.Unlock.GOLD, "digging before the refiners have looked")
	_go_on(sim, Voyages.Step.GOLD)
	check_eq(Construction.waits_for(sim, Defs.DIGGINGS), Defs.Unlock.NONE, "what digging waits for")
	var inland := sim.map.landing + sim.map.inland() * 12
	check(Construction.placement_problem(sim, Defs.DIGGINGS, inland) != "", "they dig away from the water")
	var pits := _pits(sim)
	_staff(sim, pits, 15)
	var said := Mining.a_week(sim, pits)
	_run(sim, 7)
	check(sim.ship.ore > 5 and absi(sim.ship.ore - said) <= 5, "dug %d in a week, and %d was said" % [sim.ship.ore, said])
	check_eq(Lading.aboard(sim), sim.ship.ore, "aboard")
	_run_until(sim, func() -> bool: return not Lading.is_loading(sim), 60)
	check_eq(sim.ship.ore, sim.ship.hold, "ore when she is full")
	check(sim.building_by_id(pits.id) == null, "the pits are still there")
	check(sim.settlers.all(func(each: Settler) -> bool: return each.site != pits.id), "people still belong to them")


func test_supply_digging_ends_when_she_sails() -> void:
	var sim := _jamestown()
	_skip_to(sim, 232)
	_land(sim)
	_go_on(sim, Voyages.Step.GOLD)
	var pits := _pits(sim)
	_staff(sim, pits, 4)
	_run(sim, 3)
	sim.apply_command({"type": "dev_ship"})
	_run(sim, 1)
	check(sim.ship.at != Ship.At.HERE, "she is still here")
	check(sim.building_by_id(pits.id) == null, "the pits are still there")
	_run(sim, 2)


func test_supply_it_was_dirt() -> void:
	var sim := _jamestown()
	_land(sim)
	sim.ship.ore = 25
	sim.ship.lumber = 15
	_land(sim)
	var matters := func(at: int) -> Array: return sim.evaluations[at]["matters"].map(func(each: Array) -> int: return each[0])
	check_eq(sim.evaluations.size(), 1, "letters before the ship was home")
	check(not Standing.weigh(sim).any(func(each: Array) -> bool: return each[0] == Standing.Matter.DIRT), "the governor knows before London says so")
	_land(sim)
	check(matters.call(1).has(Standing.Matter.DIRT) and matters.call(1).has(Standing.Matter.LUMBER), "what London made of it: %s" % [matters.call(1)])
	check_eq(sim.ship.ore + sim.ship.lumber, 0, "left to judge")
	_land(sim)
	check(not matters.call(2).has(Standing.Matter.DIRT), "judged twice")


# --- The fire --------------------------------------------------------------------


func test_supply_fire_spreads() -> void:
	var sim := _colony()
	sim.apply_command({"type": "dev_needs", "on": false})
	var row := _row(sim)
	for settler in sim.settlers:
		settler.sick = 100  # So that nobody can help.
	row[1].add(B.Good.FOOD, 50)
	Fire.start(sim, row[0])
	check_eq(Fire.at_risk(sim).size(), 2, "how many are at risk")
	check_eq(Fire.can_save(sim), 0, "how many can be saved with everyone sick")
	check(Fire.is_alight(sim, row[0]) and not Fire.is_alight(sim, row[1]), "what burns at first")
	var there := row[2].cell
	_run_until(sim, func() -> bool: return Fire.is_alight(sim, row[2]), 1)
	check(Fire.is_alight(sim, row[2]), "it never got to the last")
	var loaded := _reload(sim)
	check(Fire.is_alight(loaded, loaded.building_by_id(row[2].id)), "out on loading")
	_run(sim, 2)
	_run(loaded, 2)
	check_eq(loaded.to_json(), sim.to_json(), "the same fire after loading")
	check(not Fire.is_burning(sim), "it burns on")
	for each in row:
		check(sim.building_by_id(each.id) == null, "the %s stands" % each.title())
	check(sim.map.is_walkable(there), "nobody can walk where it stood")
	check_eq(sim.ashes.size(), 3, "ashes")
	var told: Dictionary = sim.news.filter(func(item: Dictionary) -> bool: return item["kind"] == "burned").back()
	check_eq([told["lost"], told["food"]], [3, 50], "what was lost")
	_run(sim, B.ASHES_LIE)
	check(sim.ashes.is_empty(), "the ashes are never overgrown")


## With hooks and axes there is nothing left for it to burn, and what was inside is saved.
func test_supply_pulling_down() -> void:
	var sim := _colony()
	var row := _row(sim)
	row[1].add(B.Good.FOOD, 50)
	for i in sim.settlers.size():
		sim.settlers[i].sick = 0 if i < B.FIRE_HOOKS else 100
	var before := [sim.buildings[0].amount(B.Good.FOOD), sim.buildings[0].amount(B.Good.TIMBER)]
	Fire.start(sim, row[0])
	check(sim.apply_command({"type": "fight_fire", "saved": [row[1].id]}) != "", "saved with too few hands")
	check(sim.apply_command({"type": "fight_fire", "saved": [], "pulled": [row[1].id, row[2].id]}) != "", "pulled down more than they can")
	check_eq(sim.apply_command({"type": "fight_fire", "saved": [], "pulled": [row[1].id]}), "", "pulling one down")
	check_eq(sim.fire["burning"].size(), 1, "it can't cross the gap")
	check_eq(_reload(sim).to_json(), sim.to_json(), "the game, once loaded")
	_run(sim, 1)
	check(sim.building_by_id(row[1].id) == null and sim.building_by_id(row[2].id) != null, "what stands")
	check_eq(sim.buildings[0].amount(B.Good.FOOD) - before[0], 50, "food carried out")
	check(sim.buildings[0].amount(B.Good.TIMBER) > before[1], "no lumber saved")
	_run(sim, 1)
	var told: Dictionary = sim.news.filter(func(item: Dictionary) -> bool: return item["kind"] == "burned").back()
	check_eq([told["lost"], told["pulled"], told["food"]], [1, 1, 0], "what was lost")


## Raiders come in the summer, when no wind carries it.
func test_supply_raiders_fire_stays_close() -> void:
	var sim := _colony()
	var row := _row(sim)
	Fire.start_raid(sim, [row[0].id])
	check(Fire.at_risk(sim).is_empty(), "it jumps as far")


## Newport's sailors help with one thing, and the player says what.
func test_supply_sailors_build() -> void:
	var sim := _jamestown()
	_skip_to(sim, 232)
	_land(sim)
	var order := {"type": "sailors_build", "kind": Defs.CHAPEL}
	check(sim.apply_command(order) != "", "on the day she lands")
	_go_on(sim, Voyages.Step.REBUILD)
	check(sim.warnings.any(func(given: Dictionary) -> bool: return given["kind"] == Warnings.Kind.REBUILD), "he doesn't offer them")
	check(sim.apply_command({"type": "sailors_build", "kind": Defs.KITCHEN}) != "", "a kitchen")
	check_eq(sim.apply_command(order), "", "a church")
	check(sim.apply_command({"type": "sailors_build", "kind": Defs.STOREHOUSE}) != "", "and another thing")
	check_eq(Construction.waits_for(sim, Defs.CHAPEL), Defs.Unlock.NONE, "what a church waits for with ship's carpenters")
	var site: Building = null
	for cell in WorldMap.cells_in(Rect2i(sim.map.landing, Vector2i.ONE).grow(20)):
		if Construction.placement_problem(sim, Defs.CHAPEL, cell) == "":
			site = _place_at(sim, Defs.CHAPEL, cell)
			break
	_run(sim, 2)
	check_eq(site.work if site.delivered == 0 else 0, 0, "built with no lumber")
	_supply(sim, site)
	_run_until(sim, func() -> bool: return site.done, int(site.def()["work"]) / B.TICKS_PER_DAY / B.SAILORS_BUILD + 2)
	check(site.done and _told(sim, "sailors_built"), "they never finish it")
	check_eq(_reload(sim).ship.builds, sim.ship.builds, "on loading")


func test_supply_fire_is_fought() -> void:
	var sim := _colony()
	var row := _row(sim)
	row[1].add(B.Good.FOOD, 50)
	for i in sim.settlers.size():
		sim.settlers[i].sick = 0 if i < B.FIRE_HANDS + 5 else 100
	Fire.start(sim, row[0])
	check_eq(Fire.can_save(sim), 1, "how many can be saved")
	check_eq(sim.fire["saved"], [row[1].id], "what they save by themselves")
	check_eq(sim.fire["burning"].size(), 1, "it can't get past what is kept wet")
	check(sim.apply_command({"type": "fight_fire", "saved": [row[1].id, row[2].id]}) != "", "saved more than there are hands for")
	check(sim.apply_command({"type": "fight_fire", "saved": [sim.buildings[0].id]}) != "", "saved what wasn't in danger")
	check_eq(sim.apply_command({"type": "fight_fire", "saved": [row[2].id]}), "", "saving the last")
	check_eq(sim.fire["burning"].size(), 2, "what burns then")
	_run(sim, 0.5)
	check(sim.apply_command({"type": "fight_fire", "saved": [row[1].id]}) != "", "too late, and still allowed")
	_run(sim, 2)
	check(sim.building_by_id(row[2].id) != null, "what was saved is gone")
	check(sim.building_by_id(row[0].id) == null and sim.building_by_id(row[1].id) == null, "the others stand")


func test_supply_fire_comes_once() -> void:
	var sim := _jamestown()
	_skip_to(sim, 232)
	_land(sim)
	_run(sim, B.FIRE_AFTER.y + 1)
	check_eq(sim.fires, 0, "a fire with no roof to burn")
	var home := _roof(sim, Defs.BUNKHOUSE, sim.map.landing)
	home.add(B.Good.TIMBER, 40)
	sim.apply_command({"type": "dev_needs", "on": true})
	_run_until(sim, func() -> bool: return sim.fires > 0, 4)
	check_eq(sim.fires, 1, "fires, with a hearth lit")
	_run(sim, 5)
	check(sim.building_by_id(home.id) == null, "it still stands")
	check(sim.settlers.all(func(each: Settler) -> bool: return each.home != home.id), "people live in the ashes")
	sim.apply_command({"type": "dev_sick", "count": 0})  # Nobody who is sick can build.
	home = _roof(sim, Defs.BUNKHOUSE, sim.map.landing)
	home.add(B.Good.TIMBER, 40)
	_run(sim, 10)
	check_eq(sim.fires, 1, "fires in all")
