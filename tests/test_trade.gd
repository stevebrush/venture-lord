extends "res://tests/test_colony.gd"
## Trading with the neighbors. Shares the helpers of the other colony tests, but
## only runs its own.

const Calendar := preload("res://scripts/sim/calendar.gd")
const Crop := preload("res://scripts/sim/crop.gd")
const Expedition := preload("res://scripts/sim/expedition.gd")
const Place := preload("res://scripts/sim/place.gd")
const Gifts := preload("res://scripts/sim/gifts.gd")
const Neighbors := preload("res://scripts/sim/neighbors.gd")
const Tasks := preload("res://scripts/sim/tasks.gd")
const Trading := preload("res://scripts/sim/trading.gd")


func _runs(method_name: String) -> bool:
	return method_name.begins_with("test_trade_")


## Has met the neighbors, and has a storehouse for them to come to.
func _post(sim: Colony) -> Building:
	Trading.meet(sim)
	return _finished_storehouse(sim, sim.map.landing - Vector2i(7, 0))


## Runs until the visitors have reached the storehouse. Takes nothing they offer.
func _wait_for_traders(sim: Colony, days := 40) -> void:
	_run_until(sim, func() -> bool: return sim.neighbors.visit == Neighbors.Visit.HERE, days)
	check_eq(sim.neighbors.visit, Neighbors.Visit.HERE, "the trading party")
	sim.neighbors.gifts.clear()


func _trade(sim: Colony, barrels: int, for_axes := 0, gift := false) -> String:
	return sim.apply_command({"type": "trade", "seeds": 0, "barrels": barrels, "axes": for_axes, "gift": gift})


func test_trade_visits_come_and_go() -> void:
	for seed_value in 8:
		var sim := _colony(seed_value)
		_run(sim, 20)
		check(not sim.neighbors.is_about(), "map %d: they came before anyone had met them" % seed_value)
		var post := _post(sim)
		var built := sim.day()
		_wait_for_traders(sim)
		check(sim.day() - built >= 4 and sim.day() - built <= 15, "map %d: came after %d days" % [seed_value, sim.day() - built])
		check(WorldMap.distance(Vector2i(sim.neighbors.pos.round()), post.cell) < 4.0, "map %d: they aren't at the storehouse" % seed_value)
		check(sim.neighbors.food > 0, "map %d: they brought nothing" % seed_value)
		_run(sim, B.VISIT_DAYS + 0.2)
		check_eq(sim.neighbors.visit, Neighbors.Visit.GOING, "map %d: after their stay" % seed_value)
		_run_until(sim, func() -> bool: return not sim.neighbors.is_about(), 20)
		check(not sim.neighbors.is_about(), "map %d: they never got home" % seed_value)
		var left := sim.day()
		_wait_for_traders(sim, 90)
		check(sim.day() - left >= 28 and sim.day() - left < 80, "map %d: back after %d days" % [seed_value, sim.day() - left])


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
	var cost: int = near.quote(sim.day(), 0, 3, 0, near.food)["copper"]
	check(cost >= price * 3, "three barrels for %d, at %d each" % [cost, price])
	sim.copper = 1000
	check(_trade(sim, brought + 1).contains("that much corn"), "bought more than they have")
	sim.copper = copper
	check(_trade(sim, 0) != "", "an empty bargain was struck")
	sim.copper = cost - 1
	check(_trade(sim, 3).contains("enough copper"), "bought without enough copper")
	check_eq(near.visit, Neighbors.Visit.HERE, "they left over a bargain that failed")
	sim.copper = copper

	# One bargain, and they set off home.
	check_eq(_trade(sim, 3), "", "buying three barrels")
	check_eq(sim.copper, copper - cost, "copper left")
	check_eq([post.amount(B.Good.CORN), post.amount(B.Good.FOOD)], [3, 0], "corn at the post, and provisions")
	check_eq(near.visit, Neighbors.Visit.GOING, "the traders afterwards")
	check_eq(sim.news.back(), {"kind": "traded", "food": 3, "seed": 0, "day": sim.day()}, "the news")
	check(_trade(sim, 1) != "", "traded twice in one visit")

	# The more copper they have had, the less it buys, until that wears off.
	check(near.quote(0, 0, 20, 0, near.food)["copper"] > near.quote(0, 0, 10, 0, near.food)["copper"] * 2, "no dearer by the twentieth barrel")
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
	check_eq(near.quote(sim.day(), 0, 0, 2, near.food)["food"], 7, "two axes buy no more than they have")
	check(Trading.trade_problem(sim, null, 0, 0, 3, false).contains("that much corn"), "a third axe for nothing")

	# One that is in use can go too, and whoever is left without it goes home.
	var camp := _place(sim, sim.map.landing - Vector2i(12, 4), Defs.LUMBER_CAMP)
	_staff(sim, camp, 5)
	sim.apply_command({"type": "dev_axes", "count": 5 - B.START_AXES})
	check(_trade(sim, 0, 6).contains("no more axes"), "traded away an axe they haven't got")
	check_eq(_trade(sim, 1, 1), "", "trading an axe and some copper together")
	check_eq([Tools.total(sim, B.Good.AXE), sim.workers_at(camp.id).size()], [4, 4], "axes left, and people at the camp")
	check_eq(post.amount(B.Good.CORN), barrels + 1, "corn for an axe and a little copper")


