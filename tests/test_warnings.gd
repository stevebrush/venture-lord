extends "res://tests/test_case.gd"
## When the advisers stop the game to say that something will end badly.

const Voyages := preload("res://scripts/sim/voyages.gd")
const Advice := preload("res://scripts/view/advice.gd")
const B := preload("res://scripts/sim/balance.gd")
const Building := preload("res://scripts/sim/building.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Health := preload("res://scripts/sim/health.gd")
const Place := preload("res://scripts/sim/place.gd")
const Settler := preload("res://scripts/sim/settler.gd")
const Warnings := preload("res://scripts/sim/warnings.gd")
const Widgets := preload("res://scripts/view/widgets.gd")


func _colony() -> Colony:
	var sim := Colony.new()
	sim.setup(1, Place.jamestown())
	return sim


func _add(sim: Colony, kind: String, done := true) -> Building:
	var building := Building.new()
	building.id = 900 + sim.buildings.size()
	building.kind = kind
	building.cell = sim.map.landing
	building.done = done
	sim.buildings.append(building)
	return building


## Everything a colony that does nothing is told, and that each comes once and in time.
func test_warnings_to_a_colony_that_does_nothing() -> void:
	var sim := _colony()
	var days := {}
	while sim.day() < 75 and not sim.settlers.is_empty():
		var before := sim.warnings.size()
		var day := sim.day()
		while sim.day() == day:
			sim.tick()
		check(sim.warnings.size() <= before + 1, "two at once on day %d" % sim.day())
	for given in sim.warnings:
		if given["kind"] == Warnings.Kind.PLANS:  # Once for each building.
			continue
		check(not days.has(given["kind"]), "%s was said twice" % Warnings.Kind.keys()[given["kind"]])
		days[given["kind"]] = given["day"]
	for kind: Warnings.Kind in [Warnings.Kind.ROT, Warnings.Kind.NO_FIRE, Warnings.Kind.WATER, Warnings.Kind.LOW_FOOD]:
		check(days.has(kind), "nobody said anything about %s: %s" % [Warnings.Kind.keys()[kind], days])
	check(days[Warnings.Kind.ROT] > B.SPOIL_FROM and days[Warnings.Kind.ROT] <= 14 and days[Warnings.Kind.NO_FIRE] <= B.ADVISERS_FROM + 1 and days.values().min() == B.ADVISERS_FROM, "the first came on %s" % days)
	check(days[Warnings.Kind.WATER] >= 18 and days[Warnings.Kind.WATER] <= 21, "the water on day %d" % days[Warnings.Kind.WATER])
	if days.has(Warnings.Kind.HUNGRY):
		check(days[Warnings.Kind.HUNGRY] > days[Warnings.Kind.LOW_FOOD] + 7, "too late to do anything: %s" % days)
	var loaded := Colony.new()
	loaded.from_dict(JSON.parse_string(sim.to_json()))
	check(loaded.warnings == sim.warnings, "what was said is lost on loading")


## Nothing is said about what is being seen to.
func test_warnings_only_if_nothing_is_done() -> void:
	var sim := _colony()
	sim.tick_count = 40 * B.TICKS_PER_DAY  # June.
	for each: Array in [[Warnings.Kind.NO_FIRE, Defs.COOK_FIRE], [Warnings.Kind.WATER, Defs.WELL]]:
		check(Warnings.is_so(sim, each[0]), "no cause for %s" % Warnings.Kind.keys()[each[0]])
		var building := _add(sim, each[1], false)
		check(not Warnings.is_so(sim, each[0]), "still warned of %s, with a %s being built" % [Warnings.Kind.keys()[each[0]], each[1]])
		sim.buildings.erase(building)
	sim.barrels_gone_bad = B.WARN_ROT
	check(Warnings.is_so(sim, Warnings.Kind.ROT), "nothing about the rot")
	var store := _add(sim, Defs.STOREHOUSE, false)
	check(not Warnings.is_so(sim, Warnings.Kind.ROT), "still warned of rot, with a storehouse being built")
	sim.buildings.erase(store)
	sim.thefts = 1
	check(Warnings.is_so(sim, Warnings.Kind.THEFT), "nothing about the thief")
	sim.thieves_caught = 1
	check(not Warnings.is_so(sim, Warnings.Kind.THEFT), "a warning of a thief who was caught")
	check(not Warnings.is_so(sim, Warnings.Kind.WINTER), "a warning of winter in June")
	sim.tick_count = 117 * B.TICKS_PER_DAY  # September, weeks before it is cold.
	check(Warnings.is_so(sim, Warnings.Kind.WINTER), "nothing about winter in September")
	check_eq(Health.cold(sim), 0, "how cold it is when they say so")
	for i in 3:
		_add(sim, Defs.BUNKHOUSE)
	check(not Warnings.is_so(sim, Warnings.Kind.WINTER), "a warning of winter with roofs over ninety")


## Hunger is worth saying again months later. Most things are not.
func test_warnings_said_again() -> void:
	var sim := _colony()
	for settler in sim.settlers:
		settler.hunger = B.HUNGRY_AT
	Warnings.new_day(sim)
	check(sim.warnings.is_empty(), "the advisers can't wait")
	sim.tick_count = B.ADVISERS_FROM * B.TICKS_PER_DAY
	Warnings.new_day(sim)
	check_eq(sim.warnings.back()["kind"], Warnings.Kind.HUNGRY, "what comes first")
	sim.warnings.append({"kind": Warnings.Kind.ROT, "day": 0, "had_store": 0})
	sim.barrels_gone_bad = 1
	var said := sim.warnings.size()
	sim.tick_count = (B.ADVISERS_FROM + Warnings.AGAIN[Warnings.Kind.HUNGRY] - 1) * B.TICKS_PER_DAY
	check(not Warnings._may_say(sim, Warnings.Kind.HUNGRY), "hungry again too soon")
	sim.tick_count += B.TICKS_PER_DAY
	Warnings.new_day(sim)
	check(sim.warnings.size() == said + 1 and sim.warnings.back()["kind"] == Warnings.Kind.HUNGRY, "nobody said it again")
	check(not Warnings._may_say(sim, Warnings.Kind.ROT), "rot would be brought up twice")


func test_warnings_have_words() -> void:
	var sim := _colony()
	var titles := {}
	for kind: int in Warnings.Kind.values():
		if kind == Warnings.Kind.UNUSED:
			continue
		var said := Advice.warning(sim, {"kind": kind, "day": 3, "had_store": 0, "sick_of": Settler.Cause.COLD, "building": Defs.WELL})
		titles[said["title"]] = true
		var who := [Widgets.ENGINEER] if kind in [Warnings.Kind.PLANS, Warnings.Kind.ENGINEER] else [Widgets.NEWPORT] if kind in [Warnings.Kind.GOLD, Warnings.Kind.REBUILD] else [Widgets.SOLDIER, Widgets.SAILOR]
		check(said["who"] in who and said["say"].length() > 60, "%s: %s" % [Warnings.Kind.keys()[kind], said])
	check_eq(titles.size(), Warnings.Kind.size() - 1, "different titles")
	sim.ship.landings.append({"day": 0, "met": [], "missed": []})  # Before it, there can't be a well.
	sim.ship.step = Voyages.Step.PLANTING
	for cause: int in Settler.Cause.values():
		var words: String = Advice.warning(sim, {"kind": Warnings.Kind.SICK, "day": 3, "sick_of": cause})["say"]
		check(words.contains(Advice.SICKNESS[cause]), "of cause %d he says '%s'" % [cause, words])
	var bare: String = Advice.warning(sim, {"kind": Warnings.Kind.ROT, "day": 3, "had_store": 0})["say"]
	var stored: String = Advice.warning(sim, {"kind": Warnings.Kind.ROT, "day": 3, "had_store": 1})["say"]
	check(bare.contains("we need a storehouse"), "with no storehouse he says '%s'" % bare)
	check(not stored.contains("we need a storehouse"), "with one he says '%s'" % stored)
