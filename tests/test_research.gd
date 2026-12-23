extends "res://tests/test_colony.gd"
## The engineer: what is suggested and when, what he works out, and what may be built then.
## Shares the helpers of the other colony tests, but only runs its own.

const Advice := preload("res://scripts/view/advice.gd")
const BuildWindow := preload("res://scripts/view/build_window.gd")
const Research := preload("res://scripts/sim/research.gd")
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
	sim.warnings.append({"kind": Warnings.BUILDS.find_key(kind), "day": sim.day(), "building": kind, "ordered": 0})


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
		check(Warnings.BUILDS.values().has(kind), "nothing makes anyone think of a %s" % kind)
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
	check_eq(bring_on.size(), Warnings.BUILDS.size(), "troubles tried")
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
	_run(sim, 1)
	var said: Dictionary = sim.warnings.back()
	check_eq([said["kind"], said["building"], said["ordered"]], [Warnings.Kind.CATCH, Defs.SMOKEHOUSE, 0], "what they said")
	check(Research.can_study(sim, Defs.SMOKEHOUSE) and not Research.can_study(sim, Defs.WELL), "what he can be asked for")


## London orders a watch house, whether or not anyone steals.
func test_research_what_london_orders() -> void:
	for is_built: bool in [false, true]:
		var sim := _new_colony()
		if is_built:
			_add(sim, Defs.WATCH_HOUSE)
		sim.tick_count = (B.WARN_ORDERS - 1) * B.TICKS_PER_DAY
		check(not Warnings._is_ordered(sim, Warnings.Kind.THEFT), "they bring up the orders too soon")
		sim.tick_count = B.WARN_ORDERS * B.TICKS_PER_DAY
		check_eq(Warnings._is_ordered(sim, Warnings.Kind.THEFT), not is_built, "whether they bring up the orders")
		check(not Warnings._is_ordered(sim, Warnings.Kind.WATER), "a well isn't ordered yet")
	for order: int in Warnings.ORDERED.values():
		check(Warnings.Orders.LISTS.any(func(list: Array) -> bool: return list.has(order)), "nobody orders %d" % order)


## A ship brings the first thing nobody has thought of, if nearly all its orders are done.
func test_research_a_ship_brings_a_reward() -> void:
	var sim := _new_colony()
	Research.reward(sim, B.REWARD_MISSES + 1)
	check(sim.warnings.is_empty(), "a reward for a governor who did too little")
	_suggest(sim, Research.REWARDS[0])
	Research.reward(sim, B.REWARD_MISSES)
	var brought: String = Research.REWARDS[1]
	check_eq([sim.warnings.back()["kind"], sim.warnings.back()["building"]], [Warnings.Kind.REWARD, brought], "what it brought")
	check(Research.can_study(sim, brought), "the engineer can't be asked for it")
	# Nobody suggests it again when the trouble does come.
	sim.apply_command({"type": "dev_needs", "on": true})
	for settler in sim.settlers:
		settler.last_meal = Settler.Meal.COLD
	_add(sim, Defs.COOK_FIRE)
	_add(sim, Defs.WELL)
	check(brought == Defs.KITCHEN and Warnings.is_so(sim, Warnings.Kind.COLD_MEALS), "there is no cause for it")
	var said := sim.warnings.size()
	Warnings.new_day(sim)
	check(sim.warnings.size() == said, "it was suggested twice")
	for i in Research.KINDS.size():
		Research.reward(sim, 0)
	for kind in Research.KINDS:
		check(Research.can_study(sim, kind), "no ship ever brings a %s" % kind)
		check(Advice.REWARDS.has(kind), "nothing is said of a ship that brings a %s" % kind)
	said = sim.warnings.size()
	Research.reward(sim, 0)
	check_eq(sim.warnings.size(), said, "what was said once there was nothing left to bring")


## The ship itself does it, by the orders it finds carried out.
func test_research_the_ship_lands_with_it() -> void:
	for is_good: bool in [false, true]:
		var sim := _new_colony()
		if is_good:
			_add(sim, Defs.WATCH_HOUSE)
			_add(sim, Defs.STOREHOUSE)
			for i in 4:
				_add(sim, Defs.BUNKHOUSE)
			Housing.house_people(sim)
		for part in 12:
			if not sim.ship.landings.is_empty():
				break
			sim.apply_command({"type": "dev_ship"})
			_run(sim, 1)
		check_eq(sim.ship.landings.size(), 1, "ships that landed")
		var rewards := sim.warnings.filter(func(given: Dictionary) -> bool: return given["kind"] == Warnings.Kind.REWARD)
		check_eq(rewards.size(), int(is_good), "rewards, with %d orders missed" % sim.ship.landings[0]["missed"].size())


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
		var given := {"kind": kind, "day": 0, "building": Warnings.BUILDS[kind], "ordered": 0}
		check(Advice.warning(sim, given)["say"].contains("our engineer"), "nobody speaks of the engineer: '%s'" % Advice.warning(sim, given)["say"])
		if Warnings.ORDERED.has(kind):
			given["ordered"] = 1
			check(Advice.warning(sim, given)["title"].begins_with("London"), "of an order they say '%s'" % Advice.warning(sim, given)["title"])
