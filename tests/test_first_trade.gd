extends "res://tests/test_case.gd"
## How the Paspahegh deal with the English at Jamestown: they come first, have next to nothing
## to sell until their harvest, and then are gone to for corn in the shallop.

const Advice := preload("res://scripts/view/advice.gd")
const B := preload("res://scripts/sim/balance.gd")
const Boats := preload("res://scripts/sim/boats.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Expedition := preload("res://scripts/sim/expedition.gd")
const Exploring := preload("res://scripts/sim/exploring.gd")
const Neighbors := preload("res://scripts/sim/neighbors.gd")
const Place := preload("res://scripts/sim/place.gd")
const Trading := preload("res://scripts/sim/trading.gd")

const TOWN := Expedition.Goal.TOWN
const AUTUMN := 137  ## 28 September.


func _jamestown(seed_value := 1) -> Colony:
	var sim := Colony.new()
	sim.setup(seed_value, Place.jamestown())
	return sim


func _run_until(sim: Colony, is_so: Callable, days: float) -> void:
	for i in int(days * B.TICKS_PER_DAY):
		if is_so.call():
			return
		sim.tick()


func _reload(sim: Colony) -> Colony:
	var loaded := Colony.new()
	loaded.from_dict(JSON.parse_string(sim.to_json()))
	return loaded


## In the autumn, with the neighbors met and at home.
func _in_autumn() -> Colony:
	var sim := _jamestown()
	Trading.meet(sim)
	sim.neighbors.visits = 3
	sim.neighbors.relief_from = -1
	sim.neighbors.ticks_left = 100000
	sim.tick_count = AUTUMN * B.TICKS_PER_DAY
	return sim


func test_they_come_first() -> void:
	for seed_value in 3:
		var sim := _jamestown(seed_value)
		var near := sim.neighbors
		check(Exploring.offer(sim, TOWN).is_empty(), "the smoke is there to be looked into")
		check(Exploring.explore_problem(sim, TOWN, {}).contains("on the way"), "why nobody can go to it")
		_run_until(sim, func() -> bool: return near.visit == Neighbors.Visit.COMING, 3)
		check(not near.is_met and sim.meetings.is_empty(), "they are known before they come")
		check(_reload(sim).to_json() == sim.to_json(), "differs on loading")
		_run_until(sim, func() -> bool: return near.is_met, 7)
		check(near.is_met and near.visit == Neighbors.Visit.HERE, "nobody came in the first week")
		check(sim.day() >= 3 and sim.day() <= 7, "they came on day %d" % sim.day())
		check_eq(sim.meetings.map(func(each: Dictionary) -> Array: return [each["who"], each["went"]]), [[near.who, 0]], "who was met")
		check_eq([near.food, near.seed], [0, 0], "what they brought to sell")
		check(Trading.trade_problem(sim, null, 0, 1, 0, false).contains("haven't come to trade"), "they trade on the first day")
		_run_until(sim, func() -> bool: return near.visit in [Neighbors.Visit.GOING, Neighbors.Visit.AWAY], 1)
		check(near.visit != Neighbors.Visit.HERE, "they are still here a day later")
		check(Exploring.offer(sim, TOWN).is_empty(), "people go to trade before they have come to trade")
		_run_until(sim, func() -> bool: return near.visit == Neighbors.Visit.AWAY, 12)
		near.ticks_left = 1
		_run_until(sim, func() -> bool: return near.visits == 2 and near.visit == Neighbors.Visit.HERE, 12)
		check(Exploring.offer(sim, TOWN).is_empty(), "people go to trade while they are here to do it")
		Trading.end_visit(sim)
		_run_until(sim, func() -> bool: return near.visit == Neighbors.Visit.AWAY, 12)
		check(not Exploring.offer(sim, TOWN).is_empty(), "nobody can go to them once they have been here to trade")
	var elsewhere := Colony.new()
	elsewhere.setup(1)
	check(not Exploring.offer(elsewhere, TOWN).is_empty(), "nobody can go to the smoke in Survival")
	_run_until(elsewhere, func() -> bool: return elsewhere.neighbors.is_met, 12)
	check(not elsewhere.neighbors.is_met, "they come first in Survival too")


## As in 1607, though never again, and nowhere else.
func test_a_hundred_come_armed() -> void:
	var sim := _jamestown()
	var near := sim.neighbors
	_run_until(sim, func() -> bool: return near.visit == Neighbors.Visit.COMING, 3)
	check_eq(near.party_size(), 100, "how many are on the way")
	_run_until(sim, func() -> bool: return near.is_met, 7)
	check_eq(near.party_size(), 100, "how many came")
	check_eq(sim.news.filter(func(item: Dictionary) -> bool: return item["kind"] == "armed_men").size(), 1, "how often the alarm was raised")
	check_eq(_reload(sim).neighbors.party_size(), 100, "how many there are on loading")
	Trading.end_visit(sim)
	check_eq(near.party_size(), 100, "how many go home")
	_run_until(sim, func() -> bool: return near.visit == Neighbors.Visit.AWAY, 10)
	near.ticks_left = 1
	_run_until(sim, func() -> bool: return near.visit == Neighbors.Visit.COMING, 2)
	check_eq([near.visit, near.party_size()], [Neighbors.Visit.COMING, B.VISITORS], "how many come the next time")
	var elsewhere := Colony.new()
	elsewhere.setup(1)
	Trading.invite(elsewhere)
	check_eq(elsewhere.neighbors.party_size(), B.VISITORS, "how many come in Survival")


## They don't mind that nobody buys what little they bring.
func test_little_to_sell_until_the_harvest() -> void:
	var sim := _jamestown()
	var near := sim.neighbors
	var dice := RandomNumberGenerator.new()
	var most := {}
	for day: int in [20, 60, 100, AUTUMN]:
		for i in 30:
			most[day] = maxi(most.get(day, 0), near.food_to_spare(day, dice))
	check(most[20] <= 6 and most[60] <= 6 and most[100] <= 12, "the most they have before it: %s" % most)
	check(most[AUTUMN] >= 20, "the most they have after it: %s" % most)
	check(near.is_lean(20) and near.is_lean(100) and not near.is_lean(AUTUMN) and not near.is_lean(240), "when they say so")
	check(not Neighbors.new().is_lean(60), "elsewhere too")
	for brought: Array in [[B.LITTLE_TO_SELL - 1, 0], [B.LITTLE_TO_SELL, B.REGARD_NO_TRADE]]:
		near.regard = 50
		near.pleased = false
		near.food = brought[0]
		near.leave()
		check_eq(near.regard, 50 + int(brought[1]), "going home with %d barrels unsold" % brought[0])


func test_to_their_town_by_boat() -> void:
	var sim := _in_autumn()
	var near := sim.neighbors
	var trip := Exploring.offer(sim, TOWN)
	check(trip["boat"] and trip["people"] == B.TRADERS_GO and trip["days"] <= 7, "the trip: %s people, %s days" % [trip["people"], trip["days"]])
	check(trip["route"].all(sim.map.is_water), "it goes over land")
	check_eq(sim.apply_command({"type": "explore", "goal": TOWN}), "", "setting out")
	check(Boats.problem(sim) != "", "the shallop is still free")
	_run_until(sim, func() -> bool: return Trading.party_in_town(sim) != null, 7)
	var party := Trading.party_in_town(sim)
	check(party != null, "they never got there")
	if party == null:
		return
	check(sim.map.is_explored(sim.map.town), "nobody saw the town")
	check(party.offered.y >= 10, "it has %d barrels for them" % party.offered.y)
	var there: int = Trading.quote(sim, party, 0, 8, 0)["copper"]
	check(there < int(Trading.quote(sim, null, 0, 8, 0)["copper"]), "it costs as much as at home")
	near.regard = 50
	check_eq(sim.apply_command({"type": "trade", "seeds": 0, "barrels": 8, "axes": 0, "gift": false}), "", "a bargain")
	check_eq(near.regard, 50 + B.REGARD_TRADED, "what they think of it")
	check_eq(_reload(sim).neighbors.last_deal, sim.day(), "the day of it, on loading")
	var before := sim.food_bought
	_run_until(sim, func() -> bool: return sim.parties.is_empty(), 7)
	check(sim.parties.is_empty() and Boats.is_free(sim), "they never came home")
	check_eq([before, sim.reports.back()["food"]], [8, 8], "what they brought")
	# Going again at once for a barrel doesn't make them fonder still.
	near.regard = 50
	sim.apply_command({"type": "explore", "goal": TOWN})
	_run_until(sim, func() -> bool: return Trading.party_in_town(sim) != null, 7)
	sim.apply_command({"type": "trade", "seeds": 0, "barrels": 1, "axes": 0, "gift": false})
	check_eq(near.regard, 50, "what they think of another so soon")


func test_an_adviser_says_when_to_go() -> void:
	var says := func(sim: Colony) -> bool:
		return Advice.for_colony(sim).any(func(each: Array) -> bool: return String(each[1]).contains("have their harvest in"))
	var sim := _in_autumn()
	check(says.call(sim), "nobody says that there is corn to be had")
	sim.copper = 0
	check(not says.call(sim), "said with no copper")
	sim.copper = 40
	sim.tick_count = 47 * B.TICKS_PER_DAY
	check(not says.call(sim), "said in June")
	sim.tick_count = AUTUMN * B.TICKS_PER_DAY
	sim.apply_command({"type": "explore", "goal": TOWN})
	check(not says.call(sim), "said with a party on the way")
