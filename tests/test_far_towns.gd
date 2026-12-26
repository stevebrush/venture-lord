extends "res://tests/test_case.gd"
## The Chickahominy, who live past the edge of the map at Jamestown: finding
## them in the shallop, and going back to them for corn.

const Voyages := preload("res://scripts/sim/voyages.gd")
const Advice := preload("res://scripts/view/advice.gd")
const B := preload("res://scripts/sim/balance.gd")
const Boats := preload("res://scripts/sim/boats.gd")
const Building := preload("res://scripts/sim/building.gd")
const Calendar := preload("res://scripts/sim/calendar.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Expedition := preload("res://scripts/sim/expedition.gd")
const ExploreWindow := preload("res://scripts/view/explore_window.gd")
const Exploring := preload("res://scripts/sim/exploring.gd")
const Food := preload("res://scripts/sim/food.gd")
const Neighbors := preload("res://scripts/sim/neighbors.gd")
const Orders := preload("res://scripts/sim/orders.gd")
const Peoples := preload("res://scripts/sim/peoples.gd")
const Place := preload("res://scripts/sim/place.gd")
const ReportWindow := preload("res://scripts/view/report_window.gd")
const TradeWindow := preload("res://scripts/view/trade_window.gd")
const Trading := preload("res://scripts/sim/trading.gd")
const WelcomeWindow := preload("res://scripts/view/welcome_window.gd")
const Warnings := preload("res://scripts/sim/warnings.gd")
const Widgets := preload("res://scripts/view/widgets.gd")

const UP_RIVER := Expedition.Goal.UP_RIVER
const DOWN := Expedition.Goal.LEFT  ## Along the shore, at Jamestown.
const AUTUMN := 503  ## 28 September 1608.
const SHIP_CAME := 254  ## 23 January 1608.


func _jamestown() -> Colony:
	var sim := Colony.new()
	sim.setup(1, Place.jamestown())
	sim.needs_off = true
	sim.boat_from = 0
	sim.map.course.all(func(cell: Vector2i) -> bool:
		sim.map.explore(cell, 1)
		return true
	)
	return sim


## In the autumn, with everyone met and nobody on the way to the colony.
func _in_autumn() -> Colony:
	var sim := _jamestown()
	Trading.meet(sim)
	sim.neighbors.visits = 3
	sim.neighbors.relief_from = -1
	sim.neighbors.ticks_left = 100000
	sim.apply_command({"type": "dev_meet"})
	sim.tick_count = AUTUMN * B.TICKS_PER_DAY
	_note_ship(sim)
	return sim


## As if the first ship from England had been and gone.
func _note_ship(sim: Colony) -> void:
	sim.ship.step = Voyages.Step.PLANTING
	sim.ship.landings.append({
		"day": SHIP_CAME, "met": [], "missed": [], "food": 0, "axes": 0, "hooks": 0, "muskets": 0,
		"copper": 0, "people": 0, "wives": 0, "bonus": 0,
	})


func _reload(sim: Colony) -> Colony:
	var loaded := Colony.new()
	loaded.from_dict(JSON.parse_string(sim.to_json()))
	return loaded


func _go(sim: Colony, goal: Expedition.Goal) -> void:
	check_eq(sim.apply_command({"type": "explore", "goal": goal}), "", "sending a party, goal %d" % goal)
	Exploring.hurry_home(sim, Exploring.party_to(sim, goal))


## Sends traders and stops when they are waiting to bargain.
func _bargaining(sim: Colony, goal: Expedition.Goal) -> Expedition:
	check_eq(sim.apply_command({"type": "explore", "goal": goal}), "", "sending traders, goal %d" % goal)
	for i in 12 * B.TICKS_PER_DAY:
		if Trading.party_in_town(sim) != null:
			break
		sim.tick()
	return Trading.party_in_town(sim)


func test_who_lives_past_the_edge() -> void:
	var sim := _jamestown()
	check_eq([sim.others.size(), sim.others[UP_RIVER].who], [1, Peoples.CHICKAHOMINY], "who")
	check(Exploring.offer(sim, UP_RIVER).is_empty(), "there is a trip to people nobody has seen")
	check(sim.apply_command({"type": "explore", "goal": UP_RIVER}) != "", "a party goes to people nobody has seen")
	check(Exploring.far_smoke(sim).is_empty(), "their smoke shows in the first year")
	var elsewhere := Colony.new()
	elsewhere.setup(1)
	check(elsewhere.others.is_empty(), "they live in Survival too")
	check(Exploring.offer(elsewhere, UP_RIVER).is_empty(), "a trip to nobody")
	check(Exploring.has_explored(elsewhere, UP_RIVER), "there seems to be more to find")


## Until the first ship comes there are three ways to go, and no more. Weeks after it, there is smoke.
func test_finding_them() -> void:
	var sim := _jamestown()
	Trading.meet(sim)
	sim.neighbors.ticks_left = 100000
	sim.meetings.clear()
	var ways := func() -> Array: return Expedition.Goal.values().filter(func(goal: Expedition.Goal) -> bool: return not Exploring.offer(sim, goal).is_empty())
	check_eq(ways.call(), [Expedition.Goal.LEFT, Expedition.Goal.RIGHT], "trips before the neighbors have come to trade, or the water has gone foul")
	sim.neighbors.visits = 3
	Warnings.say(sim, Warnings.Kind.WATER, "", Expedition.Goal.SPRING)
	check_eq(ways.call(), [Expedition.Goal.TOWN, Expedition.Goal.LEFT, Expedition.Goal.RIGHT, Expedition.Goal.SPRING], "trips in the first year")
	check(sim.apply_command({"type": "explore", "goal": Expedition.Goal.RIVER}) != "", "a party goes up the smaller river")
	_go(sim, DOWN)
	check(Exploring.has_explored(sim, DOWN), "one trip isn't enough to see it all")
	check(sim.meetings.is_empty(), "somebody was met in the first year")
	for i in 12 * B.TICKS_PER_DAY:
		sim.apply_command({"type": "dev_ship"})
		if not sim.ship.landings.is_empty():
			break
		sim.tick()
	check_eq(sim.ship.landings.size(), 1, "ships that came")
	check(Exploring.offer(sim, UP_RIVER).is_empty(), "there is a trip to them before there is smoke")
	sim.news.clear()
	while sim.ship.step < Voyages.Step.SMOKE:
		sim.apply_command({"type": "dev_arrival"})
	check_eq(sim.news.filter(func(item: Dictionary) -> bool: return item["kind"] == "far_smoke").size(), 1, "times that anyone says there is smoke")
	check_eq(ways.call(), [Expedition.Goal.TOWN, Expedition.Goal.RIGHT, UP_RIVER, Expedition.Goal.SPRING], "trips once the ship has come")
	check_eq(Exploring.far_smoke(sim).size(), 1, "columns of smoke")
	check_eq(Widgets.goal_title(sim, UP_RIVER), "Smoke up the Chickahominy", "what the trip is called")
	var far := Exploring.offer(sim, UP_RIVER)
	_go(sim, UP_RIVER)
	check(sim.others[UP_RIVER].is_met, "nobody was met up the Chickahominy")
	check(sim.reports.back()["days"] <= far["days"] and sim.reports.back()["days"] >= far["days"] - 2, "%d days, not %d" % [sim.reports.back()["days"], far["days"]])
	check(ReportWindow.what_happened(sim, sim.reports.back()).contains("met the Chickahominy"), "the report doesn't say so")
	check_eq(sim.meetings.map(func(each: Dictionary) -> String: return each["who"]), [Peoples.CHICKAHOMINY], "meetings")
	check_eq(Widgets.goal_title(sim, UP_RIVER), "To trade with the Chickahominy", "what the trip is called then")
	check(not Exploring.offer(sim, UP_RIVER).is_empty(), "nobody can go back to trade")


## They go past the edge of the map for a day, and can be saved while they are there.
func test_out_of_sight() -> void:
	var sim := _in_autumn()
	sim.apply_command({"type": "explore", "goal": UP_RIVER})
	var party := Exploring.party_to(sim, UP_RIVER)
	while not party.is_beyond():
		sim.tick()
	check(not party.is_bargaining, "they bargain at the edge of the map")
	var loaded := _reload(sim)
	check_eq(loaded.to_json(), sim.to_json(), "the game once loaded")
	for each: Colony in [sim, loaded]:
		while Trading.party_in_town(each) == null:
			each.tick()
		check_eq(each.apply_command({"type": "end_visit"}), "", "leaving")
		check(Exploring.party_to(each, UP_RIVER).is_beyond(), "they are back in sight at once")
		for i in B.BEYOND_TICKS:
			each.tick()
		check(not Exploring.party_to(each, UP_RIVER).is_beyond(), "they never come back")
	check_eq(loaded.to_json(), sim.to_json(), "the same game, played on")


func test_buying_corn() -> void:
	var sim := _in_autumn()
	var trip := Exploring.offer(sim, UP_RIVER)
	check_eq([trip["people"], trip["food"]], [B.TRADERS_GO, 0], "people it takes, and food, as they are fed there")
	check(trip["days"] > Exploring.offer(sim, Expedition.Goal.TOWN)["days"], "the Paspahegh are the closest")
	var party := _bargaining(sim, UP_RIVER)
	check(party.offered.y >= 12, "the Chickahominy have only %d barrels" % party.offered.y)
	var copper := sim.copper
	var asks: int = Trading.quote(sim, party, 0, 10, 0)["copper"]
	check(Trading.trade_problem(sim, party, 0, 1, 0, true) != "", "gifts can be given there")
	check_eq(sim.apply_command({"type": "trade", "seeds": 0, "barrels": 10, "axes": 0, "gift": false}), "", "buying")
	check_eq(sim.copper, copper - asks, "copper left")
	check_eq([sim.others[UP_RIVER].copper_had, sim.neighbors.copper_had], [asks * 100, 0], "who has the copper")
	check(sim.others[UP_RIVER].regard > B.REGARD and sim.neighbors.regard == B.REGARD, "who likes the colony better")
	var had := sim.total_food()
	var corn := sim.total_stored(B.Good.CORN)
	Exploring.hurry_home(sim, party)
	check_eq([sim.total_food(), sim.total_stored(B.Good.CORN)], [had + 10, corn + 10], "food at home, and corn")
	check(ReportWindow.what_happened(sim, sim.reports.back()).contains("10 barrels of corn"), "the report")


## The Paspahegh can see how hungry the men are, and the Chickahominy don't care.
func test_who_asks_more_of_the_hungry() -> void:
	var sim := _in_autumn()
	sim.buildings[0].add(B.Good.FOOD, -sim.buildings[0].amount(B.Good.FOOD))
	check(Exploring.explore_problem(sim, UP_RIVER, Exploring.offer(sim, UP_RIVER)) == "", "those with nothing to eat can't go for corn")
	for them: Neighbors in [sim.neighbors, sim.others[UP_RIVER]]:
		Trading.size_up(sim, them)
	check_eq([sim.neighbors.presses, sim.others[UP_RIVER].presses], [B.PRESSES_OUT, 100], "what they ask, in percent")


func test_copper_falls_everywhere() -> void:
	var sim := _in_autumn()
	sim.neighbors.copper_worth = 70
	sim.ship.at = sim.ship.At.HERE
	sim.ship.landings.append({"day": sim.day()})
	Trading.new_day(sim)
	check_eq(sim.others[UP_RIVER].copper_worth, 70 - B.COPPER_FALLS, "what it is worth up the river")


func test_an_adviser_remembers_them() -> void:
	var sim := _in_autumn()
	var says := func() -> bool: return Advice.for_colony(sim).any(func(each: Array) -> bool: return each[1].contains("somebody's hearths"))
	sim.reports.append({"goal": Expedition.Goal.TOWN, "end": true, "day": sim.day(), "traded": true})
	check(not says.call(), "he speaks of those who have been found")
	sim.others[UP_RIVER].is_met = false
	check(says.call(), "nobody says who else might have corn")
	sim.neighbors.regard = 0
	check(says.call(), "nobody says so when the Paspahegh won't deal with the colony")
	sim.ship.landings.clear()
	sim.tick_count = 137 * B.TICKS_PER_DAY
	check(not says.call(), "he speaks of them in the first year")


## Everything there is to eat, wherever it is.
func test_counting_what_waits_at_the_stages() -> void:
	var sim := _jamestown()
	var had := sim.total_food()
	var stage := Building.new()
	stage.kind = "fishing_stage"
	stage.done = true
	sim.buildings.append(stage)
	stage.add(B.Good.CATCH, 7)
	check_eq(sim.total_food(), had + 7, "barrels")
	check(Widgets.whereabouts(sim, B.FRESH, sim.total_food()).contains("7 at stages and camps"), "where they are: %s" % Widgets.whereabouts(sim, B.FRESH, sim.total_food()))


## What the player sees when they are met, when a party trades with them, and in between.
func test_the_windows() -> void:
	await process_frame
	var sim := _in_autumn()
	var welcome := WelcomeWindow.new()
	var trade := TradeWindow.new()
	var explore := ExploreWindow.new()
	for window: Control in [welcome, trade, explore]:
		root.add_child(window)
	for goal: Expedition.Goal in [UP_RIVER]:
		var people := sim.others[goal].people()
		welcome.open(sim, {"who": sim.others[goal].who, "went": 18, "day": 0})
		check(welcome._title.text.contains(people["name"]) and welcome._welcome.text == people["welcome"], "meeting the %s" % people["name"])
		var party := _bargaining(sim, goal)
		trade.open(sim)
		check(trade._title.text.contains(people["name"]) and trade._mood.text.contains(people["name"]), "trading with the %s" % people["name"])
		check_eq(trade._totals["food"].text, str(party.offered.y), "what the %s have" % people["name"])
		check_eq(sim.apply_command({"type": "end_visit"}), "", "leaving")
		explore.open(sim)
		explore._tab = ExploreWindow.Tab.NEIGHBORS
		explore._whose = goal
		explore.refresh()
		check(explore._history.text == people["history"], "what became of the %s" % people["name"])
		Exploring.hurry_home(sim, party)
	for window: Control in [welcome, trade, explore]:
		window.free()
