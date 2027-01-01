extends RefCounted
## What buildings ask of the player: the sign that hangs over each on the map, and why it does, for its window. Both come from
## here, so that they always agree. A new sign over a building goes here, with its reason.

const B := preload("res://scripts/sim/balance.gd")
const Building := preload("res://scripts/sim/building.gd")
const Burial := preload("res://scripts/sim/burial.gd")
const Choosing := preload("res://scripts/sim/choosing.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Crews := preload("res://scripts/sim/crews.gd")
const Crops := preload("res://scripts/sim/crops.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Discipline := preload("res://scripts/sim/discipline.gd")
const Fittings := preload("res://scripts/sim/fittings.gd")
const Food := preload("res://scripts/sim/food.gd")
const Hauling := preload("res://scripts/sim/hauling.gd")
const Health := preload("res://scripts/sim/health.gd")
const Kitchens := preload("res://scripts/sim/kitchens.gd")
const Needs := preload("res://scripts/sim/needs.gd")
const Nuisance := preload("res://scripts/sim/nuisance.gd")
const Repairs := preload("res://scripts/sim/repairs.gd")
const Settler := preload("res://scripts/sim/settler.gd")
const Signs := preload("res://scripts/view/map/signs.gd")
const Staff := preload("res://scripts/sim/staff.gd")
const UpgradeStrip := preload("res://scripts/view/upgrade_strip.gd")
const Water := preload("res://scripts/sim/water.gd")
const Widgets := preload("res://scripts/view/widgets.gd")
const Winter := preload("res://scripts/sim/winter.gd")
const Woodcutting := preload("res://scripts/sim/woodcutting.gd")

## What each sign is called on the map. One that is broken shows that too, unless it has one of BUSY.
const NAMES := {
	Signs.Kind.NEEDS_PEOPLE: "people", Signs.Kind.NEEDS_TREES: "trees", Signs.Kind.NEEDS_STORE: "store", Signs.Kind.GRAVES_FULL: "graves",
	Signs.Kind.NOT_NEEDED: "redundant", Signs.Kind.NEEDS_WOOD: "wood", Signs.Kind.NEEDS_SEED: "sow", Signs.Kind.TOO_MUCH: "much",
	Signs.Kind.NEEDS_WELL: "well", Signs.Kind.NEEDS_MENDING: "mend",
	Signs.Kind.SICK_WATER: "ill_water", Signs.Kind.SICK_AIR: "ill_air", Signs.Kind.SICK_COLD: "ill_cold", Signs.Kind.SICK_CAUGHT: "ill_caught",
	Signs.Kind.NO_SICK_BED: "no_sick_bed", Signs.Kind.NO_MEALS: "no_meals", Signs.Kind.OVERRUN: "overrun", Signs.Kind.FOUL_WELL: "foul_well", Signs.Kind.POOR_WATER: "poor_water", Signs.Kind.UPGRADE: "upgrade",
}
const MANY_HUNGRY := 3  ## So many who wait at a cook fire for a meal that isn't ready.
const MANY_SICK := 3  ## So many who fell sick at one place, of one thing, before a sign says so. The map has all of them when asked.
const BUSY: Array[Signs.Kind] = [Signs.Kind.NEEDS_PEOPLE, Signs.Kind.NEEDS_TREES, Signs.Kind.NEEDS_WOOD, Signs.Kind.NEEDS_WELL, Signs.Kind.FOUL_WELL, Signs.Kind.NOT_NEEDED]
const _WATERS: Array[String] = ["sweet", "poor", "foul", "foul"]  ## By B.Water.
const SICKENED := {
	Health.Group.WATER: "from the %s water. A well with good water would stop it",
	Health.Group.AIR: "from bad air. Marsh, hogs and the unburied dead all foul it",
	Health.Group.COLD: "from the cold. They need a roof and a fire",
	Health.Group.CAUGHT: "from others they were with. A sick tent takes them in, so that fewer catch it",
}


## Every sign there should be, as its kind, the building and a number to go with it, or 0. Those `watered` have a sign of their own while a well is placed.
static func all(sim: Colony, watered: Array[int]) -> Array[Array]:
	var asked: Array[Array] = []
	var known := _known(sim)
	for building in sim.buildings:
		for kind in _of(sim, building, known):
			if kind != Signs.Kind.NEEDS_WELL or not watered.has(building.id):
				asked.append([kind, building, known["bedless"] if kind == Signs.Kind.NO_SICK_BED else known["waiting"][building.id] if kind == Signs.Kind.NO_MEALS else _sick_there(sim, building, kind)])
		if sim.picks_work and UpgradeStrip.is_offered(sim, building):  # Its window has the arrow by what can be added.
			asked.append([Signs.Kind.UPGRADE, building, 0])
	return asked


## Those over one building.
static func of(sim: Colony, building: Building) -> Array[Signs.Kind]:
	return _of(sim, building, _known(sim))


## What is worked out for the whole colony at once.
static func _known(sim: Colony) -> Dictionary:
	return {"graves": Burial.needs_another(sim), "unsown": Crops.undecided(sim), "wasteful": Food.most_wasteful(sim), "neglected": Repairs.neglected(sim), "bedless": Needs.without_a_bed(sim) if sim.picks_work else 0, "waiting": Kitchens.waiting(sim) if sim.picks_work else {}, "foul": foul_wells(sim)}


## The wells whose water is foul now, each with the places that use it. Only where people choose their own work.
static func foul_wells(sim: Colony) -> Dictionary[int, Array]:
	return sim.once(&"foul wells", func() -> Dictionary[int, Array]:
		var found: Dictionary[int, Array] = {}
		if sim.picks_work:
			for place in sim.buildings:
				var source := Water.used_at(sim, place) if place.job() == Defs.Job.COOK else {}
				if source.get("well") != null and source["water"] >= B.Water.FOUL:
					found.get_or_add(source["well"].id, []).append(place)
		return found
	)


static func _of(sim: Colony, building: Building, known: Dictionary) -> Array[Signs.Kind]:
	var found: Array[Signs.Kind] = []
	if Crews.needs_people(sim, building):
		found.append(Signs.Kind.NEEDS_PEOPLE)
	elif Woodcutting.needs_trees(sim, building):
		found.append(Signs.Kind.NEEDS_TREES)
	elif building.kind == Defs.LANDING and Hauling.is_left_out(sim):
		found.append(Signs.Kind.NEEDS_STORE)
	elif known["graves"] and Burial.is_full(building):
		found.append(Signs.Kind.GRAVES_FULL)
	elif Kitchens.is_redundant(sim, building):
		found.append(Signs.Kind.NOT_NEEDED)
	elif Winter.needs_wood(sim, building):
		found.append(Signs.Kind.NEEDS_WOOD)
	elif known["unsown"].has(building):
		found.append(Signs.Kind.NEEDS_SEED)
	elif building == known["wasteful"]:
		found.append(Signs.Kind.TOO_MUCH)
	elif known["foul"].has(building.id):
		found.append(Signs.Kind.FOUL_WELL)
	elif Water.needs_a_well(sim, building) and not _drinks_from_a_well(sim, building):
		found.append(Signs.Kind.NEEDS_WELL)
	if known["neglected"].has(building) and (found.is_empty() or found[0] not in BUSY):
		found.append(Signs.Kind.NEEDS_MENDING)
	if known["waiting"].get(building.id, 0) >= MANY_HUNGRY:
		found.append(Signs.Kind.NO_MEALS)
	if Staff.is_overrun(sim, building):
		found.append(Signs.Kind.OVERRUN)
	if known["bedless"] >= MANY_SICK and building.kind in Defs.WARDS and Needs.open_wards(sim)[0] == building:  # Over one is enough.
		found.append(Signs.Kind.NO_SICK_BED)
	for group: Health.Group in Signs.SICKENS:
		var kind: Signs.Kind = Signs.SICKENS[group]
		if _sick_there(sim, building, kind) >= MANY_SICK and (kind != Signs.Kind.SICK_WATER or not found.has(Signs.Kind.NEEDS_WELL) and still_sickens(sim, building)):  # One drop is enough.
			found.append(Signs.Kind.POOR_WATER if kind == Signs.Kind.SICK_WATER and _drunk_at(sim, building) < B.Water.FOUL else kind)
	return found


## Whether the sign for foul water belongs over a well, and not over the place where they drink it.
static func _drinks_from_a_well(sim: Colony, building: Building) -> bool:
	return sim.picks_work and Water.used_at(sim, building).get("well") != null


## Whether the water that people drink at a place still does them harm, and the player could do something about it. The sick stay so
## for weeks after that is put right. Those who eat cold food from a store drink from the shore by it, and hot meals end that.
static func still_sickens(sim: Colony, building: Building) -> bool:
	if building.job() == Defs.Job.COOK:
		var source := Water.used_at(sim, building)
		return not source.is_empty() and source["well"] == null and Water.harm(sim, source["water"]) > 0
	return sim.settlers.filter(func(each: Settler) -> bool:
		return each.last_meal == Settler.Meal.COLD and each.taint_from[Settler.Cause.WATER] == building.id
	).size() >= MANY_SICK


## How good the water is that people drink at a place now. By a store they drink from the shore, or whatever is near.
static func _drunk_at(sim: Colony, building: Building) -> int:
	return (Water.used_at(sim, building) if building.job() == Defs.Job.COOK else Water.drunk_at(sim, building)).get("water", Water.shore_water(sim))  # With no cooks nobody fetches any.


## How many are sick from water that they drank at a place, or from a well, before it turned good. Foul water does its harm for weeks.
static func drank_before(sim: Colony, building: Building) -> int:
	var is_well := building.kind == Defs.WELL
	if not sim.picks_work or not building.done or not is_well and building.job() != Defs.Job.COOK:
		return 0
	if is_well and Water.well_water(sim, building) >= B.Water.FOUL or not is_well and Water.harm(sim, Water.water_for(sim, building).get("water", B.Water.FOUL)) > 0:
		return 0
	return _ill_from_water(sim, Water.served_by(sim, building) if is_well else [building] as Array[Building])


static func _ill_from_water(sim: Colony, places: Array) -> int:
	var count := 0
	for source in Health.sources(sim):
		if source["group"] == Health.Group.WATER and places.any(func(each: Building) -> bool: return each.id == source["place"]):
			count += int(source["count"])
	return count


## How many who are sick now fell sick at a place of what a sign stands for. Over a foul well, all those who drank from it, if many.
static func _sick_there(sim: Colony, building: Building, kind: Signs.Kind) -> int:
	if kind == Signs.Kind.POOR_WATER:
		kind = Signs.Kind.SICK_WATER
	if kind == Signs.Kind.FOUL_WELL:
		var ill := _ill_from_water(sim, foul_wells(sim).get(building.id, []))
		return ill if ill >= MANY_SICK else 0
	if not sim.picks_work or kind not in Signs.SICKENS.values():
		return 0
	var count := 0
	for source in Health.sources(sim):
		if source["place"] == building.id and Signs.SICKENS[source["group"]] == kind:
			count += int(source["count"])
	return count


## Everything to say of one building, as a "sign" and a "text".
static func notes(sim: Colony, building: Building) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for kind in of(sim, building):
		found.append({"sign": kind, "text": why(sim, building, kind)})
	return found


## What is wrong, and what the player could do about it.
static func why(sim: Colony, building: Building, kind: Signs.Kind) -> String:
	match kind:
		Signs.Kind.NEEDS_PEOPLE:
			return _why_nobody(sim, building)
		Signs.Kind.NEEDS_TREES:
			return "No trees left in reach. Take this camp down, and build one closer to the woods"
		Signs.Kind.NEEDS_STORE:
			if Hauling.needs_a_storehouse(sim):
				return "Food lies in the open here and spoils fast, and every storehouse is full. Build another"
			return "Food lies in the open here and spoils fast. Nobody is free yet to carry it to a storehouse"
		Signs.Kind.GRAVES_FULL:
			return "Every grave is taken, and the dead lie about. Build another graveyard"
		Signs.Kind.NOT_NEEDED:
			return "The kitchen feeds everyone near here. Take this fire down, as it only burns wood"
		Signs.Kind.NEEDS_WOOD:
			return "No firewood, so people here are cold and fall sick. There is no lumber to spare for it"
		Signs.Kind.NEEDS_SEED:
			return "Nothing is planted. Choose the seeds under Settings"
		Signs.Kind.TOO_MUCH:
			return "More fish and meat comes in than the cooks can use, and it goes bad. Have fewer people here, or build a smokehouse"
		Signs.Kind.NEEDS_WELL:
			return _why_foul(sim, building)
		Signs.Kind.NEEDS_MENDING:
			if building.is_ruin():
				return ("It burned. Rebuild it, or take it down" if building.by_fire else "It has fallen in. Rebuild it, or take it down")
			if not Repairs.breaks_down(sim):
				return "Raiders burned it. Rebuild it"
			return "Broken down, and there is no carpenter to fix it. A workshop has those"
		Signs.Kind.NO_MEALS:
			var cooks := sim.workers_at(building.id)
			var sick := cooks.filter(func(id: int) -> bool: return sim.settler_by_id(id).sick > 0).size()
			return "Can't keep up. %d hungry people are waiting for a meal%s. Build another cook fire near a well" % [
				Kitchens.waiting(sim).get(building.id, 0), "" if sick == 0 else ", and %d of its %d cooks %s sick" % [sick, cooks.size(), "is" if sick == 1 else "are"]
			]
		Signs.Kind.OVERRUN when building.kind == Defs.WATCH_HOUSE:
			return "Too much to watch. %d stores and public houses are more than they can get round. Build another watch house" % Staff.served(sim, building).size()
		Signs.Kind.OVERRUN:
			return "Too much to do. Inspections are due faster than its carpenters can make them. Build another workshop, or inspect less often"
		Signs.Kind.NO_SICK_BED:
			return Widgets.bedless(Needs.without_a_bed(sim))
		Signs.Kind.FOUL_WELL:
			var ill := _sick_there(sim, building, kind)
			return _why_foul(sim, building) if ill == 0 else "%s fell sick from it. %s" % [Widgets.sentence(Widgets.people(ill)), _why_foul(sim, building)]
		Signs.Kind.SICK_WATER, Signs.Kind.POOR_WATER when building.job() != Defs.Job.COOK:
			var cooks := sim.buildings.any(func(each: Building) -> bool: return each.done and each.job() == Defs.Job.COOK)
			return "%s fell sick here. They ate cold food, and drank %s water with it. Hot meals would stop it: build %s cook fire, near a well" % [Widgets.sentence(Widgets.people(_sick_there(sim, building, kind))), _WATERS[_drunk_at(sim, building)], "another" if cooks else "a"]
		Signs.Kind.SICK_WATER, Signs.Kind.POOR_WATER:
			return "%s fell sick here %s" % [Widgets.sentence(Widgets.people(_sick_there(sim, building, kind))), SICKENED[Health.Group.WATER] % _WATERS[_drunk_at(sim, building)]]
		_ when kind in Signs.SICKENS.values():
			return "%s fell sick here %s" % [Widgets.sentence(Widgets.people(_sick_there(sim, building, kind))), SICKENED[Signs.SICKENS.find_key(kind)]]
	return ""


static func _why_nobody(sim: Colony, building: Building) -> String:
	if not sim.picks_work:
		return "It needs more people" if not sim.workers_at(building.id).is_empty() else "Nobody works here"
	var nobody := "Nobody has come to %s" % ("take it down" if building.dismantling else "work here" if building.done else "build it")
	match Choosing.held(sim, building):
		Choosing.Held.FAR:
			return "%s, as it is too remote. Build somewhere to eat, sleep or pray near it" % nobody
		Choosing.Held.OFF:
			return "%s. Those with no work are resting after a shift" % nobody
	return "%s. Everyone is busy elsewhere. Close another place, or have fewer work there" % nobody


static func _why_foul(sim: Colony, building: Building) -> String:
	var well: Building = building if building.kind == Defs.WELL else Water.used_at(sim, building).get("well")
	if well == null:
		return "People here drink foul water, and fall sick from it. Dig a well nearby"
	if well == building:
		var by := Nuisance.in_well(sim, well)
		if by != Nuisance.Kind.NONE:
			return "The water is foul, as it is too close to the %s. Dig one farther from there" % Widgets.FOULS[by]
		if Fittings.has_gone_bad(sim, well):
			return "The water has gone bad for good. Dig another"
		return "The water is foul until September. %s" % ("Line it with stone to stop that" if Fittings.may_fit(sim, well) else "A well in a green hollow stays better")
	var fouled := Nuisance.in_well(sim, well)
	if fouled != Nuisance.Kind.NONE:
		return "The well they use here is foul, as it is too close to the %s. Dig one farther from there" % Widgets.FOULS[fouled]
	return "The well they use here has gone bad. Dig another nearby"
