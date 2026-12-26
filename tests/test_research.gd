extends "res://tests/test_colony.gd"
## The engineer: what is suggested and when, what he works out, and what may be built then.
## Shares the helpers of the other colony tests, but only runs its own.

const Advice := preload("res://scripts/view/advice.gd")
const BuildWindow := preload("res://scripts/view/build_window.gd")
const Orders := preload("res://scripts/sim/orders.gd")
const Research := preload("res://scripts/sim/research.gd")
const ShipWindow := preload("res://scripts/view/ship_window.gd")
const Warnings := preload("res://scripts/sim/warnings.gd")


func _runs(method_name: String) -> bool:
	return method_name.begins_with("test_research_")


## A colony that has nothing worked out, and no troubles.
func _new_colony() -> Colony:
	var sim := _colony()
	sim.apply_command({"type": "dev_unlock", "on": false})
	return sim


func _days_for(kind: String) -> int:
	return Defs.DEFS[kind]["study"]


func _suggest(sim: Colony, kind: String) -> void:
	sim.warnings.append({"kind": Warnings.BUILDS.find_key(kind), "day": sim.day(), "building": kind})


func _plans_told(sim: Colony) -> Array:
	return sim.warnings.filter(func(given: Dictionary) -> bool: return given["kind"] == Warnings.Kind.PLANS).map(func(given: Dictionary) -> String: return given["building"])


func _add(sim: Colony, kind: String, done := true) -> Building:
	var building := Building.new()
	building.id = 900 + sim.buildings.size()
	building.kind = kind
	building.cell = sim.map.landing
	building.done = done
	sim.buildings.append(building)
	return building


func test_research_what_is_ready_at_the_landing() -> void:
	var sim := _new_colony()
	for kind: String in [Defs.LUMBER_CAMP, Defs.COOK_FIRE, Defs.STOREHOUSE, Defs.BUNKHOUSE, Defs.FISHING_STAGE, Defs.HUNTING_CAMP, Defs.OUTPOST]:
		check_eq(Construction.waits_for(sim, kind), Defs.Unlock.NONE, "what a %s waits for" % kind)
	for kind in Research.KINDS:
		check_eq(Construction.waits_for(sim, kind), Defs.Unlock.TROUBLE, "what a %s waits for" % kind)
		check(sim.apply_command({"type": "study", "kind": kind}) != "", "he can be asked for a %s before anyone thought of it" % kind)
		check(Warnings.BUILDS.values().has(kind) or Orders.TAKES.values().has(kind), "nothing makes anyone think of a %s" % kind)
	for kind: String in Defs.DEFS:
		check_eq(Defs.DEFS[kind].has("study"), Research.KINDS.has(kind), "whether he works out a %s" % kind)


func test_research_he_waits_to_be_asked() -> void:
	var sim := _new_colony()
	_run(sim, 2)
	check(sim.studying == "" and not Research.is_idle(sim), "he has something to do at the landing")
	_suggest(sim, Defs.WELL)
	check_eq(Construction.waits_for(sim, Defs.WELL), Defs.Unlock.PLANS, "what a well waits for once it is suggested")
	_run(sim, 3)
	check(sim.studying == "" and sim.studied.is_empty() and Research.is_idle(sim), "he started without being asked")
	check_eq(sim.apply_command({"type": "study", "kind": Defs.WELL}), "", "asking him for a well")
	_run(sim, _days_for(Defs.WELL) - 1)
	check(Construction.waits_for(sim, Defs.WELL) == Defs.Unlock.PLANS and _plans_told(sim).is_empty(), "he was done too soon")
	check_eq(Research.days_left(sim, Defs.WELL), 1, "days left")
	_run(sim, 1)
	check_eq(Construction.waits_for(sim, Defs.WELL), Defs.Unlock.NONE, "what a well waits for when he is done")
	check_eq(_plans_told(sim), [Defs.WELL], "what he has told the governor")
	check(sim.studying == "" and not Research.is_idle(sim), "he went on to something else")
	check(sim.apply_command({"type": "study", "kind": Defs.WELL}) != "", "he can be asked for it again")


func test_research_he_keeps_what_he_has_done() -> void:
	var sim := _new_colony()
	_suggest(sim, Defs.WELL)
	_suggest(sim, Defs.CHAPEL)
	sim.apply_command({"type": "study", "kind": Defs.WELL})
	_run(sim, 5)
	sim.apply_command({"type": "study", "kind": Defs.CHAPEL})
	_run(sim, 3)
	check_eq([sim.studying, sim.studied], [Defs.CHAPEL, {Defs.WELL: 5, Defs.CHAPEL: 3}], "what he does, and what he has kept")
	check(sim.apply_command({"type": "study", "kind": Defs.BUNKHOUSE}) != "", "he can be asked for a bunkhouse, which anyone can build")