## One that nobody needs is sold sooner than one in use, wherever it is.
func test_trade_takes_the_spare_axe() -> void:
	for where: String in ["in a store", "on the ground", "on the way to a store", "about to be fetched", "in the hands of the idle"]:
		var sim := _colony()
		var post := _post(sim)
		var camp := _place(sim, sim.map.landing - Vector2i(12, 4), Defs.LUMBER_CAMP)
		_staff(sim, camp, 5)
		_run_until(sim, func() -> bool: return sim.settlers.filter(func(each: Settler) -> bool: return each.tool == B.Good.AXE).size() == 5, 4)
		sim.apply_command({"type": "dev_axes", "count": 6 - B.START_AXES})
		_wait_for_traders(sim)
		sim.neighbors.food = 20
		var store: Building = sim.buildings.filter(func(each: Building) -> bool: return each.amount(B.Good.AXE) > 0)[0]
		var idle: Settler = sim.settlers.filter(func(each: Settler) -> bool: return each.is_idle())[0]
		idle.clear_task()
		if where in ["on the ground", "in the hands of the idle"]:
			store.add(B.Good.AXE, -1)
		if where == "on the ground":
			Hauling.add_pile(sim, idle.cell(), B.Good.AXE, 1)
		elif where == "in the hands of the idle":
			idle.tool = B.Good.AXE
		elif where != "in a store":
			check(Hauling.start_haul(sim, idle, B.Good.AXE, 1, store.cell, store.id, post.id), "nobody could fetch it")
			if where == "on the way to a store":
				store.add(B.Good.AXE, -1)
				idle.carrying = B.Good.AXE
		check_eq([Tools.total(sim, B.Good.AXE), Tools.can_spare(sim, B.Good.AXE)], [6, 1], "%s: axes, and those nobody needs" % where)
		check_eq(_trade(sim, 0, 1), "", "%s: selling it" % where)
		check_eq([Tools.total(sim, B.Good.AXE), Tools.can_spare(sim, B.Good.AXE), sim.workers_at(camp.id).size()], [5, 0, 5], "%s: axes left, and people at the camp" % where)
		_run(sim, 1)
		check_eq(Tools.total(sim, B.Good.AXE), 5, "%s: axes a day later" % where)


