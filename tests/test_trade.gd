extends "res://tests/test_colony.gd"
## Trading with the neighbors. Shares the helpers of the other colony tests, but
## only runs its own.

const Calendar := preload("res://scripts/sim/calendar.gd")
const Neighbors := preload("res://scripts/sim/neighbors.gd")
const Tasks := preload("res://scripts/sim/tasks.gd")
const Trading := preload("res://scripts/sim/trading.gd")


func _runs(method_name: String) -> bool:
	return method_name.begins_with("test_trade_")


## A finished trading post, with two people at it unless told otherwise.
func _post(sim: Colony, people := 2) -> Building:
	var post := _place(sim, sim.map.landing - Vector2i(7, 0), Defs.TRADING_POST)
	sim.apply_command({"type": "dev_finish", "id": post.id})
	if people > 0:
		_staff(sim, post, people)
	return post


## Runs until the trading party has reached the post.
func _wait_for_traders(sim: Colony, days := 40) -> void:
	_run_until(sim, func() -> bool: return sim.neighbors.visit == Neighbors.Visit.HERE, days)
	check_eq(sim.neighbors.visit, Neighbors.Visit.HERE, "the trading party")


func _trade(sim: Colony, barrels: int, for_axes := 0, gift := false) -> String:
	return sim.apply_command({"type": "trade", "seeds": 0, "barrels": barrels, "axes": for_axes, "gift": gift})


func test_trade_visits_come_and_go() -> void:
	for seed_value in 8:
		var sim := _colony(seed_value)
		_run(sim, 20)
		check(not sim.neighbors.is_about(), "map %d: they came with nowhere to trade" % seed_value)
		var post := _post(sim)
		var built := sim.day()
		_wait_for_traders(sim)
		check(sim.day() - built >= 4 and sim.day() - built <= 15, "map %d: came after %d days" % [seed_value, sim.day() - built])
		check(WorldMap.distance(Vector2i(sim.neighbors.pos.round()), post.cell) < 4.0, "map %d: they aren't at the post" % seed_value)
		check(sim.neighbors.food > 0, "map %d: they brought nothing" % seed_value)
		_run(sim, B.VISIT_DAYS + 0.2)
		check_eq(sim.neighbors.visit, Neighbors.Visit.GOING, "map %d: after their stay" % seed_value)
		_run_until(sim, func() -> bool: return not sim.neighbors.is_about(), 20)
		check(not sim.neighbors.is_about(), "map %d: they never got home" % seed_value)
		var left := sim.day()
		_wait_for_traders(sim, 60)
		check(sim.day() - left >= 12 and sim.day() - left < 34, "map %d: back after %d days" % [seed_value, sim.day() - left])


func test_trade_copper_for_corn() -> void:
	var sim := _colony()
	var post := _post(sim)
	check(_trade(sim, 1) != "", "traded with nobody there")
	_wait_for_traders(sim)
	var near := sim.neighbors
	var copper := sim.copper
	var brought := near.food
	var price := near.copper_price(sim.day())
	check(price >= 2 and price <= 5, "a barrel costs %d copper in spring" % price)
	var cost: int = near.quote(sim.day(), 0, 3, 0)["copper"]
	check(cost >= price * 3, "three barrels for %d, at %d each" % [cost, price])
	check(_trade(sim, brought + 1).contains("that much food"), "bought more than they have")
	check(_trade(sim, 0) != "", "an empty bargain was struck")
	sim.copper = cost - 1
	check(_trade(sim, 3).contains("enough copper"), "bought without enough copper")
	check_eq(near.visit, Neighbors.Visit.HERE, "they left over a bargain that failed")
	sim.copper = copper

	# One bargain, and they set off home.
	check_eq(_trade(sim, 3), "", "buying three barrels")
	check_eq(sim.copper, copper - cost, "copper left")
	check_eq(post.amount(B.Good.FOOD), 3, "corn at the post")
	check_eq(near.visit, Neighbors.Visit.GOING, "the traders afterwards")
	check_eq(sim.news.back(), {"kind": "traded", "food": 3, "seed": 0}, "the news")
	check(_trade(sim, 1) != "", "traded twice in one visit")

	# The more copper they have had, the less it buys, until that wears off.
	check(near.quote(0, 0, 20, 0)["copper"] > near.quote(0, 0, 10, 0)["copper"] * 2, "no dearer by the twentieth barrel")
	near.copper_had = 6000
	var dear := near.copper_price(0)
	check(dear > price, "the price stayed at %d" % dear)
	for i in 200:
		near.new_day(0, false)
	check(near.copper_price(0) <= price, "the price never came down again")


