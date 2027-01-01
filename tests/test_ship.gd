extends "res://tests/test_colony.gd"
## Ships from England: when they come, what they bring, and how the orders decide
## it. Shares the helpers of the other colony tests, but only runs its own.

const Widgets := preload("res://scripts/view/widgets.gd")
const Expedition := preload("res://scripts/sim/expedition.gd")
const Exploring := preload("res://scripts/sim/exploring.gd")
const Calendar := preload("res://scripts/sim/calendar.gd")
const Orders := preload("res://scripts/sim/orders.gd")
const Place := preload("res://scripts/sim/place.gd")
const Ship := preload("res://scripts/sim/ship.gd")
const Voyages := preload("res://scripts/sim/voyages.gd")


func _runs(method_name: String) -> bool:
	return method_name.begins_with("test_ship_")


## Has a ship come in now.
func _land(sim: Colony) -> Dictionary:
	sim.apply_command({"type": "dev_ship"})
	var before := sim.ship.landings.size()
	_run_until(sim, func() -> bool: return sim.ship.landings.size() > before, 3)
	return sim.ship.landings.back()


## Waits for the one that is here to sail out of sight.
func _see_off(sim: Colony) -> void:
	_run_until(sim, func() -> bool: return not sim.ship.is_about(), B.SHIP_STAYS + 3)


func test_ship_comes_when_it_is_expected() -> void:
	var dates := {}
	for seed_value in 80:
		var ship := Ship.new()
		ship.plan(seed_value, 0)
		dates[ship.due] = true
		check(ship.due >= B.FIRST_SHIP.x and ship.due <= B.FIRST_SHIP.y, "seed %d: due on day %d" % [seed_value, ship.due])
		var widest := 0
		var was := 1000
		for today in ship.due:
			var expected := ship.expected(today)
			check(expected.x <= ship.due and expected.y >= ship.due, "seed %d: due on day %d, expected %s on day %d" % [seed_value, ship.due, expected, today])
			if Calendar.date(today)["day"] == 1:
				var width := expected.y - expected.x
				check(width <= was, "seed %d: less is known on day %d than a month before" % [seed_value, today])
				was = width
				widest = maxi(widest, width)
		check(widest >= 60 and was <= 25, "seed %d: the guess goes from %d days wide to %d" % [seed_value, widest, was])
	check(dates.size() > 30, "only %d different days" % dates.size())
	check_eq(Calendar.text(B.FIRST_SHIP.x), "20 December 1607", "the earliest")
	check_eq(Calendar.text(B.FIRST_SHIP.y), "15 February 1608", "the latest")


func test_ship_comes_in_unloads_and_goes() -> void:
	var sim := _colony(3)
	var names := {}
	sim.tick_count = (sim.ship.due - 1) * B.TICKS_PER_DAY
	var before := [sim.buildings[0].food(), Tools.total(sim, B.Good.AXE), sim.copper]
	_run_until(sim, func() -> bool: return sim.ship.is_about(), 3)
	check_eq(sim.day(), sim.ship.due, "the day it is seen")
	check_eq(_kinds(sim).back(), "sail", "the news")
	check_eq(sim.settlers.size(), 100, "people before it lands")
	_run(sim, 1.1)
	check_eq(sim.ship.at, Ship.At.HERE, "where it is a day later")
	var cargo := B.FIRST_CARGO
	check_eq(sim.buildings[0].food() - before[0], cargo["food"], "food landed")
	check_eq(Tools.total(sim, B.Good.AXE) - before[1], cargo["axes"], "axes landed")
	check_eq(sim.copper - before[2], cargo["copper"], "copper landed")
	check_eq(sim.settlers.size(), 100 + cargo["people"], "people after it lands")
	var ids := {}
	for settler in sim.settlers:
		ids[settler.id] = true
		names[settler.name] = true
		check(sim.map.is_walkable(settler.cell()), "%s came ashore in the sea" % settler.name)
		for friend in settler.friends:
			check(sim.settler_by_id(friend) != null and friend != settler.id, "%s is friends with nobody" % settler.name)
	check(ids.size() == sim.settlers.size() and names.size() == ids.size(), "two people are the same")
	check(sim.settlers.slice(100).any(func(each: Settler) -> bool: return each.skill == B.Skill.CARPENTER), "no carpenters came")

	# Newcomers work like anyone else.
	var store := _place(sim, sim.map.landing - Vector2i(8, 0))
	_supply(sim, store)
	var team: Array[int] = []
	for settler in sim.settlers.slice(-20):
		team.append(settler.id)
	check_eq(_send(sim, store, team), "", "sending newcomers to build")
	_run(sim, 3)
	check(store.work > 0, "newcomers did no work")

	_run(sim, B.SHIP_STAYS)
	check(_kinds(sim).has("ship_left") and not sim.ship.is_about(), "it hasn't sailed")
	var wait := sim.ship.due - sim.day()
	check(wait > B.NEXT_SHIP.x - 5 and wait <= B.NEXT_SHIP.y, "the next comes in %d days" % wait)


