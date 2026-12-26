extends "res://tests/test_case.gd"
## What the first year at Jamestown is limited to, until the supply ships come: seven kinds of
## building, few tools, and advisers who say so.

const Advice := preload("res://scripts/view/advice.gd")
const B := preload("res://scripts/sim/balance.gd")
const Building := preload("res://scripts/sim/building.gd")
const Calendar := preload("res://scripts/sim/calendar.gd")
const Clapboard := preload("res://scripts/sim/clapboard.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Construction := preload("res://scripts/sim/construction.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Gifts := preload("res://scripts/sim/gifts.gd")
const Health := preload("res://scripts/sim/health.gd")
const Neighbors := preload("res://scripts/sim/neighbors.gd")
const Expedition := preload("res://scripts/sim/expedition.gd")
const Place := preload("res://scripts/sim/place.gd")
const Research := preload("res://scripts/sim/research.gd")
const Settler := preload("res://scripts/sim/settler.gd")
const Standing := preload("res://scripts/sim/standing.gd")
const Tools := preload("res://scripts/sim/tools.gd")
const Trading := preload("res://scripts/sim/trading.gd")
const Voyages := preload("res://scripts/sim/voyages.gd")
const Warnings := preload("res://scripts/sim/warnings.gd")
const Widgets := preload("res://scripts/view/widgets.gd")

const AT_ONCE: Array[String] = [
	Defs.LUMBER_CAMP, Defs.COOK_FIRE, Defs.STOREHOUSE, Defs.BUNKHOUSE, Defs.FISHING_STAGE, Defs.HUNTING_CAMP,
]


func _jamestown() -> Colony:
	var sim := Colony.new()
	sim.setup(1, Place.jamestown())
	return sim


func _elsewhere() -> Colony:
	var sim := Colony.new()
	sim.setup(1)
	return sim


func _skip_to(sim: Colony, day: int) -> void:
	sim.tick_count = day * B.TICKS_PER_DAY


## As if this many ships had come.
func _after(sim: Colony, ships: int) -> void:
	while sim.ship.landings.size() < ships:
		sim.ship.landings.append({"day": sim.day(), "met": [], "missed": [], "food": 0, "people": 0, "wives": 0})
	sim.ship.step = Voyages.Step.PLANTING  # And everything that she brought.


func _add(sim: Colony, kind: String) -> void:
	var building := Building.new()
	building.kind = kind
	building.id = sim.next_building_id
	sim.next_building_id += 1
	building.done = true
	sim.buildings.append(building)


func test_what_can_be_built_before_a_ship() -> void:
	var sim := _jamestown()
	for kind in Defs.CAN_BUILD:
		var waits := Construction.waits_for(sim, kind)
		if kind in AT_ONCE:
			check_eq(waits, Defs.Unlock.NONE, "what a %s waits for" % kind)
		elif kind == Defs.GRAVEYARD:
			check_eq(waits, Defs.Unlock.DEATH, "what a graveyard waits for")
		elif kind in [Defs.CLAPBOARD_YARD, Defs.SAIL_CHURCH]:
			check_eq(waits, Defs.Unlock.TOLD, "what a %s waits for" % kind)
		elif kind == Defs.DIGGINGS:
			check_eq(waits, Defs.Unlock.GOLD, "what digging waits for")
		elif kind == Defs.WATER_HOUSE:
			check_eq(waits, Defs.Unlock.SPRING, "what a water house waits for")
		elif kind in Research.UNAIDED:
			check_eq(waits, Defs.Unlock.TROUBLE, "what a %s waits for" % kind)
		elif kind == Defs.HOG_PEN:
			check_eq(waits, Defs.Unlock.HOGS, "what a hog pen waits for")
		else:
			check_eq(waits, Defs.Unlock.SHIP, "what a %s waits for" % kind)
	# Nothing gets round it: neither trouble, nor plans, nor seed corn.
	sim.has_had_seed = true
	sim.studied[Defs.WELL] = 100
	check_eq(Construction.waits_for(sim, Defs.FIELD), Defs.Unlock.SHIP, "a field with seed in store")
	check_eq(Construction.waits_for(sim, Defs.WELL), Defs.Unlock.SHIP, "a well he has worked out")
	_after(sim, 1)
	check_eq(Construction.waits_for(sim, Defs.FIELD), Defs.Unlock.NONE, "a field after the first supply")
	check_eq(Construction.waits_for(sim, Defs.WELL), Defs.Unlock.NONE, "a well after it")
	check_eq(Construction.waits_for(sim, Defs.CHAPEL), Defs.Unlock.PLANS, "a chapel, which London ordered")
	check_eq(Construction.waits_for(sim, Defs.OUTPOST), Defs.Unlock.SHIP, "an outpost after it")
	_after(sim, 2)
	check_eq(Construction.waits_for(sim, Defs.OUTPOST), Defs.Unlock.NONE, "an outpost after the Phoenix")
	check_eq(Construction.waits_for(sim, Defs.HOUSE), Defs.Unlock.SHIP, "a house after the Phoenix")
	_after(sim, 3)
	check(Construction.waits_for(sim, Defs.HOUSE) != Defs.Unlock.SHIP, "a house still waits after the wives came")


## Nobody brings up clapboard until the summer is over, so that it isn't one more thing to learn in it.
func test_clapboard_in_the_autumn() -> void:
	var sim := _jamestown()
	_skip_to(sim, Place.NEWPORT_SAILED)
	sim.ship.ticks_left = 1
	for tick in B.TICKS_PER_DAY * 2:
		sim.tick()
	check(sim.ship.has_sailed(), "she is still there")
	check(not Clapboard.is_bonus(sim) and Construction.waits_for(sim, Defs.CLAPBOARD_YARD) == Defs.Unlock.TOLD, "it is brought up as she sails")
	_skip_to(sim, B.BOARDS_FROM)
	for i in Warnings.Kind.size():  # They bring up one thing a day.
		Warnings.new_day(sim)
	Construction.note_opened(sim)
	check(Warnings.was_said(sim, Warnings.Kind.BOARDS), "nobody brings it up in October")
	check_eq(Construction.waits_for(sim, Defs.CLAPBOARD_YARD), Defs.Unlock.NONE, "what a yard waits for now")
	check(Clapboard.is_bonus(sim), "London wouldn't be glad of it")
	check(sim.opened.has(Defs.CLAPBOARD_YARD), "it isn't among what can be built")


## The neighbors bring food to a colony that starves in the first winter, but not to one
## that they dislike, nor to one that has enough.
func test_the_neighbors_bring_food_to_the_starving() -> void:
	var sim := _jamestown()
	sim.neighbors.is_met = true
	sim.neighbors.regard = B.HELP_REGARD
	sim.neighbors.visit = Neighbors.Visit.AWAY
	sim.neighbors.relief_from = -1  # They have brought what they had after the harvest.
	_skip_to(sim, B.HELP_FROM - 1)
	sim.buildings[0].stock.erase(B.Good.FOOD)
	check(not Trading.would_help(sim), "they come before the winter")
	_skip_to(sim, B.HELP_FROM)
	check(Trading.would_help(sim), "they leave people to starve")
	sim.neighbors.regard = B.HELP_REGARD - 1
	check(not Trading.would_help(sim), "they help people they dislike")
	sim.neighbors.regard = B.HELP_REGARD
	sim.buildings[0].add(B.Good.FOOD, 1000)
	check(not Trading.would_help(sim), "they help those who have enough")
	sim.buildings[0].stock.erase(B.Good.FOOD)
	Trading.new_day(sim)
	check_eq([sim.neighbors.visit, sim.neighbors.given], [Neighbors.Visit.COMING, B.HELP], "who comes, and with what")
	sim.neighbors.pos = Vector2(sim.neighbors.path[-1])
	sim.neighbors.path.clear()
	Trading.update_neighbors(sim)
	check_eq([sim.total_stored(B.Good.CORN), sim.total_stored(B.Good.FOOD)], [B.HELP, 0], "barrels of corn they brought, and of provisions")
	check_eq(sim.neighbors.presses, 100, "what they ask for corn that day")
	var saved := Colony.new()
	saved.from_dict(JSON.parse_string(sim.to_json()))
	check(saved.to_json() == sim.to_json(), "it isn't saved")
	Trading.end_visit(sim)
	sim.neighbors.leave()
	sim.neighbors.visit = Neighbors.Visit.AWAY
	check(not Trading.would_help(sim), "they come again at once")


func test_survival_is_not_limited() -> void:
	var sim := _elsewhere()
	for kind: String in Voyages.OPENS:
		check(Construction.waits_for(sim, kind) != Defs.Unlock.SHIP, "a %s waits for a ship" % kind)
	check_eq(Tools.total(sim, B.Good.AXE), B.START_AXES, "axes")
	check_eq(Tools.total(sim, B.Good.HOOKS), B.START_HOOKS, "fish hooks")
	check_eq(Tools.total(sim, B.Good.MUSKET), B.START_MUSKETS, "muskets")
	check(Trading.sells_seed(sim), "nobody sells seed corn")
	_skip_to(sim, 132)
	check(not Warnings.is_so(sim, Warnings.Kind.FISH_LEAVE), "the warning about the fish")


## Enough for two lumber camps, three fishing stages and one hunter's camp.
func test_few_tools() -> void:
	var sim := _jamestown()
	check_eq(Tools.total(sim, B.Good.AXE), 2 * int(Defs.DEFS[Defs.LUMBER_CAMP]["workers"]) + 1, "axes, with one to trade")
	check_eq(Tools.total(sim, B.Good.HOOKS), 3 * int(Defs.DEFS[Defs.FISHING_STAGE]["workers"]), "fish hooks")
	check_eq(Tools.total(sim, B.Good.MUSKET), int(Defs.DEFS[Defs.HUNTING_CAMP]["workers"]), "muskets")


func test_the_river_with_no_well() -> void:
	var sim := _jamestown()
	_skip_to(sim, 47)
	Health.fall_sick(sim, sim.settlers[0], Settler.Cause.WATER)
	for i in 8:
		Warnings.new_day(sim)
	var told := sim.warnings.filter(func(given: Dictionary) -> bool: return given["kind"] == Warnings.Kind.WATER)
	check_eq(told.size(), 1, "warnings of the river")
	var said: String = Advice.warning(sim, told[0])["say"]
	check(said.contains("Send a party to look for one") and not said.contains("September") and not said.contains("engineer"), "they say '%s'" % said)
	for given in sim.warnings:
		check(not Advice.warning(sim, given)["say"].contains("engineer"), "told to ask the engineer: '%s'" % Advice.warning(sim, given)["say"])
	for each in Advice.for_colony(sim):
		check(not each[1].contains("engineer") and not each[1].contains("Dig a well"), "advised to do what can't be done: '%s'" % each[1])
	check(not Research.can_study(sim, Defs.WELL), "the engineer can work on it")
	check(Research.is_suggested(sim, Defs.WELL) == false and told[0]["goal"] == Expedition.Goal.SPRING, "a well is brought up, or no expedition")
	# They remember it when the ship is in.
	_after(sim, 1)
	for i in 12:
		Warnings.new_day(sim)
	told = sim.warnings.filter(func(given: Dictionary) -> bool: return given["kind"] == Warnings.Kind.WATER)
	check_eq(told.size(), 2, "warnings of the river, with the one that brings up a well")
	check(Research.can_study(sim, Defs.WELL), "the engineer can't be asked once she is in")
	check(Advice.warning(sim, told[1])["say"].contains("engineer"), "and nobody says so")


## What only suggests a building is kept until it can be thought of.
func test_nothing_is_suggested_too_soon() -> void:
	var sim := _jamestown()
	_skip_to(sim, 100)  # The sturgeon have gone.
	sim.catch_gone_bad = B.WARN_ROT
	for i in 12:
		Warnings.new_day(sim)
	check(not sim.warnings.any(func(given: Dictionary) -> bool: return given["kind"] == Warnings.Kind.CATCH), "a smokehouse is suggested")
	_after(sim, 1)
	for i in 12:
		Warnings.new_day(sim)
	check(sim.warnings.any(func(given: Dictionary) -> bool: return given["kind"] == Warnings.Kind.CATCH), "and never is after the ship")


## The sturgeon bring up the smokehouse on 15 June, and it takes no engineer.
func test_sturgeon_bring_the_smokehouse() -> void:
	var sim := _jamestown()
	_skip_to(sim, 31)
	sim.catch_gone_bad = B.WARN_ROT
	for i in 12:
		Warnings.new_day(sim)
	check(not Research.is_suggested(sim, Defs.SMOKEHOUSE), "it is brought up before the sturgeon")
	check(Construction.waits_for(sim, Defs.SMOKEHOUSE) != Defs.Unlock.NONE, "it can be built before the sturgeon")
	check(not Gifts._is_of_use(sim, Gifts.Gift.SMOKING), "the neighbors teach what is no use yet")
	_skip_to(sim, 32)
	check_eq(Calendar.text(sim.day()), "15 June 1607", "the day")
	for i in 12:
		Warnings.new_day(sim)
	var told := sim.warnings.filter(func(given: Dictionary) -> bool: return given.get("building", "") == Defs.SMOKEHOUSE or given["kind"] == Warnings.Kind.STURGEON)
	check_eq(told.map(func(given: Dictionary) -> int: return given["kind"]), [Warnings.Kind.GLUT], "what they say of the sturgeon")
	check_eq(Construction.waits_for(sim, Defs.SMOKEHOUSE), Defs.Unlock.NONE, "what it waits for")
	check(Gifts._is_of_use(sim, Gifts.Gift.SMOKING), "and the neighbors can't teach more of it")
	# The engineer still makes himself known when he comes.
	_after(sim, 1)
	for i in 12:
		Warnings.new_day(sim)
	sim.catch_gone_bad = 0
	check(not Research.has_begun(sim), "he is taken to have begun")
	# In Survival it is still for him to work out.
	var other := _elsewhere()
	_skip_to(other, 32)
	for i in 12:
		Warnings.new_day(other)
	check(Warnings.was_said(other, Warnings.Kind.STURGEON) and not Warnings.was_said(other, Warnings.Kind.GLUT), "what they say elsewhere")
	check(Construction.waits_for(other, Defs.SMOKEHOUSE) != Defs.Unlock.NONE, "it can be built at once elsewhere")


func test_hunters_before_the_fish_go() -> void:
	var sim := _jamestown()
	_skip_to(sim, 117)
	check(not Warnings.is_so(sim, Warnings.Kind.FISH_LEAVE), "too soon")
	_skip_to(sim, 132)
	check(Warnings.is_so(sim, Warnings.Kind.FISH_LEAVE), "nothing in the last week of September")
	for i in 12:
		Warnings.new_day(sim)
	var told := sim.warnings.filter(func(given: Dictionary) -> bool: return given["kind"] == Warnings.Kind.FISH_LEAVE)
	check_eq(told.size(), 1, "times they say it")
	check(Advice.warning(sim, told[0])["say"].contains("hunter's camp"), "they say '%s'" % Advice.warning(sim, told[0])["say"])
	_add(sim, Defs.HUNTING_CAMP)
	check(not Warnings.is_so(sim, Warnings.Kind.FISH_LEAVE), "said though there is one")


## London blames the governor less for the first summer, which he can do little about.
func test_what_london_makes_of_the_first_summer() -> void:
	var weights: Array[int] = []
	for sim: Colony in [_jamestown(), _elsewhere()]:
		sim.settlers.resize(100)
		while sim.dead.size() < 60:
			Health.die(sim, sim.settlers[0], "sickness")
		weights.append(Standing._for_deaths(sim))
	check_eq(weights, [-(60 - B.DEATHS_EXPECTED_AT_FIRST) / B.DEATHS_FOR_ONE, -(60 - B.DEATHS_EXPECTED) / B.DEATHS_FOR_ONE] as Array[int], "for sixty dead of a hundred")
	var sim := _jamestown()
	sim.settlers.resize(100)
	Standing.judge(sim)
	while sim.dead.size() < 60:
		Health.die(sim, sim.settlers[0], "sickness")
	check_eq(Standing._for_deaths(sim), weights[1], "for as many after the first letter")


func test_no_seed_before_there_can_be_fields() -> void:
	var sim := _jamestown()
	sim.neighbors.seed = 3
	sim.neighbors.food = 10
	check_eq(Trading.on_offer(sim, null), Vector2i(0, 10), "what they offer")
	for i in 40:
		var gifts := Gifts.choose_offers(sim)
		check(gifts.size() >= 2, "only %d gifts to choose from" % gifts.size())
		for gift in gifts:
			check(not Gifts.NEEDS.has(gift), "a gift that is no use: %s" % Gifts.Gift.keys()[gift])
	_after(sim, 1)
	check_eq(Trading.on_offer(sim, null), Vector2i(3, 10), "what they offer after the ship")
