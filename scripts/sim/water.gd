extends RefCounted
## How good the water is at the shore, in the river and in the wells, and where people get
## it. As far up as the tide reaches, the river is as bad as the shore.

const B := preload("res://scripts/sim/balance.gd")
const Building := preload("res://scripts/sim/building.gd")
const Calendar := preload("res://scripts/sim/calendar.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Fittings := preload("res://scripts/sim/fittings.gd")
const Households := preload("res://scripts/sim/households.gd")
const Nuisance := preload("res://scripts/sim/nuisance.gd")
const Reach := preload("res://scripts/sim/reach.gd")
const Settler := preload("res://scripts/sim/settler.gd")
const Tasks := preload("res://scripts/sim/tasks.gd")
const WaterHouse := preload("res://scripts/sim/water_house.gd")
const WorldMap := preload("res://scripts/sim/world_map.gd")


## The month from 0 for January, to look things up by.
static func _month(sim: Colony) -> int:
	return int(Calendar.date(sim.day())["month"]) - 1


## How good the water is along the shore at this time of year.
static func shore_water(sim: Colony) -> B.Water:
	return _shore_on(sim, sim.day())


static func _shore_on(sim: Colony, day: int) -> B.Water:
	var date := Calendar.date(day)
	if sim.is_tidal and sim.picks_work and int(date["month"]) == 9 and int(date["day"]) >= B.TIDE_TURNS:
		return B.Water.SWEET
	return _by_month(sim)[int(date["month"]) - 1]


static func _by_month(sim: Colony) -> Array[B.Water]:
	if not sim.is_tidal:
		return B.SHORE_WATER
	return B.TIDAL_SUMMER if sim.picks_work else B.TIDAL_WATER


## What a meal's worth of water does to someone, towards falling sick. Where people choose their own work, it is the chance that it
## makes them sick, in 100,000.
static func harm(sim: Colony, water: int) -> int:
	if sim.picks_work:
		return B.TIDAL_MEALS[water] if sim.is_tidal else B.FOUL_MEALS[water]
	return B.TIDAL_HARMS[water] if sim.is_tidal else B.WATER_HARMS[water]


## Says so when the river turns fresh, and when the tide begins to win again.
static func tell_season(sim: Colony) -> void:
	if not sim.is_tidal or sim.day() == 0:
		return
	var is_fresh := shore_water(sim) == B.Water.SWEET
	if is_fresh != (_shore_on(sim, sim.day() - 1) == B.Water.SWEET):
		sim.tell({"kind": "river_fresh" if is_fresh else "river_salt"})


## Whether the shore will be worse next month (more than 0), better or the same.
static func shore_water_change(sim: Colony) -> int:
	return _by_month(sim)[(_month(sim) + 1) % 12] - shore_water(sim)


## The same in the river, above the tide.
static func river_water(sim: Colony) -> B.Water:
	return mini(B.RIVER_WATER[_month(sim)], shore_water(sim)) as B.Water


## How good the water is that someone standing here can reach, or that is here.
static func water_at(sim: Colony, cell: Vector2i) -> B.Water:
	if sim.map.hollows.has(cell):
		return B.Water.SWEET
	return river_water(sim) if _is_by_fresh(sim, cell) else shore_water(sim)


static func well_water(sim: Colony, well: Building) -> B.Water:
	if sim.picks_work:
		return Fittings.well_water(sim, well, _month(sim))
	return B.Water.SWEET if well.sweet else B.WELL_WATER[_month(sim)]


static func wells(sim: Colony) -> Array[Building]:
	return sim.buildings.filter(func(each: Building) -> bool: return each.done and each.kind == Defs.WELL)


## For a place that isn't built yet, the wells that are being dug count too.
static func _wells_with(sim: Colony, planned: Building, place: Building) -> Array[Building]:
	var all := wells(sim)
	if not place.done:
		all = sim.buildings.filter(func(each: Building) -> bool: return each.kind == Defs.WELL and not each.dismantling)
	if planned != null and planned.kind == Defs.WELL and not all.has(planned):
		all.append(planned)
	return all


## The water houses close enough to a place that have some left. One that is only planned is as good as full.
static func _houses_by(sim: Colony, planned: Building, place: Building) -> Array[Building]:
	var all := sim.buildings.filter(func(each: Building) -> bool:
		return each.done and each != planned and WaterHouse.is_one(each) and WaterHouse.reaches(each.rect(), place) and WaterHouse.left(sim, each) > 0
	)
	if WaterHouse.is_one(planned) and WaterHouse.reaches(planned.rect(), place):
		all.append(planned)
	return all


## The cook fires, kitchens and houses that get their water from a well or a water house, or would if it were
## there. Those who carry theirs aren't among them, as they do so from any well.
static func served_by(sim: Colony, well: Building) -> Array[Building]:
	return sim.buildings.filter(func(each: Building) -> bool:
		if not each.done:
			return false
		if each.job() == Defs.Job.COOK:
			return water_for(sim, each, well).get("well") == well
		return each.kind == Defs.HOUSE and drunk_at(sim, each, well)["well"] == well
	)


## Whether cooks somewhere would come to a well here, where people choose their own work.
static func reaches(sim: Colony, well: Rect2i, kitchen: Building) -> bool:
	return Reach.touches(well, B.WELL_SERVES, kitchen.rect(), sim.map)


## The cooking places that a well here reaches, whether or not they need it.
static func in_reach(sim: Colony, well: Rect2i) -> Array[Building]:
	return sim.buildings.filter(func(each: Building) -> bool:
		return each.job() == Defs.Job.COOK and not each.dismantling and not each.is_ruin() and reaches(sim, well, each)
	)


## Whether the people who eat at a place bring their water with them, in bottles and casks,
## from the best well there is, however far off.
static func carries_water(place: Building) -> bool:
	return place.kind == Defs.OUTPOST


## Where a kitchen's water comes from now: the "well" or water house, or null for the shore or the river,
## with its "cell", how "far" that is, how good the "water" is, and whether it "is_river".
## The worse the closest water is, the further cooks will go for better. `planned` is a well
## to count as if it were there.
static func water_for(sim: Colony, kitchen: Building, planned: Building = null) -> Dictionary:
	var best := {}
	var best_score := INF
	for is_river: bool in [false, true]:
		var bank := bank_by(sim, kitchen, is_river)
		if bank == Colony.NOWHERE:
			continue
		var water := river_water(sim) if is_river else shore_water(sim)
		var far := WorldMap.distance(kitchen.cell, bank)
		if is_river and far > B.RIVER_REACH:
			continue
		if far + B.WATER_MINDED[water] < best_score:
			best = {"well": null, "cell": bank, "water": water, "far": far, "is_river": is_river}
			best_score = far + B.WATER_MINDED[water]
	for well in _wells_with(sim, planned, kitchen):
		if sim.picks_work and not reaches(sim, well.rect(), kitchen):
			continue
		var far := minf(WorldMap.distance(kitchen.cell, well.cell), Reach.by_road(sim.map, well.rect(), kitchen.rect()))
		var score := far + B.WATER_MINDED[well_water(sim, well)]
		if score <= best_score:
			best = {"well": well, "cell": well.cell, "water": well_water(sim, well), "far": far, "is_river": false}
			best_score = score
	for house in _houses_by(sim, planned, kitchen):
		var far := WorldMap.distance(kitchen.cell, house.cell)
		var score := far + B.WATER_MINDED[WaterHouse.quality(house)]
		if score <= best_score:
			best = {"well": house, "cell": house.cell, "water": WaterHouse.quality(house), "far": far, "is_river": false}
			best_score = score
	return best


## What people drink at home, or with cold food.
static func water_near(sim: Colony, store: Building) -> B.Water:
	return drunk_at(sim, store)["water"]


## Where the people who cook or live at a place get their water, as from
## water_for() or drunk_at(). Empty if nobody does.
static func used_at(sim: Colony, place: Building) -> Dictionary:
	if not place.done:
		return {}
	if place.job() == Defs.Job.COOK and not sim.workers_at(place.id).is_empty():
		return water_for(sim, place)
	if place.kind == Defs.HOUSE and not sim.residents_of(place.id).is_empty():
		return drunk_at(sim, place)
	return {}


## Whether people at a place drink from the shore, for want of a well or a river near it.
static func serves_from_the_shore(sim: Colony, place: Building) -> bool:
	var source := used_at(sim, place)
	return not source.is_empty() and source["well"] == null and not source["is_river"]


## Whether people at a place drink water that is foul now.
static func is_foul_at(sim: Colony, place: Building) -> bool:
	if place.kind == Defs.HOUSE and (place.food() == 0 or Households.eating_at(sim, place) == 0):
		return false
	return int(used_at(sim, place).get("water", B.Water.SWEET)) >= B.Water.FOUL


## Whether that is something the player could mend. Where people choose their own work a well is the best that they can do, and
## most are foul in high summer: only a well that is spoiled is worth another.
static func needs_a_well(sim: Colony, place: Building) -> bool:
	if not is_foul_at(sim, place):
		return false
	var well: Building = used_at(sim, place)["well"]
	return not sim.picks_work or well == null or Fittings.has_gone_bad(sim, well) or Nuisance.in_well(sim, well) != Nuisance.Kind.NONE


## Where that comes from: the "well" or null, whether it "is_river", and how good the "water"
## is now. It is from a well or the river if either is close by, or the shore. Some carry it
## from a well further off. `planned` is as in water_for().
static func drunk_at(sim: Colony, store: Building, planned: Building = null) -> Dictionary:
	var best := {"well": null, "is_river": false, "water": shore_water(sim)}
	var bank := bank_by(sim, store, true)
	if bank != Colony.NOWHERE and WorldMap.distance(store.cell, bank) <= B.WELL_REACH:
		best = {"well": null, "is_river": true, "water": river_water(sim)}
	for well in _wells_with(sim, planned, store):
		if carries_water(store) or WorldMap.distance(store.cell, well.cell) <= B.WELL_REACH:
			var water := well_water(sim, well)
			if water < best["water"] or (water == best["water"] and not best["is_river"] and (best["well"] == null or well.sweet)):
				best = {"well": well, "is_river": false, "water": water}
	for house in _houses_by(sim, planned, store):
		if WaterHouse.quality(house) < best["water"]:
			best = {"well": house, "is_river": false, "water": WaterHouse.quality(house)}
	return best


## The closest place to a building where someone can fill a bucket from the shore, or from
## the river above the tide. The land doesn't change, so it only has to be worked out again
## if it is built on.
static func bank_by(sim: Colony, building: Building, is_river: bool) -> Vector2i:
	var key := Vector3i(building.cell.x, building.cell.y, int(is_river))
	var known: Vector2i = sim.banks.get(key, Colony.NOWHERE)
	var from := Tasks.gathering_cell(sim)
	if known != Colony.NOWHERE and sim.map.reachable(from, known):
		return known
	if sim.banks.has(key) and known == Colony.NOWHERE:
		return known  # There is none.
	var best := Colony.NOWHERE
	var best_gap := INF
	for water: Vector2i in sim.map.river if is_river else WorldMap.cells_in(WorldMap.WHOLE):
		if WorldMap.distance(building.cell, water) >= best_gap + 2.0 or not sim.map.is_water(water):
			continue
		if sim.map.river.get(water, false) != is_river:
			continue
		for step in WorldMap.ORTHOGONAL:
			var cell := water + step
			var gap := WorldMap.distance(building.cell, cell)
			if gap < best_gap and sim.map.is_walkable(cell) and sim.map.reachable(from, cell):
				best = cell
				best_gap = gap
	sim.banks[key] = best
	return best


## Whether a cell is, or is beside, water that is fresh.
static func _is_by_fresh(sim: Colony, cell: Vector2i) -> bool:
	return sim.map.river.get(cell, false) or WorldMap.ORTHOGONAL.any(func(step: Vector2i) -> bool:
		return sim.map.river.get(cell + step, false)
	)
