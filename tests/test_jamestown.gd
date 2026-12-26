extends "res://tests/test_colony.gd"
## What is only so at Jamestown: a river that is deadly in summer and fresh from September,
## and neighbors who bring corn unasked, press the hungry and tire of copper. Shares the
## helpers of the other colony tests, but only runs its own.

const Voyages := preload("res://scripts/sim/voyages.gd")
const Advice := preload("res://scripts/view/advice.gd")
const Calendar := preload("res://scripts/sim/calendar.gd")
const Expedition := preload("res://scripts/sim/expedition.gd")
const Neighbors := preload("res://scripts/sim/neighbors.gd")
const Place := preload("res://scripts/sim/place.gd")
const Trading := preload("res://scripts/sim/trading.gd")
const Water := preload("res://scripts/sim/water.gd")
const Widgets := preload("res://scripts/view/widgets.gd")


func _runs(method_name: String) -> bool:
	return method_name.begins_with("test_jamestown_")


## Nobody gets hungry there, so that only what is being tested changes.
func _jamestown() -> Colony:
	var sim := Colony.new()
	sim.setup(1, Place.jamestown())
	sim.apply_command({"type": "dev_needs", "on": false})
	return sim


## Jumps to a day of the first year, without what happens between.
func _skip_to(sim: Colony, day: int) -> void:
	sim.tick_count += (day - sim.day()) * B.TICKS_PER_DAY


func _told(sim: Colony, kind: String) -> bool:
	return sim.news.any(func(item: Dictionary) -> bool: return item["kind"] == kind)


func _reload(sim: Colony) -> Colony:
	var loaded := Colony.new()
	loaded.from_dict(JSON.parse_string(sim.to_json()))
	return loaded


func test_jamestown_the_river() -> void:
	var sim := _jamestown()
	var elsewhere := _colony()
	check_eq(Water.shore_water(sim), B.Water.POOR, "the river in May")
	for day in 365:
		_skip_to(sim, day)
		_skip_to(elsewhere, day)
		var month: int = Calendar.date(day)["month"]
		if month >= 9 or month <= 4:
			check_eq(Water.shore_water(sim), B.Water.SWEET, "the river on day %d" % day)
			check(Water.shore_water(elsewhere) > B.Water.SWEET, "another shore is sweet on day %d" % day)
		check(Water.river_water(sim) <= Water.shore_water(sim), "it is worse above the tide on day %d" % day)
	check(Water.harm(sim, B.Water.UNBEARABLE) > Water.harm(elsewhere, B.Water.UNBEARABLE), "no worse than any other shore")
	check(_reload(sim).is_tidal, "forgotten on loading")


func test_jamestown_the_river_is_told_of() -> void:
	var sim := _jamestown()
	_skip_to(sim, 109)
	check(not _told(sim, "river_fresh"), "told too soon")
	_run(sim, 2)
	check(_told(sim, "river_fresh"), "nobody says that the river is fresh")
	check(Widgets.water_here(sim, sim.map.landing).contains("sweet"), "what the ground says of it")
	var elsewhere := _colony()
	_skip_to(elsewhere, 109)
	_run(elsewhere, 2)
	check(not _told(elsewhere, "river_fresh"), "told of a shore that isn't fresh")


func test_jamestown_corn_unasked() -> void:
	var sim := _jamestown()
	Trading.meet(sim)
	_skip_to(sim, B.RELIEF_FROM - 2)
	check(not Trading.has_relief(sim), "they would give corn before their harvest")
	_skip_to(sim, B.RELIEF_FROM + 1)
	check(Trading.has_relief(sim), "they have none to give")
	var party := Expedition.new()
	var beach := sim.buildings[0]
	beach.stock.clear()
	sim.apply_command({"type": "dev_stock", "good": B.Good.FOOD, "count": 200})
	Trading.give_relief(sim, party)
	check_eq(party.given, 0, "barrels given to those with plenty")
	check(Trading.has_relief(sim), "none is left for them when they need it")
	beach.stock.clear()
	Trading.give_relief(sim, party)
	check_eq(party.given, B.RELIEF, "barrels given to the hungry")
	check(not Trading.has_relief(sim), "there is more for the next who come")
	check(_reload(sim).to_json() == sim.to_json(), "differs on loading")