func test_trade_axes_for_corn() -> void:
	var sim := _colony()
	var post := _post(sim)
	_wait_for_traders(sim)
	var near := sim.neighbors
	near.food = 7
	var barrels := near.axe_price(sim.day())
	check(barrels >= 3 and barrels < 7, "an axe buys %d" % barrels)
	check_eq(near.quote(sim.day(), 0, 0, 2)["food"], 7, "two axes buy no more than they have")
	check(Trading.trade_problem(sim, 0, 0, 3, false).contains("that much food"), "a third axe for nothing")

	# Nobody's axe is taken out of their hands.
	var camp := _place(sim, sim.map.landing - Vector2i(12, 4), Defs.LUMBER_CAMP)
	_staff(sim, camp, 5)
	sim.apply_command({"type": "dev_axes", "count": 5 - B.START_AXES})
	check(_trade(sim, 0, 1).contains("in use"), "traded away an axe in use")
	sim.apply_command({"type": "dev_axes", "count": 1})
	check_eq(_trade(sim, 1, 1), "", "trading an axe and some copper together")
	check_eq(Tools.total(sim, B.Good.AXE), 5, "axes left")
	check_eq(post.amount(B.Good.FOOD), barrels + 1, "corn for an axe and a little copper")


func test_trade_corn_waits_for_someone_to_carry_it() -> void:
	var sim := _colony()
	var post := _post(sim, 0)
	check(Crews.needs_people(sim, post), "an empty post should ask for people")
	_wait_for_traders(sim)
	check_eq(_trade(sim, 2), "", "trading with nobody working at the post")
	_run(sim, 4)
	check_eq(post.amount(B.Good.FOOD), 2, "corn that moved itself")
	_staff(sim, post, 1)
	_run(sim, 4)
	check_eq(post.amount(B.Good.FOOD), 0, "corn left at the post")


func test_trade_can_be_turned_down() -> void:
	var sim := _colony()
	_post(sim)
	check(sim.apply_command({"type": "end_visit"}) != "", "sent nobody home")
	_wait_for_traders(sim)
	var regard := sim.neighbors.regard
	check_eq(sim.apply_command({"type": "end_visit"}), "", "sending them home")
	check_eq(sim.neighbors.visit, Neighbors.Visit.GOING, "the traders afterwards")
	check_eq(sim.neighbors.regard, regard + B.REGARD_NO_TRADE, "what they think of that")
	check_eq(sim.copper, B.START_COPPER, "copper after no trade")


func test_trade_regard() -> void:
	var sim := _colony()
	_post(sim)
	_wait_for_traders(sim)
	var regard := sim.neighbors.regard
	check_eq(_trade(sim, 0, 0, true), "", "giving a gift and nothing else")
	check_eq(sim.copper, B.START_COPPER - B.GIFT, "copper after a gift")
	check_eq(sim.neighbors.regard, regard + B.REGARD_TRADED + B.REGARD_GIFT, "what they think after a gift")

	# Being liked gets a better price and more corn. Being disliked costs visits.
	var near := sim.neighbors
	near.regard = 100
	var friendly := near.barrel_worth(0)
	near.regard = 20
	check(near.barrel_worth(0) > friendly, "friends pay as much as anyone")
	var brought := {}
	for liked: int in [20, 100]:
		brought[liked] = 0
		for i in 40:
			near.regard = liked
			near.set_out(0, Vector2i.ZERO, sim.rng)
			brought[liked] += near.food
	check(brought[100] > brought[20] * 1.3, "friends brought %d, others %d" % [brought[100], brought[20]])
	near.regard = 5
	check(not near.go_home(sim.rng), "they come back as usual after being treated badly")
	check_eq(near.ticks_left, B.STAYS_AWAY_DAYS * B.TICKS_PER_DAY, "how long they stay away")


func test_trade_follows_the_seasons_and_the_harvest() -> void:
	var near := Neighbors.new()
	var spring := near.barrel_worth(0)
	var autumn := near.barrel_worth(140)
	check_eq(Calendar.season(140), "Autumn", "the season on day 140")
	check(autumn < spring * 0.7, "corn costs %d in autumn and %d in spring" % [autumn, spring])
	for wet: float in [0.0, 0.165, 0.5]:
		near = Neighbors.new()
		var rng := RandomNumberGenerator.new()
		rng.seed = 4
		for day in 130:
			near.new_day(day, rng.randf() < wet)
		if wet == 0.0:
			check_eq(near.harvest, B.WORST_HARVEST, "the harvest after no rain")
			check(near.barrel_worth(140) > autumn * 2, "corn is no dearer after a drought")
		elif wet == 0.5:
			check_eq(near.harvest, B.BEST_HARVEST, "the harvest after a wet summer")
		else:
			check(near.harvest > 70 and near.harvest < 130, "an ordinary harvest of %d" % near.harvest)


func _buy_seed(sim: Colony, seeds: int, barrels := 0) -> String:
	return sim.apply_command({"type": "trade", "seeds": seeds, "barrels": barrels, "axes": 0, "gift": false})


