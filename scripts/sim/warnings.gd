extends RefCounted
## What will end in disaster if the governor does nothing: the advisers stop the game to
## say so, once for each, and it is kept with their advice. What they say is in the view.
##
## They look once a day, and bring up one thing at a time, the most pressing first. Some
## suggest a "building", which is the first that the player hears of it, and from then on the
## engineer can be asked to work it out. When he has, he stops the game too, with PLANS for
## that "building". See research.gd. A ship can also bring word of one, as a REWARD.

enum Kind { HUNGRY, LOW_FOOD, DEAD, SICK, WATER, ROT, RATS, NO_FIRE, THEFT, CATCH, COLD_MEALS, GRIEF, HOMES, GLOOM, WINTER, FIREWOOD, LONDON, PLANS, REWARD }

const B := preload("res://scripts/sim/balance.gd")
const Building := preload("res://scripts/sim/building.gd")
const Calendar := preload("res://scripts/sim/calendar.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Food := preload("res://scripts/sim/food.gd")
const Health := preload("res://scripts/sim/health.gd")
const Housing := preload("res://scripts/sim/housing.gd")
const Kitchens := preload("res://scripts/sim/kitchens.gd")
const Orders := preload("res://scripts/sim/orders.gd")
const Research := preload("res://scripts/sim/research.gd")
const Settler := preload("res://scripts/sim/settler.gd")
const Standing := preload("res://scripts/sim/standing.gd")
const Water := preload("res://scripts/sim/water.gd")
const Winter := preload("res://scripts/sim/winter.gd")

## What each trouble makes them suggest. London may order one before there is any trouble:
## then they bring it up some time after the orders came, with "ordered" set.
const BUILDS := {
	Kind.WATER: Defs.WELL, Kind.THEFT: Defs.WATCH_HOUSE, Kind.CATCH: Defs.SMOKEHOUSE,
	Kind.COLD_MEALS: Defs.KITCHEN, Kind.GRIEF: Defs.CHAPEL, Kind.HOMES: Defs.HOUSE,
}
const ORDERED := {Kind.WATER: Orders.Order.WELL, Kind.THEFT: Orders.Order.WATCH, Kind.GRIEF: Orders.Order.SABBATH}

## The kinds that are worth saying again, this many days later. The rest are said once.
const AGAIN := {Kind.HUNGRY: 120, Kind.LOW_FOOD: 120, Kind.WINTER: 300, Kind.FIREWOOD: 300}


static func new_day(sim: Colony) -> void:
	if sim.needs_off or sim.settlers.is_empty():
		return
	for kind: Kind in Kind.values():
		if not _may_say(sim, kind):
			continue
		var is_trouble := is_so(sim, kind)
		if not is_trouble and not _is_ordered(sim, kind):
			continue
		# If a ship has brought word of it, that is enough, but for what may kill or rob them.
		if BUILDS.has(kind) and Research.is_suggested(sim, BUILDS[kind]) and not (is_trouble and kind in [Kind.WATER, Kind.THEFT]):
			continue
		var given := {"kind": kind, "day": sim.day(), "had_store": int(has(sim, Defs.STOREHOUSE)), "kept_bad": int(sim.keeps_bad_food), "sick_of": Health.main_cause(sim)}
		if BUILDS.has(kind):
			given["building"] = BUILDS[kind]
			given["ordered"] = int(not is_trouble)
		sim.warnings.append(given)
		return


## Whether London has been waiting a while for what this would make them suggest.
static func _is_ordered(sim: Colony, kind: Kind) -> bool:
	if not ORDERED.has(kind) or has(sim, BUILDS[kind], true) or not Orders.current(sim).has(ORDERED[kind]):
		return false
	var since := 0 if sim.ship.landings.is_empty() else int(sim.ship.landings.back()["day"])
	return sim.day() - since >= B.WARN_ORDERS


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
			if has(sim, Defs.WELL, true):
				return false
			return Health.causes(sim).has(Settler.Cause.WATER) or Water.shore_water(sim) > B.Water.POOR and _drinks_from_the_shore(sim)
		Kind.ROT:
			return sim.barrels_gone_bad >= B.WARN_ROT
		Kind.RATS:
			return sim.barrels_gnawed >= B.WARN_RATS
		Kind.NO_FIRE:
			return sim.day() >= B.WARN_NO_FIRE and not has(sim, Defs.COOK_FIRE, true) and not has(sim, Defs.KITCHEN, true)
		Kind.THEFT:
			return sim.thefts > sim.thieves_caught and not has(sim, Defs.WATCH_HOUSE, true)
		Kind.CATCH:
			return sim.catch_gone_bad >= B.WARN_ROT and not has(sim, Defs.SMOKEHOUSE, true)
		Kind.COLD_MEALS:  # Though there is a cook fire. A kitchen has to stand by a well.
			if not has(sim, Defs.COOK_FIRE) or not has(sim, Defs.WELL) or has(sim, Defs.KITCHEN, true):
				return false
			var cold := sim.settlers.filter(func(each: Settler) -> bool: return each.last_meal == Settler.Meal.COLD).size()
			return cold * 100 > sim.settlers.size() * B.WARN_COLD or sim.buildings.any(func(each: Building) -> bool: return Kitchens.lacks_wood(sim, each))
		Kind.GRIEF:
			return Health.deaths_lately(sim) >= B.WARN_DEATHS and not has(sim, Defs.CHAPEL, true)
		Kind.HOMES:
			var are_families := sim.settlers.any(func(each: Settler) -> bool: return each.is_woman)
			return (are_families or Health.causes(sim).get(Settler.Cause.CAUGHT, 0) >= B.WARN_CAUGHT) and not has(sim, Defs.HOUSE, true)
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
		Kind.LONDON:
			return sim.ending == Standing.Ending.PLAYING and sim.day() >= B.WARN_LONDON and Standing.would_be(sim) < B.WARNED_BELOW
	return false


## Whether the cooks can't get to a river that is better.
static func _drinks_from_the_shore(sim: Colony) -> bool:
	return not sim.buildings.any(func(each: Building) -> bool:
		return each.job() == Defs.Job.COOK and Water.water_for(sim, each).get("is_river", false)
	)