## In September they carry it to the colony, though it is their harvest and they come for nothing else.
func test_jamestown_corn_is_brought() -> void:
	for barrels: int in [0, 2000]:
		var sim := _jamestown()
		Trading.meet(sim)
		_skip_to(sim, B.RELIEF_FROM + 1)
		var near := sim.neighbors
		near.visit = Neighbors.Visit.AWAY
		near.ticks_left = 1
		for each in sim.buildings:
			each.stock.clear()
		sim.buildings[0].add(B.Good.FOOD, barrels)
		check_eq(Trading.would_relieve(sim), barrels == 0, "whether they would, with %d barrels" % barrels)
		Trading.update_neighbors(sim)
		check_eq(near.visit, Neighbors.Visit.AWAY, "they come to trade in their harvest")
		Trading.new_day(sim)
		if barrels > 0:
			check_eq(near.visit, Neighbors.Visit.AWAY, "they bring corn to those with plenty")
			check(Trading.has_relief(sim), "none is left for when they need it")
			continue
		check_eq([near.visit, near.given], [Neighbors.Visit.COMING, B.RELIEF], "who comes, and with what")
		near.pos = Vector2(near.path[-1])
		near.path.clear()
		Trading.update_neighbors(sim)
		check_eq(sim.total_stored(B.Good.CORN), B.RELIEF, "barrels of corn they brought")
		check_eq(near.presses, 100, "what they ask for more that day")
		Trading.end_visit(sim)
		near.visit = Neighbors.Visit.AWAY
		check(not Trading.would_relieve(sim), "they bring it twice")


func test_jamestown_no_corn_for_an_enemy() -> void:
	var sim := _jamestown()
	Trading.meet(sim)
	sim.neighbors.regard = B.REGARD_REFUSES - 5
	_skip_to(sim, B.RELIEF_FROM + 1)
	check(not Trading.has_relief(sim), "they give corn to people they hate")
	sim.neighbors.regard = 50
	check(Trading.has_relief(sim), "they won't give it once it is put right")
	# Nobody has any for a colony anywhere else.
	var elsewhere := _colony()
	Trading.meet(elsewhere)
	_skip_to(elsewhere, B.RELIEF_FROM + 1)
	check(not Trading.has_relief(elsewhere), "they give it to another colony")


func test_jamestown_they_press_the_hungry() -> void:
	var sim := _jamestown()
	var near := sim.neighbors
	Trading.meet(sim)
	Trading.size_up(sim, sim.neighbors)
	check_eq(near.presses, 100, "what they ask of a colony with food")
	var fair := near.quote(sim.day(), 0, 5, 0, 20)["copper"] as int
	var for_axe := near.axe_price(sim.day())
	sim.buildings[0].add(B.Good.FOOD, 5 - sim.buildings[0].amount(B.Good.FOOD))
	Trading.size_up(sim, sim.neighbors)
	check_eq(near.presses, B.PRESSES_OUT, "what they ask of one with none")
	var dear := near.quote(sim.day(), 0, 5, 0, 20)["copper"] as int
	check(dear >= fair * 17 / 10 and dear <= fair * 23 / 10, "%d copper, and %d of the starving" % [fair, dear])
	check(near.axe_price(sim.day()) < for_axe, "an axe buys the starving as much")
	var elsewhere := _colony()
	elsewhere.buildings[0].add(B.Good.FOOD, 5 - elsewhere.buildings[0].amount(B.Good.FOOD))
	Trading.size_up(elsewhere, elsewhere.neighbors)
	check_eq(elsewhere.neighbors.presses, 100, "what others ask of the starving")


func test_jamestown_sailors_spoil_the_price() -> void:
	var sim := _jamestown()
	var near := sim.neighbors
	Trading.meet(sim)
	_run(sim, 5)
	check_eq(near.copper_worth, 100, "while the ship that brought them is here")
	var before := near.copper_price(0)
	_skip_to(sim, 187)
	check(Advice.for_colony(sim).any(func(each: Array) -> bool: return String(each[1]).contains("on the sly")), "nobody warns of it")
	_skip_to(sim, 227)
	near.copper_had = 0
	sim.ship.at = sim.ship.At.SEA
	sim.apply_command({"type": "dev_ship"})
	_run_until(sim, func() -> bool: return not sim.ship.landings.is_empty(), 3)
	while sim.ship.step < Voyages.Step.SMOKE:
		sim.apply_command({"type": "dev_arrival"})
	_run(sim, B.COPPER_HOLDS - 1)
	check_eq(near.copper_worth, 100, "while there is still time to spend it")
	_run(sim, 2)
	check(near.copper_worth < 100 and near.copper_worth > B.COPPER_LEFT, "it goes down at once, or not at all")
	check(_told(sim, "copper_falls"), "no word of it")
	_run_until(sim, func() -> bool: return not sim.ship.is_about(), B.SHIP_STAYS + 3)
	check_eq(near.copper_worth, B.COPPER_LEFT, "once they have sailed")
	near.copper_had = 0
	check(near.copper_price(0) >= before * 2 - 1, "a barrel costs %d, and cost %d" % [near.copper_price(0), before])
	check_eq(_reload(sim).neighbors.copper_worth, B.COPPER_LEFT, "on loading")
	check(not Advice.for_colony(sim).any(func(each: Array) -> bool: return String(each[1]).contains("on the sly")), "they warn of it afterwards")
