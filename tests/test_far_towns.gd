extends "res://tests/test_case.gd"
## The Kecoughtan and the Chickahominy, who live past the edge of the map at Jamestown: finding
## them in the shallop, and going back to them for corn.

const Advice := preload("res://scripts/view/advice.gd")
const B := preload("res://scripts/sim/balance.gd")
const Boats := preload("res://scripts/sim/boats.gd")
const Building := preload("res://scripts/sim/building.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Expedition := preload("res://scripts/sim/expedition.gd")
const ExploreWindow := preload("res://scripts/view/explore_window.gd")
const Exploring := preload("res://scripts/sim/exploring.gd")
const Food := preload("res://scripts/sim/food.gd")
const Orders := preload("res://scripts/sim/orders.gd")
const Peoples := preload("res://scripts/sim/peoples.gd")
const Place := preload("res://scripts/sim/place.gd")
const ReportWindow := preload("res://scripts/view/report_window.gd")
const TradeWindow := preload("res://scripts/view/trade_window.gd")
const Trading := preload("res://scripts/sim/trading.gd")
const WelcomeWindow := preload("res://scripts/view/welcome_window.gd")
const Widgets := preload("res://scripts/view/widgets.gd")

const MOUTH := Expedition.Goal.MOUTH
const UP_RIVER := Expedition.Goal.UP_RIVER
const DOWN := Expedition.Goal.LEFT  ## Along the shore, at Jamestown.
const AUTUMN := 150  ## 28 September.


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
	sim.neighbors.relief_from = -1
	sim.neighbors.ticks_left = 100000
	sim.apply_command({"type": "dev_meet"})
	sim.tick_count = AUTUMN * B.TICKS_PER_DAY
	return sim


func _reload(sim: Colony) -> Colony:
	var loaded := Colony.new()
	loaded.from_dict(JSON.parse_string(sim.to_json()))
	return loaded


## As it is once the first ship has come, and told of their smoke.
func _second_year() -> Colony:
	var sim := _jamestown()
	sim.ship.landings.append({"day": sim.day()})
	return sim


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
	check_eq([sim.others[MOUTH].who, sim.others[UP_RIVER].who], [Peoples.KECOUGHTAN, Peoples.CHICKAHOMINY], "who")
	for goal: Expedition.Goal in [MOUTH, UP_RIVER]:
		check(Exploring.offer(sim, goal).is_empty(), "there is a trip to people nobody has seen")
		check(sim.apply_command({"type": "explore", "goal": goal}) != "", "a party goes to people nobody has seen")
	check(Exploring.far_smoke(sim).is_empty(), "their smoke shows in the first year")
	var elsewhere := Colony.new()
	elsewhere.setup(1)
	check(elsewhere.others.is_empty(), "they live in Survival too")
	check(Exploring.offer(elsewhere, MOUTH).is_empty(), "a trip to nobody")
	check(Exploring.has_explored(elsewhere, MOUTH), "there seems to be more to find")


## In the first year the ways that lead there find nobody. Then there is a trip to each.
func test_finding_them() -> void:
	var sim := _jamestown()
	for goal: Expedition.Goal in [DOWN, DOWN, Expedition.Goal.RIVER]:
		_go(sim, goal)
	check(sim.meetings.is_empty(), "somebody was met in the first year")
	check(Exploring.offer(sim, MOUTH).is_empty(), "there is a trip to them before a ship has come")
	sim = _second_year()
	check_eq(Exploring.far_smoke(sim).size(), 2, "columns of smoke")
	check_eq([Widgets.goal_title(sim, MOUTH), Widgets.goal_title(sim, UP_RIVER)], ["Smoke at the mouth of the James", "Smoke up the Chickahominy"], "what the trips are called")
	var far := Exploring.offer(sim, MOUTH)
	_go(sim, MOUTH)
	check(sim.others[MOUTH].is_met and not sim.others[UP_RIVER].is_met, "who was met down the river")
	check(sim.reports.back()["days"] <= far["days"] and sim.reports.back()["days"] >= far["days"] - 2, "%d days, not %d" % [sim.reports.back()["days"], far["days"]])
	check(ReportWindow.what_happened(sim, sim.reports.back()).contains("met the Kecoughtan"), "the report doesn't say so")
	_go(sim, UP_RIVER)
	check(sim.others[UP_RIVER].is_met, "nobody was met up the Chickahominy")
	check_eq(sim.meetings.map(func(each: Dictionary) -> String: return each["who"]), [Peoples.KECOUGHTAN, Peoples.CHICKAHOMINY], "meetings")
	check_eq(Widgets.goal_title(sim, UP_RIVER), "To trade with the Chickahominy", "what the trip is called then")
	check(not Exploring.offer(sim, MOUTH).is_empty() and not Exploring.offer(sim, UP_RIVER).is_empty(), "nobody can go back to trade")


## They go past the edge of the map for a day, and can be saved while they are there.
func test_out_of_sight() -> void:
	var sim := _in_autumn()
	sim.apply_command({"type": "explore", "goal": MOUTH})
	var party := Exploring.party_to(sim, MOUTH)
	while not party.is_beyond():
		sim.tick()
	check(not party.is_bargaining, "they bargain at the edge of the map")
	var loaded := _reload(sim)
	check_eq(loaded.to_json(), sim.to_json(), "the game once loaded")
	for each: Colony in [sim, loaded]:
		while Trading.party_in_town(each) == null:
			each.tick()
		check_eq(each.apply_command({"type": "end_visit"}), "", "leaving")
		check(Exploring.party_to(each, MOUTH).is_beyond(), "they are back in sight at once")
		for i in B.BEYOND_TICKS:
			each.tick()
		check(not Exploring.party_to(each, MOUTH).is_beyond(), "they never come back")
	check_eq(loaded.to_json(), sim.to_json(), "the same game, played on")


func test_buying_corn() -> void:
	var sim := _in_autumn()
	var trip := Exploring.offer(sim, UP_RIVER)
	check_eq([trip["people"], trip["food"]], [B.TRADERS_GO, 0], "people it takes, and food, as they are fed there")
	check(trip["days"] > Exploring.offer(sim, MOUTH)["days"], "the Chickahominy are the farther")
	check(Exploring.offer(sim, MOUTH)["days"] > Exploring.offer(sim, Expedition.Goal.TOWN)["days"], "the Paspahegh are the closest")
	var party := _bargaining(sim, UP_RIVER)
	check(party.offered.y >= 12, "the Chickahominy have only %d barrels" % party.offered.y)
	var copper := sim.copper
	var asks: int = Trading.quote(sim, party, 0, 10, 0)["copper"]
	check(Trading.trade_problem(sim, party, 0, 1, 0, true) != "", "gifts can be given there")
	check_eq(sim.apply_command({"type": "trade", "seeds": 0, "barrels": 10, "axes": 0, "gift": false}), "", "buying")
	check_eq(sim.copper, copper - asks, "copper left")
	check_eq([sim.others[UP_RIVER].copper_had, sim.neighbors.copper_had, sim.others[MOUTH].copper_had], [asks * 100, 0, 0], "who has the copper")
	check(sim.others[UP_RIVER].regard > B.REGARD and sim.neighbors.regard == B.REGARD, "who likes the colony better")
	var had := sim.total_food()
	Exploring.hurry_home(sim, party)
	check_eq(sim.total_food(), had + 10, "food at home")
	check(ReportWindow.what_happened(sim, sim.reports.back()).contains("10 barrels of food"), "the report")


## The Kecoughtan can see how hungry the men are, and the Chickahominy don't care.
func test_who_asks_more_of_the_hungry() -> void:
	var sim := _in_autumn()
	sim.buildings[0].add(B.Good.FOOD, -sim.buildings[0].amount(B.Good.FOOD))
	check(Exploring.explore_problem(sim, MOUTH, Exploring.offer(sim, MOUTH)) == "", "those with nothing to eat can't go for corn")
	for goal: int in sim.others:
		Trading.size_up(sim, sim.others[goal])
	check_eq([sim.others[MOUTH].presses, sim.others[UP_RIVER].presses], [B.PRESSES_OUT, 100], "what they ask, in percent")
	var most := {}
	for goal: int in sim.others:
		most[goal] = sim.others[goal].food_to_spare(sim.day(), sim.rng) * int(sim.others[goal].people()["spares"]) / 100
	check(most[UP_RIVER] > most[MOUTH], "what they have: %s" % most)


func test_copper_falls_everywhere() -> void:
	var sim := _in_autumn()
	sim.neighbors.copper_worth = 70
	sim.ship.at = sim.ship.At.HERE
	sim.ship.landings.append({"day": sim.day()})
	Trading.new_day(sim)
	check_eq(sim.others[MOUTH].copper_worth, 70 - B.COPPER_FALLS, "what it is worth at the river's mouth")


func test_an_adviser_remembers_them() -> void:
	var sim := _in_autumn()
	var says := func() -> bool: return Advice.for_colony(sim).any(func(each: Array) -> bool: return each[1].contains("feasted us"))
	sim.reports.append({"goal": Expedition.Goal.TOWN, "end": true, "day": sim.day(), "traded": true})
	check(not says.call(), "he speaks of those who have been found")
	sim.others[MOUTH].is_met = false
	check(not says.call(), "he speaks of them in the first year")
	sim.ship.landings.append({"day": sim.day()})
	check(says.call(), "nobody says who else might have corn")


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
	for goal: Expedition.Goal in [MOUTH, UP_RIVER]:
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
