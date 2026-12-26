extends "res://tests/test_case.gd"
## What happens at Jamestown in the second year: the sows, the sailors' trade, and the first
## summer of whoever came since the last.

const B := preload("res://scripts/sim/balance.gd")
const Advice := preload("res://scripts/view/advice.gd")
const Calendar := preload("res://scripts/sim/calendar.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Discipline := preload("res://scripts/sim/discipline.gd")
const Construction := preload("res://scripts/sim/construction.gd")
const Building := preload("res://scripts/sim/building.gd")
const Hogs := preload("res://scripts/sim/hogs.gd")
const Health := preload("res://scripts/sim/health.gd")
const Morale := preload("res://scripts/sim/morale.gd")
const Place := preload("res://scripts/sim/place.gd")
const Sailors := preload("res://scripts/sim/sailors.gd")
const Settler := preload("res://scripts/sim/settler.gd")
const Ship := preload("res://scripts/sim/ship.gd")
const Standing := preload("res://scripts/sim/standing.gd")
const Tools := preload("res://scripts/sim/tools.gd")
const Voyages := preload("res://scripts/sim/voyages.gd")
const Warnings := preload("res://scripts/sim/warnings.gd")

const OCTOBER := 507  ## 2 October 1608.


func _jamestown() -> Colony:
	var place := Place.jamestown()
	var sim := Colony.new()
	sim.setup(1, place)
	sim.apply_command({"type": "dev_needs", "on": false})
	return sim


func _skip_to(sim: Colony, day: int) -> void:
	sim.tick_count = day * B.TICKS_PER_DAY


func _run(sim: Colony, days: int) -> void:
	for i in days * B.TICKS_PER_DAY:
		sim.tick()


## The colony with so many ships behind it, and the next one just in.
func _with_ship(number: int, day: int) -> Colony:
	var sim := _jamestown()
	for i in number:
		sim.ship.landings.append({
			"day": 240 + i * 110, "met": [], "missed": [], "food": 0, "axes": 0, "hooks": 0, "muskets": 0,
			"copper": 0, "people": 0, "wives": 0, "bonus": 0,
		})
	_skip_to(sim, day)
	sim.ship.at = Ship.At.SIGHTED
	sim.ship.ticks_left = 1
	sim.tick()
	check_eq(sim.ship.at, Ship.At.HERE, "where the ship is")
	return sim


func _tools(sim: Colony) -> int:
	return Sailors.WANTED.reduce(func(sum: int, tool: B.Good) -> int: return sum + Tools.total(sim, tool), 0)


## A finished building near the landing place.
func _build(sim: Colony, kind: String) -> Building:
	sim.apply_command({"type": "dev_unlock", "on": true})
	sim.apply_command({"type": "dev_reveal"})
	sim.apply_command({"type": "dev_stock", "good": B.Good.TIMBER, "count": 100})
	var at := sim.map.landing + sim.map.inland() * 8
	for ring in 30:
		for step in ring * 8 + 1:
			var cell := at + Vector2i(Vector2.from_angle(step * TAU / (ring * 8 + 1)) * ring)
			if sim.apply_command({"type": "place_building", "kind": kind, "cell": cell, "workers": sim.workers_at(0).slice(0, 3), "trees": [] as Array[Vector2i]}) == "":
				sim.apply_command({"type": "dev_finish", "id": sim.buildings[-1].id})
				return sim.buildings[-1]
	check(false, "nowhere for a %s" % kind)
	return null


## A watch house with someone in it.
func _post_watch(sim: Colony) -> void:
	var house := _build(sim, Defs.WATCH_HOUSE)
	for settler in sim.settlers.slice(0, 2):
		settler.site = house.id
		settler.sick = 0


# --- The sailors' trade ----------------------------------------------------------


func test_sailors_trade_for_tools() -> void:
	var sim := _with_ship(2, OCTOBER)
	check_eq(Calendar.text(Voyages.JAMESTOWN[2]["sails_by"]), "1 December 1608", "when Newport sailed")
	check(Sailors.keep_her(sim), "nobody trades")
	sim.needs_off = false
	var tools := _tools(sim)
	var food := sim.buildings[0].amount(B.Good.FOOD)
	var axe := sim.neighbors.axe_price(sim.day())
	for day in 40:
		Sailors.new_day(sim)
	var gone := tools - _tools(sim)
	check_eq(gone, sim.ship.tools_had, "tools gone, and tools her sailors had")
	check(gone * 100 > tools * 35 and gone * 100 < tools * 70, "%d of %d tools gone in 40 days" % [gone, tools])
	check_eq(sim.buildings[0].amount(B.Good.FOOD) - food, gone * B.TOOL_BUYS, "barrels that came ashore")
	check(sim.neighbors.axe_price(sim.day()) < axe, "the neighbors give as much for an axe")
	check(Warnings.is_so(sim, Warnings.Kind.SAILORS), "nobody speaks of it")
	check(Advice.warning(sim, {"kind": Warnings.Kind.SAILORS, "day": sim.day()})["say"].contains("%d tools" % gone), "how many he says")
	var loaded := Colony.new()
	loaded.from_dict(JSON.parse_string(sim.to_json()))
	check(loaded.to_json() == sim.to_json(), "it isn't saved")


func test_sailors_can_be_forbidden() -> void:
	var sim := _with_ship(2, OCTOBER)
	check(sim.apply_command({"type": "forbid_sailors", "on": true}) != "", "a rule that nobody sees kept")
	_post_watch(sim)
	check_eq(sim.apply_command({"type": "forbid_sailors", "on": true}), "", "forbidding it")
	check(Sailors.is_stopped(sim), "nobody keeps the rule")
	var minds := sim.settlers.filter(func(each: Settler) -> bool: return Morale.complaints(sim, each).has(B.Complaint.NO_TRADE)).size()
	check_eq(minds, sim.settlers.size(), "people who mind")
	sim.needs_off = false
	var tools := _tools(sim)
	for day in 40:
		Sailors.new_day(sim)
	check((tools - _tools(sim)) * 100 < tools * 20, "%d of %d tools gone all the same" % [tools - _tools(sim), tools])
	for settler in sim.settlers:
		settler.site = 0
	check(not Sailors.is_stopped(sim), "the rule keeps itself")
	sim.ship.at = Ship.At.SEA
	check(not Morale.complaints(sim, sim.settlers[0]).has(B.Complaint.NO_TRADE), "people mind once she has gone")


func test_sailors_ship_lies_long_unless_sent_home() -> void:
	var sim := _with_ship(2, OCTOBER)
	_run(sim, B.SHIP_STAYS + 3)
	check_eq(sim.ship.at, Ship.At.HERE, "where she is after two weeks")
	check(not Standing.weigh(sim).any(func(each: Array) -> bool: return each[0] == Standing.Matter.HURRIED), "London minds before she is sent")
	check_eq(sim.apply_command({"type": "send_ship_home"}), "", "sending her home")
	check(sim.apply_command({"type": "send_ship_home"}) != "", "sent home twice")
	check(Standing.weigh(sim).has([Standing.Matter.HURRIED, B.AGAINST_HURRY, 0]), "London doesn't mind")
	_run(sim, 3)
	check(sim.ship.at != Ship.At.HERE, "she stays")
	Standing.judge(sim)
	check(not sim.ship.was_hurried, "London holds it against the governor twice")
	# Left alone, she goes on her day.
	var other := _with_ship(2, OCTOBER)
	_skip_to(other, 566)
	other.ship.ticks_left = 1
	_run(other, 2)
	check(other.ship.at != Ship.At.HERE, "she stays past her day")
	# No other ship trades.
	for number: int in [0, 1]:
		check(not Sailors.are_here(_with_ship(number, 300)), "the sailors of ship %d trade" % number)


# --- The first summer ------------------------------------------------------------


func test_newcomers_first_summer() -> void:
	var sim := _with_ship(0, 250)  # January 1608.
	var founder := sim.settlers[0]
	var newcomer := sim.settlers[-1]
	check_eq([founder.came, newcomer.came], [0, 250], "days they landed")
	check_eq(Health.count_new(sim), Voyages.JAMESTOWN[0]["people"], "new people")
	check(not Health.is_first_summer(sim, newcomer), "it is summer in January")
	_skip_to(sim, 407)  # June.
	check(Health.is_first_summer(sim, newcomer), "it is nobody's first summer")
	check(not Health.is_first_summer(sim, founder), "it is the first men's first summer")
	check(Warnings.is_so(sim, Warnings.Kind.NEWCOMERS), "nobody speaks of it")
	_skip_to(sim, 506)  # 1 October.
	check_eq(Health.count_new(sim), 0, "new people after the summer")
	_skip_to(sim, 787)
	check(not Health.is_first_summer(sim, newcomer), "a second summer is as bad as the first")


## With the same water in them, twice as many of the new ones fall sick.
func test_newcomers_sicken_more() -> void:
	var fell := {}
	for came: int in [0, 250]:
		var sim := _jamestown()
		_skip_to(sim, 427)
		sim.needs_off = false
		fell[came] = 0
		for round in 60:
			for settler in sim.settlers:
				settler.came = came
				settler.sick = 0
				settler.morale = 80
				settler.home = 0
				settler.tainted = 1500
				Health.update_health(sim, settler)
				if settler.sick > 0 and settler.sick_of != Settler.Cause.CAUGHT:
					fell[came] += 1
	check(fell[250] * 10 > fell[0] * 16 and fell[250] * 10 < fell[0] * 25, "%d of the new fell sick, and %d of the others" % [fell[250], fell[0]])


# --- The sows --------------------------------------------------------------------


func test_hogs_are_left_as_newport_sails() -> void:
	var sim := _jamestown()
	check_eq(sim.hogs, 0, "hogs at the landing")
	check_eq(Construction.waits_for(sim, Defs.HOG_PEN), Defs.Unlock.HOGS, "what a pen waits for")
	check_eq(sim.apply_command({"type": "dev_ship"}), "", "sending the ship home")
	for i in 3 * B.TICKS_PER_DAY:
		sim.tick()
	check(sim.ship.at != Ship.At.HERE, "she is still here")
	check_eq(sim.hogs, B.HOGS_LEFT, "hogs once she has sailed")
	check_eq(Construction.waits_for(sim, Defs.HOG_PEN), Defs.Unlock.NONE, "what it waits for now")
	var said := sim.warnings.filter(func(given: Dictionary) -> bool: return given["kind"] == Warnings.Kind.HOGS)
	check_eq(said.size(), 1, "times somebody speaks of them")
	check_eq(said[0].get("building", ""), Defs.HOG_PEN, "what he would build")
	check(Advice.warning(sim, said[0])["say"].contains("Three sows"), "what he says")
	_build(sim, Defs.HOG_PEN)
	sim.hogs = 3
	check(not Hogs.are_breeding(sim), "they breed in the first summer")
	sim.tick_count = B.HOGS_BREED_FROM * B.TICKS_PER_DAY
	check(Hogs.are_breeding(sim), "they don't breed in the autumn")
	check_eq(_with_ship(1, 360).hogs, 0, "hogs with the Phoenix")


## Three left be in a pen are about sixty in a year and a half, if there is room for them.
func test_hogs_breed_in_a_pen() -> void:
	var sim := _jamestown()
	sim.tick_count = B.HOGS_BREED_FROM * B.TICKS_PER_DAY
	sim.hogs = 3
	var first := _build(sim, Defs.HOG_PEN)
	check_eq(Hogs.here(sim, first), 3, "hogs in it")
	for day in 547:
		Hogs.new_day(sim)
	check_eq(sim.hogs, B.HOGS_IN_PEN, "hogs in one pen")
	check(not Hogs.are_breeding(sim), "they breed with no room")
	sim.hogs = 3
	sim.hog_growth = 0
	var second := _build(sim, Defs.HOG_PEN)
	for day in 547:
		Hogs.new_day(sim)
	check(sim.hogs >= 48 and sim.hogs <= 60, "%d hogs after eighteen months" % sim.hogs)
	check_eq(Hogs.here(sim, first) + Hogs.here(sim, second), sim.hogs, "hogs in both")
	sim.hogs = 1
	sim.hog_growth = 0
	for day in 200:
		Hogs.new_day(sim)
	check_eq(sim.hogs, 1, "young from a sow alone")
	var loaded := Colony.new()
	loaded.from_dict(JSON.parse_string(sim.to_json()))
	check(loaded.to_json() == sim.to_json(), "it isn't saved")


func test_hogs_stray_with_no_pen() -> void:
	var sim := _jamestown()
	sim.hogs = 3
	for day in B.HOG_STRAYS - 1:
		Hogs.new_day(sim)
	check_eq(sim.hogs, 3, "hogs after some weeks")
	Hogs.new_day(sim)
	check_eq(sim.hogs, 2, "hogs once one has strayed")
	check_eq(sim.news.back()["why"], "strayed", "what people are told")
	for day in B.HOG_STRAYS * 2:
		Hogs.new_day(sim)
	check_eq(sim.hogs, 0, "hogs in the end")


func test_hogs_can_be_eaten() -> void:
	var sim := _jamestown()
	sim.hogs = 3
	var food := sim.total_stored(B.Good.FOOD)
	check(sim.apply_command({"type": "slaughter", "count": 4}) != "", "more killed than there are")
	check_eq(sim.apply_command({"type": "slaughter", "count": 3}), "", "killing them")
	check_eq([sim.hogs, sim.total_stored(B.Good.FOOD) - food], [0, 3 * B.HOG_BARRELS], "hogs left, and barrels of pork")


func test_hogs_are_stolen_by_the_hungry() -> void:
	var lost := {}
	for how: String in ["fed", "hungry", "guarded"]:
		var sim := _jamestown()
		sim.hogs = 30
		_build(sim, Defs.HOG_PEN)
		if how == "guarded":
			_post_watch(sim)
			check(Discipline.guard_of(sim, Hogs.pens(sim)[0]) != null, "the watch is too far off")
		sim.apply_command({"type": "dev_hunger", "days": 0 if how == "fed" else 16})
		lost[how] = 0
		for day in 300:
			sim.hogs = 30
			Hogs.new_day(sim)
			lost[how] += 30 - sim.hogs
	check_eq(lost["fed"], 0, "stolen by people with enough to eat")
	check(lost["hungry"] > 20 and lost["hungry"] < 55, "%d stolen in 300 hungry days" % lost["hungry"])
	check(lost["guarded"] * 2 < lost["hungry"], "%d stolen under guard, and %d without" % [lost["guarded"], lost["hungry"]])


func test_hogs_are_killed_by_raiders() -> void:
	var sim := _jamestown()
	sim.hogs = 10
	check_eq([Hogs.raid(sim), sim.hogs], [4, 6], "killed, and left")
	sim.hogs = 0
	check_eq(Hogs.raid(sim), 0, "killed when there are none")
