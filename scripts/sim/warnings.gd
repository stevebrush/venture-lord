extends RefCounted
## What will end in disaster if the governor does nothing. The advisers say so, once for each. They stop the
## game only if it brings something new to build or to do, and the rest is on their page at the desk (ADVICE_ONLY). What they say is in the view.
##
## They look once a day, and bring up one thing at a time, the most pressing first. Some
## suggest a "building", which is the first that the player hears of it, and from then on the
## engineer can be asked to work it out. When he has, he stops the game too, with PLANS for
## that "building". See research.gd.

enum Kind { HUNGRY, LOW_FOOD, DEAD, SICK, WATER, ROT, RATS, NO_FIRE, THEFT, CATCH, COLD_MEALS, GRIEF, HOMES, GLOOM, WINTER, FIREWOOD, LONDON, PLANS, FISH_LEAVE, STURGEON, ENGINEER, BOARDS, SAILORS, NEWCOMERS, HOGS, GOLD, SMOKE, PLANTING, REBUILD, SAIL, STORE, GLUT, WORN, MANY_SICK, HUNT }

const B := preload("res://scripts/sim/balance.gd")
const Building := preload("res://scripts/sim/building.gd")
const Calendar := preload("res://scripts/sim/calendar.gd")
const Cards := preload("res://scripts/sim/cards.gd")
const Clapboard := preload("res://scripts/sim/clapboard.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Expedition := preload("res://scripts/sim/expedition.gd")
const Fishing := preload("res://scripts/sim/fishing.gd")
const Food := preload("res://scripts/sim/food.gd")
const Health := preload("res://scripts/sim/health.gd")
const Kitchens := preload("res://scripts/sim/kitchens.gd")
const Morale := preload("res://scripts/sim/morale.gd")
const Plenty := preload("res://scripts/sim/plenty.gd")
const Repairs := preload("res://scripts/sim/repairs.gd")
const Research := preload("res://scripts/sim/research.gd")
const Sailors := preload("res://scripts/sim/sailors.gd")
const Settler := preload("res://scripts/sim/settler.gd")
const Story := preload("res://scripts/sim/story.gd")
const Standing := preload("res://scripts/sim/standing.gd")
const Water := preload("res://scripts/sim/water.gd")
const WaterHouse := preload("res://scripts/sim/water_house.gd")
const Winter := preload("res://scripts/sim/winter.gd")

## What each trouble makes them suggest.
const BUILDS := {
	Kind.WATER: Defs.WELL, Kind.THEFT: Defs.WATCH_HOUSE, Kind.CATCH: Defs.SMOKEHOUSE,
	Kind.COLD_MEALS: Defs.KITCHEN, Kind.GRIEF: Defs.CHAPEL, Kind.HOMES: Defs.HOUSE,
	Kind.SAIL: Defs.SAIL_CHURCH, Kind.DEAD: Defs.GRAVEYARD, Kind.BOARDS: Defs.CLAPBOARD_YARD,
	Kind.GLUT: Defs.SMOKEHOUSE, Kind.WORN: Defs.WORKSHOP,
	Kind.HUNT: Defs.HUNTING_CAMP, Kind.MANY_SICK: Defs.SICK_TENT,
}
## Those that bring nothing new to build or to do. They don't stop the game, and are only on the Advice page.
const ADVICE_ONLY: Array[Kind] = [
	Kind.HUNGRY, Kind.LOW_FOOD, Kind.SICK, Kind.ROT, Kind.RATS, Kind.NO_FIRE, Kind.GLOOM, Kind.WINTER, Kind.FIREWOOD, Kind.LONDON,
	Kind.FISH_LEAVE, Kind.STURGEON, Kind.NEWCOMERS,
]
## Where people choose their own work, only these bring up something new. The rest is there from the start, or comes with
## somebody off a ship. See cards.gd.
const BROUGHT_UP: Array[String] = Cards.THOUGHT_OF + [Defs.GRAVEYARD]
const HUNT_FROM := Vector2i(9, 1)  ## When somebody thinks of hunting, or with fewer days of food than this.
const HUNT_BELOW := 20.0
## What comes before the rest: a thief, as each day without a watch costs more, and then news that is no trouble.
const FIRST: Array[Kind] = [Kind.THEFT, Kind.GLUT, Kind.STURGEON, Kind.SAILORS, Kind.NEWCOMERS, Kind.ENGINEER]
## Those that are news even when what would help has to wait for a ship. The rest are kept
## until it has come.
const TOLD_ANYWAY: Array[Kind] = [Kind.WATER]

## The kinds that are worth saying again, this many days later. The rest are said once.
const AGAIN := {Kind.HUNGRY: 120, Kind.LOW_FOOD: 120, Kind.WINTER: 300, Kind.FIREWOOD: 300, Kind.NEWCOMERS: 300}


static func new_day(sim: Colony) -> void:
	if sim.needs_off or sim.settlers.is_empty() or sim.day() < B.ADVISERS_FROM or Story.is_opening(sim):
		return
	for kind: Kind in FIRST + Kind.values():
		if not _may_say(sim, kind):
			continue
		if BUILDS.has(kind) and sim.ship.keeps_waiting(BUILDS[kind]) and not TOLD_ANYWAY.has(kind):
			continue
		if sim.picks_work and BUILDS.has(kind) and BUILDS[kind] not in BROUGHT_UP and not (kind == Kind.THEFT and sim.ship.is_real):
			continue
		if not is_so(sim, kind):
			continue
		# If London has asked for it, the player knows of it already. A thief is news all the same.
		if BUILDS.has(kind) and kind not in [Kind.THEFT, Kind.DEAD] and Research.is_suggested(sim, BUILDS[kind]):
			continue
		var given := {"kind": kind, "day": sim.day(), "had_store": int(has(sim, Defs.STOREHOUSE)), "sick_of": Health.main_cause(sim)}
		if kind == Kind.WATER and not sim.picks_work and not WaterHouse.knows_a_spring(sim) and WaterHouse.spring_to_find(sim) != Colony.NOWHERE:
			given["goal"] = Expedition.Goal.SPRING
		if BUILDS.has(kind) and not sim.ship.keeps_waiting(BUILDS[kind]):
			given["building"] = BUILDS[kind]
			_show_how(sim, BUILDS[kind])
		elif kind == Kind.ENGINEER:
			given["building"] = _to_study(sim)
		sim.warnings.append(given)
		return


## Whether anyone has said this yet.
static func was_said(sim: Colony, kind: Kind) -> bool:
	return sim.warnings.any(func(given: Dictionary) -> bool: return given["kind"] == kind)


## Says one of them now, perhaps of something to build.
static func say(sim: Colony, kind: Kind, building := "", goal := -1) -> void:
	var given := {"kind": kind, "day": sim.day(), "had_store": int(has(sim, Defs.STOREHOUSE)), "sick_of": Health.main_cause(sim)}
	if building != "":
		given["building"] = building
		_show_how(sim, building)
	if goal >= 0:
		given["goal"] = goal
	sim.warnings.append(given)


## What takes no engineer at Jamestown can be built as soon as it is brought up.
static func _show_how(sim: Colony, building: String) -> void:
	if sim.ship.is_real and Research.UNAIDED.has(building):
		sim.studied[building] = int(Defs.DEFS[building]["study"])


## Whether this is the first summer at Jamestown, before any ship from England.
static func _is_first_summer(sim: Colony) -> bool:
	return sim.ship.is_real and sim.ship.landings.is_empty()


static func _may_say(sim: Colony, kind: Kind) -> bool:
	for i in range(sim.warnings.size() - 1, -1, -1):
		if sim.warnings[i]["kind"] == kind:
			if kind == Kind.WATER and not sim.warnings[i].has("building"):  # Now there is someone who can dig a well.
				return not sim.ship.keeps_waiting(Defs.WELL)
			return AGAIN.has(kind) and sim.day() - int(sim.warnings[i]["day"]) >= AGAIN[kind]
	return true


## Whether there is one of these, finished, or being built if `soon`.
static func has(sim: Colony, kind: String, soon := false) -> bool:
	return sim.buildings.any(func(each: Building) -> bool: return each.kind == kind and (each.done or soon))


static func is_coming(sim: Colony, kind: String) -> bool:
	return sim.buildings.any(func(each: Building) -> bool: return each.kind == kind and not each.done and not each.dismantling and not each.ruined)


## How many could sleep under a roof once all that is being built is up.
static func homes_soon(sim: Colony) -> int:
	return sim.buildings.reduce(func(total: int, each: Building) -> int: return total + (0 if each.dismantling else maxi(int(each.def()["homes"]), each.homes())), 0)


## The first thing that the engineer could be asked for, or "".
static func _to_study(sim: Colony) -> String:
	for kind in Research.KINDS:
		if Research.can_study(sim, kind):
			return kind
	return ""


## Whether there is cause to say it, as things are, and nothing has been done about it.
static func is_so(sim: Colony, kind: Kind) -> bool:
	match kind:
		Kind.HUNGRY:
			return Food.count_hungry(sim) * 100 >= sim.settlers.size() * B.WARN_HUNGRY
		Kind.LOW_FOOD:
			return Food.days_of_food(sim) < B.WARN_FOOD
		Kind.DEAD:
			return not Story.is_first_year(sim) and not sim.bodies.is_empty() and not has(sim, Defs.GRAVEYARD, true)
		Kind.SICK:
			return Health.count_ill(sim) >= B.WARN_SICK
		Kind.WATER:
			if has(sim, Defs.WELL, true) or sim.picks_work and not has(sim, Defs.STOREHOUSE):  # Nobody could build one yet.
				return false
			if was_said(sim, kind) and not sim.ship.keeps_waiting(Defs.WELL):  # They remember the summer.
				return true
			if has(sim, Defs.WATER_HOUSE):  # It does, but a well would save its people the walk.
				return not sim.ship.keeps_waiting(Defs.WELL)
			return Health.causes(sim).has(Settler.Cause.WATER) or Water.shore_water(sim) > B.Water.POOR and _drinks_from_the_shore(sim)
		Kind.ROT:
			return sim.barrels_gone_bad >= B.WARN_ROT and not is_coming(sim, Defs.STOREHOUSE)
		Kind.RATS:
			return sim.barrels_gnawed >= B.WARN_RATS
		Kind.NO_FIRE:
			return sim.day() >= B.WARN_NO_FIRE and not has(sim, Defs.COOK_FIRE, true) and not has(sim, Defs.KITCHEN, true)
		Kind.THEFT:
			return sim.thefts > sim.thieves_caught and not has(sim, Defs.WATCH_HOUSE, true)
		Kind.CATCH:  # In the first summer at Jamestown, it is the sturgeon that make anyone think of it.
			return not _is_first_summer(sim) and sim.catch_gone_bad >= B.WARN_ROT and not has(sim, Defs.SMOKEHOUSE, true)
		Kind.COLD_MEALS:  # Though there is a cook fire. A kitchen has to stand by a well.
			if sim.picks_work or not has(sim, Defs.COOK_FIRE) or not has(sim, Defs.WELL) or has(sim, Defs.KITCHEN, true):
				return false
			var cold := sim.settlers.filter(func(each: Settler) -> bool: return each.last_meal == Settler.Meal.COLD).size()
			return cold * 100 > sim.settlers.size() * B.WARN_COLD or sim.buildings.any(func(each: Building) -> bool: return Kitchens.lacks_wood(sim, each))
		Kind.SAIL:  # Before anyone can build a proper one.
			if has(sim, Defs.SAIL_CHURCH, true) or has(sim, Defs.CHAPEL, true) or not sim.picks_work and Research.is_heard_of(sim, Defs.CHAPEL):
				return false
			return Morale.average_morale(sim) < B.WARN_SPIRITS
		Kind.WORN:
			return Repairs.breaks_down(sim) and has(sim, Defs.BUNKHOUSE) and sim.buildings.any(func(each: Building) -> bool: return each.broken or each.wear >= Repairs.LOOKS_WORN)
		Kind.HUNT:  # Before the fish go, or sooner if there is little else.
			return sim.picks_work and (Calendar.is_in_season(sim.day(), HUNT_FROM, B.FISH_RETURN) or Food.days_of_food(sim) < HUNT_BELOW)
		Kind.MANY_SICK:
			return sim.picks_work and Health.count_ill(sim) * 100 >= Cards.STRICKEN * sim.settlers.size()
		Kind.GRIEF:
			return Health.deaths_lately(sim) >= B.WARN_DEATHS and not has(sim, Defs.CHAPEL, true)
		Kind.HOMES:
			var are_families := sim.settlers.any(func(each: Settler) -> bool: return each.is_woman)
			return not sim.picks_work and (are_families or Health.causes(sim).get(Settler.Cause.CAUGHT, 0) >= B.WARN_CAUGHT) and not has(sim, Defs.HOUSE, true)
		Kind.GLOOM:
			var total := 0
			for settler in sim.settlers:
				total += settler.morale
			return total < sim.settlers.size() * B.WARN_MORALE
		Kind.WINTER:
			var month: int = Calendar.date(sim.day())["month"]
			var is_near := month >= B.WARN_WINTER or month <= 2
			return is_near and homes_soon(sim) < sim.settlers.size() * 3 / 4
		Kind.FIREWOOD:
			return Winter.is_short(sim)
		Kind.FISH_LEAVE:  # At Jamestown, where there is little else to eat that winter.
			return sim.ship.is_real and Calendar.is_in_season(sim.day(), B.WARN_FISH_LEAVE, B.FISH_RETURN) and not has(sim, Defs.HUNTING_CAMP, true)
		Kind.SAILORS:
			return Sailors.keep_her(sim) and sim.ship.tools_had >= B.WARN_TOOLS
		Kind.NEWCOMERS:
			return Calendar.is_in_season(sim.day(), B.WARN_SUMMER, Vector2i(B.FIRST_SUMMER.x + 1, 1)) and Health.count_new(sim) >= B.WARN_NEW
		Kind.GLUT:
			return _is_first_summer(sim) and Fishing.season(sim) == Fishing.Season.RUN
		Kind.STURGEON:
			return not _is_first_summer(sim) and Fishing.season(sim) == Fishing.Season.RUN and Plenty.sturgeon(sim, sim.day()).size != Plenty.Size.FEW
		Kind.ENGINEER:
			return sim.studying == "" and not Research.has_begun(sim) and _to_study(sim) != ""
		Kind.BOARDS:
			return Clapboard.is_time(sim)
		Kind.LONDON:
			return sim.ending == Standing.Ending.PLAYING and sim.day() >= B.WARN_LONDON and Standing.would_be(sim) < B.WARNED_BELOW
	return false


## Whether the cooks can't get to a river that is better.
static func _drinks_from_the_shore(sim: Colony) -> bool:
	return not sim.buildings.any(func(each: Building) -> bool:
		if each.job() != Defs.Job.COOK:
			return false
		var source := Water.water_for(sim, each)
		return source.get("is_river", false) or source.get("well") != null
	)