func _kinds(sim: Colony) -> Array:
	return sim.news.map(func(item: Dictionary) -> String: return item["kind"])


## The ships that came to Jamestown brought more mouths than food.
func test_ship_food_for_jamestown() -> void:
	var sim := Colony.new()
	sim.setup(1, Place.jamestown())
	var loaded := Colony.new()
	loaded.from_dict(JSON.parse_string(sim.to_json()))
	for each: Colony in [sim, loaded]:
		each.apply_command({"type": "dev_needs", "on": false})
		_run(each, 54)  # Until the one that brought them has sailed.
		var food := each.buildings[0].food()
		var landing := _land(each)
		check_eq(landing["food"], Voyages.JAMESTOWN[0]["food"], "food from the first ship")
		check_eq(landing["people"], Voyages.JAMESTOWN[0]["people"], "people from it")
		check(each.buildings[0].food() - food <= landing["food"], "more was landed than it says")


func test_ship_orders_decide_the_next_cargo() -> void:
	var sim := _colony()
	check_eq(Orders.current(sim), Orders.LISTS[0], "the first orders")
	check(Orders.current(sim).all(func(order: Orders.Order) -> bool: return order == Orders.Order.SURVIVORS or not Orders.is_met(sim, order)), "something is done already")
	for kind: String in [Defs.STOREHOUSE]:
		sim.apply_command({"type": "dev_unlock", "on": true})
		sim.apply_command({"type": "dev_reveal"})
		var built := _place(sim, sim.map.landing - Vector2i(8 if kind == Defs.STOREHOUSE else 0, 0), kind)
		check(not Orders.is_met(sim, Orders.Order.STOREHOUSE) or kind != Defs.STOREHOUSE, "a site counts as built")
		sim.apply_command({"type": "dev_finish", "id": built.id})
	var first := _land(sim)
	check_eq(first["met"], [Orders.Order.STOREHOUSE, Orders.Order.SURVIVORS] as Array[int], "orders carried out")
	check_eq(first["missed"].size(), 2, "orders not carried out")
	check_eq(first["food"], B.FIRST_CARGO["food"], "the first cargo, whatever was done")

	# Two out of four were done, and that is what the next one goes by.
	check_eq(Orders.current(sim), Orders.LISTS[1], "the second orders")
	_see_off(sim)
	var second := _land(sim)
	for what: String in B.CARGO:
		check_eq(second[what], B.CARGO[what][2], "%s for two orders" % what)
	check_eq(second["met"].size(), 0, "orders carried out the second time")
	_see_off(sim)
	check_eq(_land(sim)["food"], B.CARGO["food"][0], "food for no orders at all")
	_see_off(sim)
	_land(sim)
	check_eq(Orders.current(sim), Orders.LISTS[2], "the last list goes on for good")
	for what: String in B.CARGO:
		for i in 4:
			check(B.CARGO[what][i] <= B.CARGO[what][i + 1], "more orders bring less %s" % what)


func test_ship_orders_can_be_followed() -> void:
	var sim := _colony()
	var bunkhouse := _place(sim, sim.map.landing - Vector2i(8, 0), Defs.BUNKHOUSE)
	sim.settlers = sim.settlers.slice(0, 10)
	sim.apply_command({"type": "dev_finish", "id": bunkhouse.id})
	_run(sim, 1)
	check_eq(Orders.progress(sim, Orders.Order.HOUSES), Vector2i(10, 10), "housed")
	sim.apply_command({"type": "dev_regard", "regard": B.ORDER_REGARD - 1})
	check(not Orders.is_met(sim, Orders.Order.FRIENDS), "friends too soon")
	sim.apply_command({"type": "dev_regard", "regard": B.ORDER_REGARD})
	check(Orders.is_met(sim, Orders.Order.FRIENDS), "not friends yet")

	# A harvest counts until there is another, whenever the ship comes.
	sim.corn_grown = B.ORDER_HARVEST
	check(Orders.is_met(sim, Orders.Order.HARVEST), "this season's harvest")
	_run_until(sim, func() -> bool: return sim.day() >= 340, 400)
	check(Orders.is_met(sim, Orders.Order.HARVEST), "last season's harvest, by %s" % Calendar.text(sim.day()))
	_run_until(sim, func() -> bool: return sim.day() >= 705, 400)
	check(not Orders.is_met(sim, Orders.Order.HARVEST), "a harvest from two years ago")