## Each trouble makes an adviser suggest something, and none of them is there at the landing.
func test_research_each_trouble_suggests_something() -> void:
	var sim := _new_colony()
	_run(sim, 1)
	for kind: Warnings.Kind in Warnings.BUILDS:
		check(not Warnings.is_so(sim, kind), "%s at the landing" % Warnings.Kind.keys()[kind])
	var bring_on := {
		Warnings.Kind.WATER: func() -> void:
			sim.settlers[0].sick = 9
			sim.settlers[0].sick_of = Settler.Cause.WATER,
		Warnings.Kind.THEFT: func() -> void: sim.thefts = 1,
		Warnings.Kind.CATCH: func() -> void: sim.catch_gone_bad = B.WARN_ROT,
		Warnings.Kind.GRIEF: func() -> void:
			for i in B.WARN_DEATHS:
				sim.deaths_lately.append(sim.day()),
		Warnings.Kind.HOMES: func() -> void: sim.settlers[1].is_woman = true,
		Warnings.Kind.COLD_MEALS: func() -> void:
			for settler in sim.settlers:
				settler.last_meal = Settler.Meal.COLD
			_add(sim, Defs.COOK_FIRE)
			_add(sim, Defs.WELL),
	}
	var for_him := Warnings.BUILDS.keys().filter(func(kind: Warnings.Kind) -> bool: return Research.KINDS.has(Warnings.BUILDS[kind]) and kind != Warnings.Kind.GLUT)  # Which is only for Jamestown.
	check_eq(bring_on.size(), for_him.size(), "troubles tried")
	for kind: Warnings.Kind in bring_on:
		bring_on[kind].call()
		check(Warnings.is_so(sim, kind), "no cause for %s" % Warnings.Kind.keys()[kind])
		var built := _add(sim, Warnings.BUILDS[kind], false)
		check(not Warnings.is_so(sim, kind), "still %s with a %s being built" % [Warnings.Kind.keys()[kind], built.kind])
		sim.buildings.erase(built)


## The advisers bring them up one a day, and that is when each can be asked for.
func test_research_the_advisers_bring_it_up() -> void:
	var sim := _new_colony()
	sim.apply_command({"type": "dev_needs", "on": true})
	sim.catch_gone_bad = B.WARN_ROT
	sim.tick_count = B.ADVISERS_FROM * B.TICKS_PER_DAY
	_run(sim, 4)  # They say one thing a day.
	var said := sim.warnings.filter(func(given: Dictionary) -> bool: return given["kind"] == Warnings.Kind.CATCH)
	check_eq(said.map(func(given: Dictionary) -> String: return given["building"]), [Defs.SMOKEHOUSE], "what they said")
	check(Research.can_study(sim, Defs.SMOKEHOUSE) and not Research.can_study(sim, Defs.WELL), "what he can be asked for")


## What London asks for, and the means to make it, come by the same ship.
func test_research_what_london_orders() -> void:
	var sim := _new_colony()
	check_eq(Orders.asked_for(sim), [] as Array[String], "what the first orders take")
	_run_until(sim, func() -> bool:
		sim.apply_command({"type": "dev_ship"})
		return not sim.ship.landings.is_empty(), 12)
	check_eq(sim.ship.landings.size(), 1, "ships that landed")
	check_eq(Orders.newly_asked(sim), [Defs.WATCH_HOUSE, Defs.COOPERAGE, Defs.CHAPEL] as Array[String], "what it brought")
	for kind in Orders.newly_asked(sim):
		check(Research.can_study(sim, kind), "he can't be asked for a %s" % kind)
		check(ShipWindow.BROUGHT.has(kind), "the ship's window says nothing of a %s" % kind)
	check(Research.is_idle(sim), "he isn't waiting to be asked")
	check(not Research.can_study(sim, Defs.HOUSE), "it brought more than that")
	# Nobody suggests a chapel when the trouble does come, but a thief is news.
	sim.apply_command({"type": "dev_needs", "on": true})
	sim.warnings.clear()
	for i in B.WARN_DEATHS:
		sim.deaths_lately.append(sim.day())
	sim.thefts = 1
	sim.tick_count = maxi(sim.tick_count, B.ADVISERS_FROM * B.TICKS_PER_DAY)
	for i in 4:
		Warnings.new_day(sim)
	var said := sim.warnings.map(func(given: Dictionary) -> int: return given["kind"])
	check(Warnings.is_so(sim, Warnings.Kind.GRIEF) and not said.has(Warnings.Kind.GRIEF), "it was suggested twice")
	check(said.has(Warnings.Kind.THEFT), "nobody speaks of the thief")
	sim.ship.landings.append(sim.ship.landings[0])
	check_eq(Orders.newly_asked(sim), [] as Array[String], "what the next ship brought")
	check(Research.can_study(sim, Defs.COOPERAGE), "he forgot the cooperage")


func test_research_is_kept_in_a_save() -> void:
	var sim := _new_colony()
	_suggest(sim, Defs.HOUSE)
	sim.apply_command({"type": "study", "kind": Defs.HOUSE})
	_run(sim, 4)
	var loaded := Colony.new()
	loaded.from_dict(JSON.parse_string(sim.to_json()))
	check_eq([loaded.studying, loaded.studied], [Defs.HOUSE, {Defs.HOUSE: 4}], "what he was at")
	check_eq(Construction.waits_for(loaded, Defs.HOUSE), Defs.Unlock.PLANS, "what a house waits for")
	for each: Colony in [sim, loaded]:
		_run(each, 30)
	check_eq(loaded.to_json(), sim.to_json(), "the two colonies a month later")


func test_research_has_words() -> void:
	var sim := _new_colony()
	for kind in Research.KINDS:
		check(BuildWindow.STUDIED.has(kind) and Advice.PLANS.has(kind), "nothing is said of a %s" % kind)
		var said := Advice.warning(sim, {"kind": Warnings.Kind.PLANS, "day": 0, "building": kind})
		check(said["title"] != "" and said["say"].length() > 40, "of a %s he says '%s'" % [kind, said["say"]])
	for kind: Warnings.Kind in Warnings.BUILDS:
		if not Research.KINDS.has(Warnings.BUILDS[kind]) or kind == Warnings.Kind.GLUT:  # A hunter's camp can be built at once, and a smokehouse at Jamestown.
			continue
		var given := {"kind": kind, "day": 0, "building": Warnings.BUILDS[kind]}
		check(Advice.warning(sim, given)["say"].contains("our engineer"), "nobody speaks of the engineer: '%s'" % Advice.warning(sim, given)["say"])
