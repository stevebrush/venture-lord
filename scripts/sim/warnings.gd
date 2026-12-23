extends RefCounted
## What will end in disaster if the governor does nothing: the advisers stop the game to
## say so, once for each, and it is kept with their advice. What they say is in the view.
##
## They look once a day, and bring up one thing at a time, the most pressing first. The
## engineer does it too, to say that he is there, and each time that he has worked out how
## to make something: PLANS, with which "building". See research.gd.

enum Kind { HUNGRY, LOW_FOOD, DEAD, SICK, WATER, ROT, RATS, NO_FIRE, THEFT, GLOOM, WINTER, FIREWOOD, LONDON, ENGINEER, PLANS }

const B := preload("res://scripts/sim/balance.gd")
const Building := preload("res://scripts/sim/building.gd")
const Calendar := preload("res://scripts/sim/calendar.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Food := preload("res://scripts/sim/food.gd")
const Health := preload("res://scripts/sim/health.gd")
const Housing := preload("res://scripts/sim/housing.gd")
const Settler := preload("res://scripts/sim/settler.gd")
const Standing := preload("res://scripts/sim/standing.gd")
const Water := preload("res://scripts/sim/water.gd")
const Winter := preload("res://scripts/sim/winter.gd")

## The kinds that are worth saying again, this many days later. The rest are said once.
const AGAIN := {Kind.HUNGRY: 120, Kind.LOW_FOOD: 120, Kind.WINTER: 300, Kind.FIREWOOD: 300}


static func new_day(sim: Colony) -> void:
	if sim.needs_off or sim.settlers.is_empty():
		return
	for kind: Kind in Kind.values():
		if _may_say(sim, kind) and is_so(sim, kind):
			sim.warnings.append({"kind": kind, "day": sim.day(), "had_store": int(has(sim, Defs.STOREHOUSE)), "kept_bad": int(sim.keeps_bad_food), "sick_of": Health.main_cause(sim)})
			return


static func _may_say(sim: Colony, kind: Kind) -> bool:
	for i in range(sim.warnings.size() - 1, -1, -1):
		if sim.warnings[i]["kind"] == kind:
			return AGAIN.has(kind) and sim.day() - int(sim.warnings[i]["day"]) >= AGAIN[kind]
	return true


## Whether there is one of these, finished, or being built if `soon`.
static func has(sim: Colony, kind: String, soon := false) -> bool:
	return sim.buildings.any(func(each: Building) -> bool: return each.kind == kind and (each.done or soon))


## Whether there is cause to say it, as things are, and nothing has been done about it.
static func is_so(sim: Colony, kind: Kind) -> bool:
	match kind:
		Kind.HUNGRY:
			return Food.count_hungry(sim) * 100 >= sim.settlers.size() * B.WARN_HUNGRY
		Kind.LOW_FOOD:
			return Food.days_of_food(sim) < B.WARN_FOOD
		Kind.DEAD:
			return not sim.bodies.is_empty() and not has(sim, Defs.GRAVEYARD, true)
		Kind.SICK:
			return Health.count_sick(sim) >= B.WARN_SICK
		Kind.WATER:
			return Water.shore_water(sim) > B.Water.POOR and _drinks_from_the_shore(sim)
		Kind.ROT:
			return sim.barrels_gone_bad >= B.WARN_ROT
		Kind.RATS:
			return sim.barrels_gnawed >= B.WARN_RATS
		Kind.NO_FIRE:
			return sim.day() >= B.WARN_NO_FIRE and not has(sim, Defs.COOK_FIRE, true) and not has(sim, Defs.KITCHEN, true)
		Kind.THEFT:
			return sim.thefts > sim.thieves_caught and not has(sim, Defs.WATCH_HOUSE, true)
		Kind.GLOOM:
			var total := 0
			for settler in sim.settlers:
				total += settler.morale
			return total < sim.settlers.size() * B.WARN_MORALE
		Kind.WINTER:
			var month: int = Calendar.date(sim.day())["month"]
			var is_near := month >= B.WARN_WINTER or month <= 2
			return is_near and Housing.homes(sim) < sim.settlers.size() * 3 / 4
		Kind.FIREWOOD:
			return Winter.is_short(sim)
		Kind.ENGINEER:
			return sim.day() >= B.WARN_ENGINEER and sim.studying != ""
		Kind.LONDON:
			return sim.ending == Standing.Ending.PLAYING and sim.day() >= B.WARN_LONDON and Standing.would_be(sim) < B.WARNED_BELOW
	return false


## Whether there is no well, dug or being dug, and the cooks can't get to a river that is
## better.
static func _drinks_from_the_shore(sim: Colony) -> bool:
	if has(sim, Defs.WELL, true):
		return false
	return not sim.buildings.any(func(each: Building) -> bool:
		return each.job() == Defs.Job.COOK and Water.water_for(sim, each).get("is_river", false)
	)