func test_trade_where_they_come_to() -> void:
	var sim := _colony()
	Trading.meet(sim)
	check_eq(Trading.meeting_place(sim), sim.buildings[0], "where they come with no storehouse")
	_wait_for_traders(sim)
	var corn := sim.buildings[0].amount(B.Good.CORN)
	check_eq(_trade(sim, 2), "", "trading at the landing place")
	check_eq(sim.buildings[0].amount(B.Good.CORN), corn + 2, "corn at the landing place")

	# The storehouse closest to their town, and what it has no room for goes to the beach.
	var store := _finished_storehouse(sim, sim.map.landing - Vector2i(7, 0))
	check_eq(Trading.meeting_place(sim), store, "where they come with a storehouse")
	_wait_for_traders(sim, 90)
	check(WorldMap.distance(Vector2i(sim.neighbors.pos.round()), store.cell) < 4.0, "they aren't at the storehouse")
	store.add(B.Good.SEED, store.room() - 1)
	corn = sim.buildings[0].amount(B.Good.CORN)
	check_eq(_trade(sim, 2), "", "trading with the storehouse full")
	check_eq(sim.buildings[0].amount(B.Good.CORN), corn + 1, "what there was no room for")
	check(store.room() >= 0, "the storehouse is too full")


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
	_wait_for_traders(sim)
	var near := sim.neighbors
	check(near.seed >= B.SEED_TO_SPARE.x and near.seed <= B.SEED_TO_SPARE.y, "they brought %d seed" % near.seed)
	sim.copper = 1000
	near.seed = 4
	check(_buy_seed(sim, near.seed + 1).contains("seed corn"), "bought more seed than they have")
	var copper := sim.copper
	var cost: int = near.quote(sim.day(), 3, 2, 0, near.food)["copper"]
	check(cost > near.quote(sim.day(), 0, 5, 0, near.food)["copper"], "seed is no dearer than food in spring")
	check_eq(_buy_seed(sim, 3, 2), "", "buying seed and food together")
	check_eq(copper - sim.copper, cost, "copper spent")
	check_eq(sim.news.back(), {"kind": "traded", "food": 2, "seed": 3, "day": sim.day()}, "the news")
	check_eq([post.amount(B.Good.SEED), post.amount(B.Good.CORN)], [3, 2], "in the storehouse")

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
	check_eq(store.room(), 200 - 14, "room left in the storehouse")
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