func test_trade_seed_corn() -> void:
	var sim := _colony()
	var post := _post(sim)
	var store := _finished_storehouse(sim, sim.map.landing - Vector2i(12, 5))
	_wait_for_traders(sim)
	var near := sim.neighbors
	check(near.seed >= B.SEED_TO_SPARE.x and near.seed <= B.SEED_TO_SPARE.y, "they brought %d seed" % near.seed)
	sim.copper = 1000
	near.seed = 4
	check(_buy_seed(sim, near.seed + 1).contains("seed corn"), "bought more seed than they have")
	var copper := sim.copper
	var cost: int = near.quote(sim.day(), 3, 2, 0)["copper"]
	check(cost > near.quote(sim.day(), 0, 5, 0)["copper"], "seed is no dearer than food in spring")
	check_eq(_buy_seed(sim, 3, 2), "", "buying seed and food together")
	check_eq(copper - sim.copper, cost, "copper spent")
	check_eq(sim.news.back(), {"kind": "traded", "food": 2, "seed": 3}, "the news")
	_run(sim, 5)
	check_eq(post.amount(B.Good.SEED) + post.amount(B.Good.FOOD), 0, "left at the post")
	check_eq([store.amount(B.Good.SEED), store.amount(B.Good.FOOD)], [3, 2], "carried to the storehouse")

	# It is cheap once it is too late to plant.
	for regard: int in [20, 50, 90]:
		near.regard = regard
		near.copper_had = 0
		var last_day := Calendar.days_until(0, B.PLANT_BY)
		var spring := near.seed_price(last_day)
		var summer := near.seed_price(last_day + 1)
		check(summer * 2 <= spring, "seed costs %d in June and %d in July, at %d" % [spring, summer, regard])


func test_trade_corn_is_eaten_last() -> void:
	var sim := _colony()
	var store := _finished_storehouse(sim, sim.map.landing - Vector2i(12, 5))
	store.add(B.Good.CORN, 14)
	check_eq(store.amount(B.Good.CORN), 14, "corn in the storehouse")
	check_eq(store.food_room(), 200 - 14, "room left in the storehouse")
	check_eq(sim.total_food(), B.START_FOOD + 14, "food altogether")

	# Cooks leave it until everything else is gone.
	var fire := _kitchen(sim, sim.map.landing - Vector2i(5, 8))
	_staff(sim, fire, 4)
	_run(sim, 8)
	check(sim.barrels_cooked > 5, "nothing was cooked")
	check_eq(sim.total_stored(B.Good.CORN), 14, "corn after cooking from the ship's stores")
	for settler in sim.settlers:  # Including what was on its way.
		if settler.task == Settler.Task.HAUL:
			Tasks.give_up(sim, settler)
	sim.piles.clear()
	sim.apply_command({"type": "dev_stock", "good": B.Good.FOOD, "count": -1000})
	for building in sim.buildings:
		building.add(B.Good.FOOD, -building.amount(B.Good.FOOD))
	fire.cooked = 0
	var cooked := sim.barrels_cooked
	_run(sim, 12)
	check(sim.total_stored(B.Good.CORN) < 6, "%d barrels of corn left uneaten" % sim.total_stored(B.Good.CORN))
	check(sim.barrels_cooked > cooked + 8, "only %d more barrels were cooked" % (sim.barrels_cooked - cooked))
	var all: int = sim.total_stored(B.Good.CORN) + sim.total_carried(B.Good.CORN) + sim.total_on_ground(B.Good.CORN)
	check_eq(all + sim.barrels_cooked - cooked, 14, "corn lost or made")


func test_trade_only_one_post() -> void:
	var sim := _colony()
	_post(sim)
	for cell in WorldMap.cells_in(Rect2i(sim.map.landing - Vector2i(12, 6), Vector2i(8, 12))):
		check(Construction.placement_problem(sim, Defs.TRADING_POST, cell) != "", "a second post at %s" % cell)


func test_trade_saves_and_stays_the_same() -> void:
	var first := _traded_colony()
	var second := _traded_colony()
	check(first.to_json() == second.to_json(), "two identical runs came apart")
	for days: float in [0.0, 3.0, 9.5, 17.0]:
		var sim := _traded_colony()
		_run(sim, days)
		var loaded := Colony.new()
		loaded.from_dict(JSON.parse_string(sim.to_json()))
		check(loaded.to_json() == sim.to_json(), "differs on loading after %.1f days" % days)
		_run(sim, 15)
		_run(loaded, 15)
		check(loaded.to_json() == sim.to_json(), "drifts after loading after %.1f days" % days)


func _traded_colony() -> Colony:
	var sim := _colony(3, true)
	_post(sim)
	_wait_for_traders(sim)
	_trade(sim, 1, 1, true)
	return sim