func test_ship_doesnt_come_for_nobody() -> void:
	var sim := _colony()
	sim.settlers.clear()
	sim.apply_command({"type": "dev_ship"})
	_run(sim, 5)
	check(not sim.ship.is_about() and sim.is_lost(), "a ship came to an empty shore")


func test_ship_saves() -> void:
	var sim := _hungry_colony(4)
	for step in 8:
		sim.apply_command({"type": "dev_ship"})
		_run(sim, [0.4, 1.0, 4.2, 0.1][step % 4])
		var loaded := Colony.new()
		loaded.from_dict(JSON.parse_string(sim.to_json()))
		check(loaded.to_json() == sim.to_json(), "differs on loading at step %d" % step)
		_run(sim, 2)
		_run(loaded, 2)
		check(loaded.to_json() == sim.to_json(), "drifts after loading at step %d" % step)
	check(sim.ship.landings.size() >= 2, "only %d ships came" % sim.ship.landings.size())


## The staves London asked for go aboard the second ship, if there are enough of them.
func test_ship_takes_staves() -> void:
	var sim := _colony()
	_land(sim)
	check(Orders.current(sim).has(Orders.Order.STAVES), "no staves asked for")
	check(not Orders.is_met(sim, Orders.Order.STAVES), "they are there already")
	_see_off(sim)
	sim.apply_command({"type": "dev_staves", "count": B.ORDER_STAVES + 5})
	check(Orders.is_met(sim, Orders.Order.STAVES), "the staves aren't counted")
	_land(sim)
	check(sim.ship.landings.back()["met"].has(Orders.Order.STAVES), "they weren't counted when the ship came")
	check_eq(sim.staves, 5, "staves left after the ship took them")


## Where there is no river, they are told to learn the country instead.
func test_ship_no_river() -> void:
	var place := Place.new()
	place.has_river = false
	var sim := Colony.new()
	sim.setup(3, place)
	check(not Orders.current(sim).has(Orders.Order.RIVER) and Orders.current(sim).has(Orders.Order.COUNTRY), "the orders without a river: %s" % [Orders.current(sim)])


## At Jamestown the river above them is the James, and going up it is what London asked.
func test_ship_the_river_at_jamestown() -> void:
	var sim := Colony.new()
	sim.setup(1, Place.jamestown())
	var up := Exploring.river_goal(sim)
	check(Orders.current(sim).has(Orders.Order.RIVER), "they aren't told to discover the river")
	check_eq(Widgets.goal_title(sim, up), "Up the James, northwestward", "what the way is called")
	check_eq(Widgets.goal_title(sim, Expedition.Goal.LEFT), "Down the James, southeastward", "and the other")
	check(not Exploring.knows_river(sim), "they know of the Chickahominy already")
	var way := Exploring.way_to(sim, up)
	var days: int = Exploring.offer(sim, up)["days"]
	check(days >= 4 and days <= 9, "%d days up it and back" % days)
	check(WorldMap.distance(way.back(), sim.map.course[0]) < 30.0, "they stop at %s, and the Chickahominy is at %s" % [way.back(), sim.map.course[0]])
	check(not Orders.is_met(sim, Orders.Order.RIVER), "it is discovered already")
	sim.reports.append({"goal": up, "end": true})
	check(not Orders.is_met(sim, Orders.Order.RIVER), "going up it is enough")
	sim.reports.append({"goal": Expedition.Goal.LEFT, "end": true})
	check(Orders.is_met(sim, Orders.Order.RIVER), "going up and down the James doesn't count")
	check(Exploring.knows_river(sim), "they don't know of the Chickahominy, having been to its mouth")
	var loaded := Colony.new()
	loaded.from_dict(sim.to_dict())
	check_eq(Widgets.goal_title(loaded, up), "Up the James, northwestward", "what it is called once loaded")


## At Jamestown the ship that brought them lies at the landing place until 22 June, as
## Newport's did, and the first ship from England comes when it would have anyway.
func test_ship_newport_sails() -> void:
	var place: Place = Place.jamestown()
	var sim := Colony.new()
	sim.setup(5, place)
	var plain := Colony.new()
	plain.setup(5, Place.new())
	check_eq(sim.ship.at, Ship.At.HERE, "the ship at the start")
	check(not plain.ship.is_about(), "a ship at the start without one")
	var due := sim.ship.due
	sim.apply_command({"type": "dev_needs", "on": false})
	_run_until(sim, func() -> bool: return sim.ship.at != Ship.At.HERE, 60)
	check_eq(Calendar.text(sim.day()), "22 June 1607", "the day it sails")
	check(sim.news.any(func(item: Dictionary) -> bool: return item["kind"] == "ship_left"), "no word of it")
	_run_until(sim, func() -> bool: return not sim.ship.is_about(), 3)
	check_eq(sim.ship.due, due, "when the next is due")
	check(sim.ship.landings.is_empty(), "it landed something")