## They bring a gift for each one they are given, on the visit after, and never otherwise.
func test_trade_gifts() -> void:
	var sim := _colony()
	_post(sim)
	var near := sim.neighbors
	near.regard = 90
	_run_until(sim, func() -> bool: return near.visit == Neighbors.Visit.HERE, 40)
	check(near.gifts.is_empty(), "good friends brought a gift, having had none")
	sim.apply_command({"type": "end_visit"})
	_run_until(sim, func() -> bool: return near.visit == Neighbors.Visit.HERE, 90)
	check(near.gifts.is_empty(), "they brought a gift the second time, having had none")
	near.regard = 50
	var copper := sim.copper
	check_eq(Gifts.price(sim), B.GIFT, "the price of the first gift")
	check_eq(sim.apply_command({"type": "trade", "seeds": 0, "barrels": 0, "axes": 0, "gift": true}), "", "giving them something")
	check_eq([copper - sim.copper, near.regard], [B.GIFT, 50 + B.REGARD_GIFT + B.REGARD_TRADED], "copper given, and what they think of it")
	check_eq(Gifts.price(sim), B.GIFT + B.GIFT_MORE, "the price of the next")
	check(near.owes_gift and near.gifts.is_empty(), "they gave something back at once")
	var loaded := Colony.new()
	loaded.from_dict(JSON.parse_string(sim.to_json()))
	check(loaded.neighbors.owes_gift and loaded.neighbors.gifts_had == 1, "it is forgotten on loading")

	_run_until(sim, func() -> bool: return near.visit == Neighbors.Visit.HERE, 90)
	check_eq(near.gifts.size(), 3, "gifts to choose from")
	check(near.gifts.all(func(gift: int) -> bool: return near.gifts.count(gift) == 1), "the same gift twice: %s" % [near.gifts])
	var other := Gifts.Gift.values().filter(func(gift: int) -> bool: return not near.gifts.has(gift))
	check(sim.apply_command({"type": "choose_gift", "gift": other[0]}) != "", "took what wasn't offered")
	# If nobody chooses, they bring them again.
	sim.apply_command({"type": "end_visit"})
	_run_until(sim, func() -> bool: return near.visit == Neighbors.Visit.HERE, 90)
	check_eq(near.gifts.size(), 3, "gifts to choose from the time after")
	near.gifts[0] = Gifts.Gift.WEIRS
	check_eq(sim.apply_command({"type": "choose_gift", "gift": Gifts.Gift.WEIRS}), "", "taking a gift")
	check(Gifts.knows(sim, Gifts.Gift.WEIRS) and near.gifts.is_empty() and not near.owes_gift, "nothing was learned, or there is more to take")
	check(sim.apply_command({"type": "choose_gift", "gift": Gifts.Gift.WEIRS}) != "", "took two")

	# They never teach the same thing twice, and teach their friends more.
	for regard: int in [50, 80]:
		near.regard = regard
		for i in 12:
			var offers := Gifts.choose_offers(sim)
			check(not offers.has(Gifts.Gift.WEIRS), "they teach the same thing again")
			check_eq(offers.filter(func(gift: int) -> bool: return not Gifts.GOODS.has(gift)).size(), 2 if regard >= B.GOOD_FRIENDS else 1, "lessons at %d" % regard)

	# Each of the goods is what it says, and seed corn opens up fields.
	sim.apply_command({"type": "dev_unlock", "on": false})
	check_eq(Construction.waits_for(sim, Defs.FIELD), Defs.Unlock.SEED, "what a field waits for")
	for gift: int in Gifts.GOODS:
		near.gifts.assign([gift])
		for good: B.Good in Gifts.GOODS[gift]:
			var before := sim.total_stored(good)
			sim.apply_command({"type": "choose_gift", "gift": gift})
			check_eq(sim.total_stored(good) - before, Gifts.GOODS[gift][good], "barrels given")
	check_eq(Construction.waits_for(sim, Defs.FIELD), Defs.Unlock.NONE, "what a field waits for with seed")


func test_trade_where_the_good_land_is() -> void:
	var sim := Colony.new()
	sim.setup(3)
	sim.neighbors.gifts_had = 1
	check(Gifts.choose_offers(sim).has(Gifts.Gift.PLACES), "they don't offer it for the first gift")
	var closest := [Gifts.unseen(sim, sim.map.fields)[0], Gifts.unseen(sim, sim.map.greens)[0]]
	sim.neighbors.visit = Neighbors.Visit.HERE
	sim.neighbors.gifts.assign([Gifts.Gift.PLACES])
	check_eq(sim.apply_command({"type": "choose_gift", "gift": Gifts.Gift.PLACES}), "", "asking where the good land is")
	check_eq(sim.map.told.size(), B.TOLD_OF * 2, "places they told of")
	for spot: Vector2i in closest:
		check(sim.map.told.has(spot) and sim.map.is_explored(spot), "they didn't tell of the closest, at %s" % spot)
	check(sim.learned.is_empty(), "it can only be asked once")
	for spot: Vector2i in sim.map.told:
		check(sim.map.dark.has(spot) or sim.map.hollows.has(spot), "nothing is there at %s" % spot)
	# The land there can be built on, once it is known.
	check(Construction.placement_problem(sim, Defs.WELL, closest[1]) != "Nobody has been there yet.", "it is still unknown")
	var loaded := Colony.new()
	loaded.from_dict(JSON.parse_string(sim.to_json()))
	check(loaded.to_json() == sim.to_json() and loaded.map.told == sim.map.told, "differs on loading")
	# Whoever gets there takes the sign down.
	sim.settlers[0].pos = Vector2(closest[0])
	sim.settlers[0].wait = 1000
	sim.tick()
	check(not sim.map.told.has(closest[0]), "the sign is still there")
	sim.apply_command({"type": "dev_reveal"})
	check(not Gifts.choose_offers(sim).has(Gifts.Gift.PLACES), "there is nothing left to tell")


## What they give goes by what the colony is, where people choose their own work, and seed can be bought before there can be fields.
func test_trade_gifts_by_rank() -> void:
	var place: Place = Place.survival(42)
	place.picks_work = true
	var sim := Colony.new()
	sim.setup(42, place)
	sim.neighbors.gifts_had = 3
	sim.neighbors.regard = 90
	sim.neighbors.seed = 4
	sim.neighbors.food = 10
	check_eq(Trading.on_offer(sim, null), Vector2i(4, 10), "what they sell a camp")
	var farming := [Gifts.Gift.GIRDLING, Gifts.Gift.BEANS, Gifts.Gift.SMOKING, Gifts.Gift.GUIDE]
	for rank in 3:
		var seen := {}
		for i in 60:
			for gift in Gifts.choose_offers(sim):
				seen[gift] = true
		check_eq(farming.any(func(gift: int) -> bool: return seen.has(gift)), rank > 0, "lessons for a settlement, at rank %d" % rank)
		check_eq(seen.has(Gifts.Gift.FEAST), rank == 2, "a feast, at rank %d" % rank)
		check_eq(seen.has(Gifts.Gift.SEED), rank < 2, "seed, at rank %d: %s" % [rank, seen.keys()])
		check_eq(Gifts.barrels(sim, Gifts.Gift.CORN, B.Good.CORN), 8 * (rank + 1), "corn, at rank %d" % rank)
		sim.ranked_on.append(rank + 1)
		sim.learned.assign([])
	sim.neighbors.visit = Neighbors.Visit.HERE
	sim.neighbors.gifts.assign([Gifts.Gift.FEAST])
	check_eq(sim.apply_command({"type": "choose_gift", "gift": Gifts.Gift.FEAST}), "", "holding a feast")
	check_eq(sim.settlers[0].cheer, Gifts.FEAST_CHEERS, "how glad of it they are")


func test_trade_what_they_teach() -> void:
	# Weirs catch more, and leave more to breed.
	var sim := _colony()
	var slow := Fishing.ticks_for_a_barrel(sim)
	sim.learned.append(Gifts.Gift.WEIRS)
	check_eq(Fishing.ticks_for_a_barrel(sim), slow * 100 / B.WEIR_CATCH, "how long a barrel of fish takes")

	# Beans give more for less hoeing.
	var hoed := B.GROW_DAYS * B.FIELD_HANDS * B.TICKS_PER_DAY * B.BEANS_HOEING / 100
	var crops: Array[int] = []
	for has_beans: bool in [false, true]:
		var crop := Crop.new()
		crop.sow(has_beans)
		crops.append(crop.harvest_for(hoed, B.WET_DAYS_WANTED))
	check_eq(crops[1], B.FIELD_HARVEST * B.BEANS_HARVEST / 100, "a field with beans")
	check(crops[1] > crops[0] * 1.25, "with beans or without: %s" % [crops])

	# Fields can be dug among trees, which die for it.
	var wooded := Colony.NOWHERE
	for cell in WorldMap.cells_in(Rect2i(sim.map.landing - Vector2i(26, 20), Vector2i(20, 40))):
		if wooded == Colony.NOWHERE and Construction.placement_problem(sim, Defs.FIELD, cell).contains("in the way"):
			sim.learned.append(Gifts.Gift.GIRDLING)
			if Construction.placement_problem(sim, Defs.FIELD, cell) == "":
				wooded = cell
			sim.learned.erase(Gifts.Gift.GIRDLING)
	check(wooded != Colony.NOWHERE, "nowhere to try it")
	sim.learned.append(Gifts.Gift.GIRDLING)
	_lend_seed(sim)
	var plan := Construction.plan_building(sim, Defs.FIELD, wooded)
	var trees := Woodcutting.trees_for(sim, null, plan.rect()).size()
	var none: Array[Vector2i] = []
	check_eq(sim.apply_command({
		"type": "place_building", "kind": Defs.FIELD, "cell": wooded, "workers": Crews.suggest_workers(sim, plan), "trees": none,
	}), "", "digging among %d trees" % trees)
	# They stand dead in the corn, and can still be felled, leaving no stumps in it.
	check(trees > 0 and Woodcutting.trees_for(sim, null, plan.rect()).size() == trees, "the trees are gone")
	check_eq(sim.map.girdled.size(), trees, "trees that are girdled")
	var tree: Vector2i = sim.map.girdled.keys()[0]
	var feller := sim.settlers[0]
	feller.target = tree
	while sim.map.trees.has(tree):
		Woodcutting.chop(sim, feller)
	check(not sim.map.girdled.has(tree) and not sim.map.stumps.has(tree), "felling one leaves something behind")


func _lend_seed(sim: Colony) -> void:
	sim.apply_command({"type": "dev_stock", "good": B.Good.SEED, "count": 3})


func test_trade_in_their_town() -> void:
	var sim := _colony()
	sim.apply_command({"type": "dev_needs", "on": true})
	sim.apply_command({"type": "dev_stock", "good": B.Good.FOOD, "count": 200})
	Trading.meet(sim)
	sim.neighbors.ticks_left = 100000  # No visits meanwhile.
	check_eq(sim.apply_command({"type": "explore", "goal": Expedition.Goal.TOWN}), "", "setting out to trade")
	check_eq([sim.copper, Tools.total(sim, B.Good.AXE)], [B.START_COPPER, B.START_AXES], "copper and axes, before any bargain")
	var party := sim.parties[0]
	_run_until(sim, func() -> bool: return Trading.party_in_town(sim) != null or sim.parties.is_empty(), 20)
	check_eq(Trading.party_in_town(sim), party, "the party in the town")
	check(party.offered.y > 8, "the town only has %s to offer" % party.offered)
	var regard := sim.neighbors.regard
	check(Trading.trade_problem(sim, party, 0, 0, 1000, false).contains("no more axes"), "traded axes they haven't got")
	var food := sim.total_food()
	var paid: int = Trading.quote(sim, party, 1, 2, 1)["copper"]
	check(sim.apply_command({"type": "trade", "seeds": 1, "barrels": 2, "axes": 1, "gift": true}).contains("when they come to you"), "a gift was given in their town")
	check_eq(sim.apply_command({"type": "trade", "seeds": 1, "barrels": 2, "axes": 1, "gift": false}), "", "trading in the town")
	check_eq(sim.neighbors.regard, mini(100, regard + B.REGARD_TRADED), "what they think of a bargain")
	check(party.seed == 1 and party.bought > 2, "what they are carrying: %s" % [party.to_dict()])
	check_eq([sim.copper, Tools.total(sim, B.Good.AXE)], [B.START_COPPER - paid, B.START_AXES - 1], "copper and axes after it")
	check_eq(Trading.party_in_town(sim), null, "still waiting to trade")
	check(sim.total_food() <= food, "the food is home before they are")
	var bought := party.bought
	_run_until(sim, func() -> bool: return sim.parties.is_empty(), 20)
	check_eq(sim.total_stored(B.Good.SEED), 1, "seed corn brought home")
	check_eq([sim.reports.back()["food"], sim.reports.back()["traded"]], [bought, true], "the report")

	# The more they have parted with, the less they can spare. If they are angry, they sell nothing.
	var fresh := Neighbors.new()
	var tired := Neighbors.new()
	tired.food_gone = B.GAVE_GLUT
	var dice := RandomNumberGenerator.new()
	var totals := [0, 0]
	for i in 30:
		totals[0] += fresh.food_to_spare(10, dice)
		totals[1] += tired.food_to_spare(10, dice)
	check(totals[1] < totals[0] * 0.65, "they have as much to spare as ever: %s" % [totals])
	party.is_bargaining = true
	sim.copper = 20
	sim.neighbors.regard = 10
	check(Trading.trade_problem(sim, party, 0, 1, 0, false).contains("won't trade"), "they trade with people they hate")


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
