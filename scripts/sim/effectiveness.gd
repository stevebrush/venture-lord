extends RefCounted
## How well a building works, and what holds it back, the worst first. Nothing here is a
## score to be brought to 100: some of it comes with the place, and may be worth it.

const Repairs := preload("res://scripts/sim/repairs.gd")
const Ambush := preload("res://scripts/sim/ambush.gd")
const B := preload("res://scripts/sim/balance.gd")
const Building := preload("res://scripts/sim/building.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Coopering := preload("res://scripts/sim/coopering.gd")
const Crews := preload("res://scripts/sim/crews.gd")
const Crops := preload("res://scripts/sim/crops.gd")
const Crop := preload("res://scripts/sim/crop.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Fire := preload("res://scripts/sim/fire.gd")
const Farming := preload("res://scripts/sim/farming.gd")
const Fishing := preload("res://scripts/sim/fishing.gd")
const Hunting := preload("res://scripts/sim/hunting.gd")
const Households := preload("res://scripts/sim/households.gd")
const Reach := preload("res://scripts/sim/reach.gd")
const Kitchens := preload("res://scripts/sim/kitchens.gd")
const Morale := preload("res://scripts/sim/morale.gd")
const Nuisance := preload("res://scripts/sim/nuisance.gd")
const Rats := preload("res://scripts/sim/rats.gd")
const Settler := preload("res://scripts/sim/settler.gd")
const Smoking := preload("res://scripts/sim/smoking.gd")
const Water := preload("res://scripts/sim/water.gd")
const WaterHouse := preload("res://scripts/sim/water_house.gd")
const Winter := preload("res://scripts/sim/winter.gd")
const Woodcutting := preload("res://scripts/sim/woodcutting.gd")
const WorldMap := preload("res://scripts/sim/world_map.gd")

enum Verdict { NONE, WELL, BETTER, STRUGGLING }
enum Why {
	SHORT, NO_TOOLS, SICK, GLOOMY, NO_SKILL,  # Who works there.
	FAR_FOOD, FAR_WATER, FAR_WOOD, FOUL_WATER, ATE_FAR, ATE_COLD, NOT_ENOUGH, NOT_NEEDED, ONLY_NEAR,  # Cooking.
	FAR_TREES, NO_TREES_NEAR,  # Lumber camps.
	SOIL, WEEDS, DROUGHT, FROST,  # Fields.
	MARSH, SICK_BEDS, RATS, NO_HEARTH,  # Bunkhouses and houses.
	FAR_STORE,  # Smokehouses.
	FELLED, BUILT_NEAR, THINNED, SHARED,  # Hunting.
	FISHED_DOWN,  # Fishing.
	NO_STORES,  # Cooperages.
	FAR_MEALS,  # Hunting and fishing.
	NO_WATER, NO_COOKS, TOO_LITTLE, DRY, UNGUARDED,  # Water houses.
	GUARDS_NOTHING,  # Watchtowers.
	THATCH,  # Roofs close together.
	HOGS_NEAR, SMOKE_NEAR, SICK_NEAR,  # What stands too close. See nuisance.gd.
	WORN_OUT,  # The soil of a farm.
	FALLING_BEHIND,  # Whatever wears out, and workshops. See repairs.gd.
}

const KINDS: Array[String] = [Defs.COOK_FIRE, Defs.KITCHEN, Defs.LUMBER_CAMP, Defs.FIELD, Defs.FARM, Defs.BUNKHOUSE, Defs.HUT, Defs.HOUSE, Defs.SMOKEHOUSE, Defs.HUNTING_CAMP, Defs.FISHING_STAGE, Defs.COOPERAGE, Defs.WATER_HOUSE, Defs.WORKSHOP]
const MOST := 3  ## Reasons given at once.
const TELLS := 10  ## Percent it has to cost, to be worth a word.
const STRUGGLES := 40  ## Percent from which it is more than that it could be better.
const CLOSE := 5.0  ## Cells. As near as anything can be expected to be.
const DAYS_TO_JUDGE_RAIN := 12
const TREES_NEAR := 8  ## Cells round a lumber camp.
const FEW_NEAR := 10  ## Trees within that.
const FAR_MEALS_COST := 15  ## Percent of the day that hunters lose to walking, about, as measured. It was 40 before they took food along.
const DRY_COST := 40  ## A water house with nothing in it, though enough people carry to it.
const UNGUARDED_COST := 35  ## Percent, with none of the way guarded: enough to be told, and no more.
const BEHIND := 6  ## Barrels to spare, from which a smokehouse isn't keeping up.


## The "verdict", and the "reasons" for it: each with "why", what it "cost"s in percent,
## and the numbers that go with it.
static func of(sim: Colony, building: Building) -> Dictionary:
	var reasons: Array[Dictionary] = []
	var verdict := Verdict.WELL
	if not building.done or building.broken or building.upgrading or building.kind not in KINDS:
		return {"verdict": Verdict.NONE, "reasons": reasons}
	var is_empty := sim.workers_at(building.id).is_empty()
	match building.kind:
		Defs.COOK_FIRE, Defs.KITCHEN:
			if is_empty or Kitchens.is_redundant(sim, building):
				verdict = Verdict.NONE
				if Kitchens.is_redundant(sim, building):
					reasons.append({"why": Why.NOT_NEEDED, "cost": 0})
				elif Kitchens.has_cooks_near(sim, building) and Kitchens.only_near(sim, building) > 0:
					reasons.append({"why": Why.ONLY_NEAR, "cost": 0, "count": Kitchens.only_near(sim, building)})
			else:
				reasons = _cooking(sim, building)
				if Kitchens.lacks_wood(sim, building) or Kitchens.lacks_food(sim, building):
					verdict = Verdict.STRUGGLING
		Defs.LUMBER_CAMP:
			if is_empty:
				verdict = Verdict.NONE
			elif Woodcutting.needs_trees(sim, building):
				verdict = Verdict.STRUGGLING
			else:
				reasons = _felling(sim, building)
		Defs.FIELD, Defs.FARM:
			reasons = _farming(sim, building)
		Defs.BUNKHOUSE, Defs.HUT, Defs.HOUSE:
			reasons = _housing(sim, building)
		Defs.SMOKEHOUSE:
			if is_empty or Smoking.has_nothing(sim, building):
				verdict = Verdict.NONE
			elif Smoking.lacks_wood(sim, building):
				verdict = Verdict.STRUGGLING
			else:
				reasons = _smoking(sim, building)
		Defs.HUNTING_CAMP:
			if building.spent or is_empty:
				verdict = Verdict.NONE
			else:
				reasons = _hunting(sim, building)
		Defs.FISHING_STAGE:
			if building.spent or is_empty:
				verdict = Verdict.NONE
			else:
				reasons = _fishing(sim, building)
		Defs.COOPERAGE:
			if is_empty:
				verdict = Verdict.NONE
			else:
				_add_stores(reasons, sim, building)
		Defs.WATER_HOUSE:
			if is_empty:
				verdict = Verdict.NONE
			else:
				_add_carrying(reasons, sim, building)
		Defs.WORKSHOP:
			if is_empty:
				verdict = Verdict.NONE
			elif Repairs.lacks_wood(sim, building):
				verdict = Verdict.STRUGGLING
			else:
				_add_mending(reasons, sim, building)
	var worst: int = reasons.reduce(func(most: int, each: Dictionary) -> int: return maxi(most, each["cost"]), 0)
	reasons.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if (a["why"] == Why.NOT_ENOUGH) != (b["why"] == Why.NOT_ENOUGH):
			return b["why"] == Why.NOT_ENOUGH  # Building another comes after what can be done here.
		return a["cost"] > b["cost"] or (a["cost"] == b["cost"] and a["why"] < b["why"])
	)
	if verdict == Verdict.WELL and not reasons.is_empty():
		verdict = Verdict.STRUGGLING if worst >= STRUGGLES else Verdict.BETTER
	return {"verdict": verdict, "reasons": reasons.slice(0, MOST)}


## What would hold a building back here, however many people it had. For one that is being
## placed, or built.
static func of_spot(sim: Colony, plan: Building) -> Array[Dictionary]:
	var reasons: Array[Dictionary] = []
	match plan.kind:
		Defs.COOK_FIRE, Defs.KITCHEN:
			_add_ground(reasons, sim, plan)
			_add_distances(reasons, plan, spot_workings(sim, plan))
			_add_water(reasons, sim, plan)
		Defs.LUMBER_CAMP:
			var count := trees_near(sim, plan)
			if count < FEW_NEAR:
				reasons.append({"why": Why.NO_TREES_NEAR, "cost": 50, "count": count})
		Defs.FIELD, Defs.FARM:
			_add_soil(reasons, plan)
		Defs.BUNKHOUSE, Defs.HUT, Defs.HOUSE:
			_add_ground(reasons, sim, plan)
			_add_rats(reasons, sim, plan)
			if plan.kind == Defs.HOUSE and not Households.has_cooks_near(sim, Kitchens.middle(plan.rect())):
				_add_home_water(reasons, sim, plan)
		Defs.SMOKEHOUSE:
			var workings := Smoking.workings(sim, plan)
			workings["hands"] = float(plan.workers_full())
			_add_walks(reasons, workings)
		Defs.HUNTING_CAMP:
			_add_meals(reasons, sim, plan)
			_add_woods(reasons, sim, plan)
		Defs.FISHING_STAGE:
			_add_meals(reasons, sim, plan)
		Defs.COOPERAGE:
			_add_stores(reasons, sim, plan)
		Defs.WATER_HOUSE:
			_add_carrying(reasons, sim, plan)
		Defs.WATCHTOWER:
			var open := _ways_in_the_open(sim)
			if not open.is_empty() and Ambush.open_part(sim, open, plan).size() == open.size():
				reasons.append({"why": Why.GUARDS_NOTHING, "cost": 30})
	if sim.ship.is_real and sim.fires == 0 and plan.def()["covered"]:  # Any townsman would think of it.
		var roofs := Fire.near(sim, plan.rect(), B.FIRE_BLOWN).size()
		if roofs > 0:
			reasons.append({"why": Why.THATCH, "cost": 5, "count": roofs})
	return reasons


## What Kitchens.could_feed() goes by, for a place with all its cooks, well and willing.
static func spot_workings(sim: Colony, plan: Building) -> Dictionary:
	var workings := Kitchens.workings(sim, plan)
	workings["cooks"] = float(plan.workers_full())
	return workings


## Trees that anyone has seen close to a camp, and that no other camp has.
static func trees_near(sim: Colony, camp: Building) -> int:
	var walks := sim.map.walks(camp.rect(), B.CAMP_REACH)  # Not those across a creek.
	return Woodcutting.trees_for(sim, camp, camp.rect().grow(TREES_NEAR)).filter(func(cell: Vector2i) -> bool: return sim.map.is_explored(cell) and walks.get(cell, INF) <= TREES_NEAR * 2).size()


# --- Cooking ------------------------------------------------------------------


static func _cooking(sim: Colony, place: Building) -> Array[Dictionary]:
	var reasons: Array[Dictionary] = []
	var now := Kitchens.workings(sim, place)
	var people: int = maxi(1, now["people"])
	_add_ground(reasons, sim, place)
	var cold := Kitchens.ate_cold(sim, place)
	_add(reasons, Why.ATE_FAR, cold["far"] * 100 / people, {"count": cold["far"]})
	if not sim.picks_work:  # It is part of how good the meals are: see meals.gd.
		_add_water(reasons, sim, place)
	var total := 0
	for each in sim.buildings:
		if each.job() == Defs.Job.COOK:
			total += Kitchens.feeds(sim, each)
	# With enough for everyone, nothing is lost by a longer walk or a cook too few. The
	# number is only about right, so it has to be more than enough.
	if total * 100 >= people * (100 + TELLS):
		if place.cooked < B.MEAL:
			_add(reasons, Why.ATE_COLD, cold["near"] * 100 / people, {"count": cold["near"]})
		return reasons
	_add_crew(reasons, sim, place, func(cooks: float) -> int: return _with(place, now, "cooks", cooks))
	if not sim.picks_work:
		_add_distances(reasons, place, now)
	# Only if that couldn't be made up for here.
	var gains: int = reasons.reduce(func(sum: int, each: Dictionary) -> int: return sum + each.get("gain", 0), 0)
	if total + gains < people:
		var left := people - total - gains
		_add(reasons, Why.NOT_ENOUGH, maxi(TELLS, left * 100 / people), {"count": left, "is_only": reasons.is_empty()})
	return reasons


## How many a place would feed with one thing changed.
static func _with(place: Building, workings: Dictionary, what: String, value: float) -> int:
	var changed := workings.duplicate()
	changed[what] = value
	return Kitchens.could_feed(place, changed)


static func _add_distances(reasons: Array[Dictionary], place: Building, now: Dictionary) -> void:
	var fed := Kitchens.could_feed(place, now)
	for each: Array in [[Why.FAR_FOOD, "food"], [Why.FAR_WATER, "water"], [Why.FAR_WOOD, "wood"]]:
		var far: float = now[each[1]]
		if far > CLOSE:
			_add_gain(reasons, each[0], fed, _with(place, now, each[1], CLOSE), {"far": roundi(far)})


static func _add_water(reasons: Array[Dictionary], sim: Colony, place: Building) -> void:
	var source := Water.water_for(sim, place)
	if not source.is_empty() and source["water"] >= B.Water.FOUL:
		reasons.append({"why": Why.FOUL_WATER, "cost": 30 if source["water"] == B.Water.FOUL else 60, "well": source["well"] != null and source["well"].kind == Defs.WELL})


# --- Lumber camps, fields and bunkhouses --------------------------------------


static func _felling(sim: Colony, camp: Building) -> Array[Dictionary]:
	var reasons: Array[Dictionary] = []
	var far := Woodcutting.trees_off(sim, camp)
	var hands := _hands(sim, camp)
	var now := Woodcutting.loads_a_week(sim, camp, far)
	# Each of them does the same share, near enough.
	_add_crew(reasons, sim, camp, func(wanted: float) -> int: return roundi(now * wanted / maxf(0.1, hands)))
	if far > CLOSE:  # With carts, it only matters once they do worse than others would beside the trees.
		_add_gain(reasons, Why.FAR_TREES, now, Woodcutting.loads_a_week(sim, camp, CLOSE, false), {"far": roundi(far)})
	var unskilled := sim.workers_at(camp.id).filter(func(id: int) -> bool: return sim.settler_by_id(id).skill != B.Skill.WOODSMAN).size()
	var idle := sim.settlers.filter(func(each: Settler) -> bool: return each.is_idle() and each.sick == 0 and each.skill == B.Skill.WOODSMAN).size()
	if mini(unskilled, idle) > 0:
		_add(reasons, Why.NO_SKILL, TELLS + mini(unskilled, idle), {"count": mini(unskilled, idle)})
	return reasons


static func _farming(sim: Colony, field: Building) -> Array[Dictionary]:
	var reasons: Array[Dictionary] = []
	var crop := field.crop
	var count := sim.workers_at(field.id).size()
	_add_soil(reasons, field)
	if crop.state == Crop.State.GROWING:
		var crew := maxi(field.workers_full(), Crops.hands(crop.kind, field))
		var full := crop.forecast(crew)
		_add_gain(reasons, Why.SHORT, crop.forecast(count), full, {"count": crew - count})
		_add_gain(reasons, Why.WEEDS, full, crop.at_best(false, true), {})
		if crop.days >= DAYS_TO_JUDGE_RAIN:
			_add_gain(reasons, Why.DROUGHT, full, crop.at_best(true, false), {})
	elif crop.state == Crop.State.RIPE:
		_add_gain(reasons, Why.FROST, Farming.picked_by_frost(sim, field), crop.left, {})
	return reasons


static func _housing(sim: Colony, house: Building) -> Array[Dictionary]:
	var reasons: Array[Dictionary] = []
	var living := sim.settlers.filter(func(each: Settler) -> bool: return each.home == house.id)
	var sick := living.filter(func(each: Settler) -> bool: return each.sick > 0).size()
	if house.is_cold:
		reasons.append({"why": Why.NO_HEARTH, "cost": 60, "none_left": Winter.needs_wood(sim, house)})
	_add_ground(reasons, sim, house)
	_add_rats(reasons, sim, house)
	if house.kind == Defs.HOUSE and Households.eating_at(sim, house) > 0:
		_add_home_water(reasons, sim, house)
	_add(reasons, Why.SICK_BEDS, sick * 100 / maxi(1, living.size()), {"count": sick, "living": living.size()})
	return reasons


## Nothing is wrong with one that keeps up with the catch.
static func _smoking(sim: Colony, house: Building) -> Array[Dictionary]:
	var reasons: Array[Dictionary] = []
	if Smoking.to_spare(sim) < BEHIND:
		return reasons
	var workings := Smoking.workings(sim, house)
	_add_crew(reasons, sim, house, func(hands: float) -> int: return _smoked_with(workings, "hands", hands))
	_add_walks(reasons, workings)
	return reasons


## In winter it is the geese that matter, and there are always enough of those.
static func _hunting(sim: Colony, camp: Building) -> Array[Dictionary]:
	var reasons: Array[Dictionary] = []
	_add_crew(reasons, sim, camp, func(hands: float) -> int: return Hunting.a_week(sim, camp, hands))
	_add_meals(reasons, sim, camp)
	if Hunting.prey(sim, camp) == Hunting.Prey.DEER:
		_add_woods(reasons, sim, camp)
	return reasons


## Whether its people have to walk a long way to eat, though someone is cooking somewhere.
static func is_far_from_meals(sim: Colony, place: Building) -> bool:
	var here := Kitchens.middle(place.rect())
	return not Households.has_cooks_near(sim, here) and sim.buildings.any(func(each: Building) -> bool:
		return each.job() == Defs.Job.COOK and not Kitchens.is_unmanned(sim, each)
	) and not sim.buildings.any(func(each: Building) -> bool:
		var by_road := Reach.by_road(sim.map, each.rect(), place.rect()) <= B.EATS_WITHIN
		if each.job() == Defs.Job.COOK:
			return by_road and not Kitchens.is_unmanned(sim, each)
		return each.is_food_store() and each.fresh() > 0 and (by_road or Kitchens.middle(each.rect()).distance_to(here) <= B.EATS_WITHIN)
	)


static func _add_meals(reasons: Array[Dictionary], sim: Colony, place: Building) -> void:
	if is_far_from_meals(sim, place):
		_add(reasons, Why.FAR_MEALS, FAR_MEALS_COST, {})


## What felling, building, hunting and other camps have done to the deer round about.
static func _add_woods(reasons: Array[Dictionary], sim: Colony, camp: Building) -> void:
	var woods := Hunting.woods(sim, camp)
	var most: int = maxi(1, woods["room"] + woods["felled"] + woods["near"])
	_add(reasons, Why.FELLED, woods["felled"] * 100 / most, {"count": woods["felled"] / B.DEER})
	_add(reasons, Why.BUILT_NEAR, woods["near"] * 100 / most, {"count": woods["near"] / B.DEER})
	_add(reasons, Why.THINNED, (woods["room"] - woods["deer"]) * 100 / most, {"count": woods["deer"] / B.DEER, "most": woods["room"] / B.DEER})
	var sharing := Hunting.camps_sharing(sim, camp)
	_add(reasons, Why.SHARED, TELLS * sharing, {"count": sharing})


static func _fishing(sim: Colony, dock: Building) -> Array[Dictionary]:
	var reasons: Array[Dictionary] = []
	_add_crew(reasons, sim, dock, func(hands: float) -> int: return roundi(Fishing.a_week(sim, hands * Fishing.times(dock))))
	_add_meals(reasons, sim, dock)
	var steady := Fishing.steady(sim)
	if Fishing.season(sim) == Fishing.Season.USUAL and sim.workers_at(dock.id).size() * Fishing.times(dock) > steady:
		_add(reasons, Why.FISHED_DOWN, 50 - roundi(Fishing.fish_left(sim, dock) * 50.0), {"count": steady})
	return reasons


static func _add_walks(reasons: Array[Dictionary], workings: Dictionary) -> void:
	for each: Array in [[Why.FAR_STORE, "catch"], [Why.FAR_WOOD, "wood"]]:
		if workings[each[1]] > CLOSE:
			_add_gain(reasons, each[0], Smoking.a_week(workings), _smoked_with(workings, each[1], CLOSE), {"far": roundi(workings[each[1]])})


static func _smoked_with(workings: Dictionary, what: String, value: float) -> int:
	var changed := workings.duplicate()
	changed[what] = value
	return Smoking.a_week(changed)


## A cooper is little use with no casks to see to.
static func _add_stores(reasons: Array[Dictionary], sim: Colony, house: Building) -> void:
	if Coopering.stores_near(sim, house.rect()).is_empty():
		reasons.append({"why": Why.NO_STORES, "cost": 60})


## Whether the carpenters keep up.
static func _add_mending(reasons: Array[Dictionary], sim: Colony, shop: Building) -> void:
	var behind := Repairs.behind(sim, shop)
	_add(reasons, Why.FALLING_BEHIND, behind * 100 / maxi(1, Repairs.behind_of(sim, shop)), {"count": behind, "is_full": sim.workers_at(shop.id).size() >= shop.workers_full()})


## Whether the cooks near a water house get enough, and what the way to the water is like. One that is only planned has
## nobody to bring too little.
static func _add_carrying(reasons: Array[Dictionary], sim: Colony, house: Building) -> void:
	if WaterHouse.cooks_near(sim, house).is_empty():
		reasons.append({"why": Why.NO_COOKS, "cost": 60})
	var way := WaterHouse.route(sim, house)
	if way.is_empty():
		reasons.append({"why": Why.NO_WATER, "cost": 60})
		return
	var used := WaterHouse.used_a_day(sim, house)
	if house.done and used > 0.0 and house.amount(B.Good.WATER) < B.WATER_HOUSE_HOLDS / 2:
		var count := WaterHouse.hands_wanted(sim, house, way) - sim.workers_at(house.id).size()
		_add(reasons, Why.TOO_LITTLE, 100 - roundi(WaterHouse.brought_a_day(sim, house, way) * 100.0 / used), {
			"count": maxi(0, count), "is_full": sim.workers_at(house.id).size() >= house.workers_full(),
		})
		if house.amount(B.Good.WATER) == 0 and not reasons.any(func(each: Dictionary) -> bool: return each["why"] == Why.TOO_LITTLE):
			reasons.append({"why": Why.DRY, "cost": DRY_COST})
	if Ambush.odds(sim) > 0:
		var open := Ambush.open_part(sim, way).size()
		_add(reasons, Why.UNGUARDED, open * UNGUARDED_COST / way.size(), {"far": open})


## All that water carriers walk where nobody guards them.
static func _ways_in_the_open(sim: Colony) -> Array[Vector2i]:
	var all: Array[Vector2i] = []
	for house in sim.buildings:
		if WaterHouse.is_one(house) and house.done:
			all.append_array(WaterHouse.route(sim, house))
	return Ambush.open_part(sim, all)


## Measured against the least that is called good.
static func _add_soil(reasons: Array[Dictionary], field: Building) -> void:
	var soil := field.crop.natural if field.is_farm() else field.crop.soil
	_add(reasons, Why.SOIL, 100 - soil * 100 / B.GOOD_SOIL, {"soil": soil, "gain": field.crop.full * (B.SOIL_DARK - soil) / 100})
	if field.is_farm():  # What crops have taken out of it is another matter.
		_add(reasons, Why.WORN_OUT, 100 - field.crop.strength(), {"gain": field.crop.full * (soil - field.crop.soil) / 100})


static func _add_ground(reasons: Array[Dictionary], sim: Colony, house: Building) -> void:
	if house.is_bad_on_marsh(sim.picks_work):
		reasons.append({"why": Why.MARSH, "cost": 30})
	var close := Nuisance.at(sim, house, not house.done)
	if close.has(Nuisance.Kind.HOGS):
		reasons.append({"why": Why.HOGS_NEAR, "cost": 30})
	if close.has(Nuisance.Kind.SICK):
		reasons.append({"why": Why.SICK_NEAR, "cost": 30})
	if close.has(Nuisance.Kind.SMOKE):
		reasons.append({"why": Why.SMOKE_NEAR, "cost": 25})


## What people drink at home. The shore is bad enough at any time of year to be worth a well.
static func _add_home_water(reasons: Array[Dictionary], sim: Colony, house: Building) -> void:
	var source := Water.drunk_at(sim, house)
	var is_shore: bool = source["well"] == null and not source["is_river"]
	if is_shore or source["water"] >= B.Water.FOUL:
		reasons.append({"why": Why.FOUL_WATER, "cost": [0, 25, 30, 60][source["water"]], "well": source["well"] != null and source["well"].kind == Defs.WELL})


## They leave houses alone, as each has little to eat in it.
static func _add_rats(reasons: Array[Dictionary], sim: Colony, house: Building) -> void:
	if house.kind in Defs.SHARED_HOMES and Rats.bother(sim, house):
		reasons.append({"why": Why.RATS, "cost": 15})


# --- Shared -------------------------------------------------------------------


## The work of everyone at a building put together, as a number of people who are well.
static func _hands(sim: Colony, building: Building) -> float:
	var total := 0.0
	for id in sim.workers_at(building.id):
		var settler := sim.settler_by_id(id)
		total += 0.0 if settler.refuses else Morale.pace(sim, settler) / 100.0
	return total


## What the people there lose it: too few of them, or sick, or unhappy. `made_by` says how
## much a number of people would do.
static func _add_crew(reasons: Array[Dictionary], sim: Colony, building: Building, made_by: Callable) -> void:
	var ids := sim.workers_at(building.id)
	var hands := _hands(sim, building)
	var now: int = made_by.call(hands)
	var most := Crews.workers_max(sim, building)
	var missing := most - ids.size()
	if missing > 0:
		_add_gain(reasons, Why.SHORT, now, made_by.call(hands + missing), {"count": missing})
	elif most < building.workers_full():
		var lacking := building.workers_full() - most
		_add_gain(reasons, Why.NO_TOOLS, now, made_by.call(hands + lacking), {"count": lacking})
	var sick := 0
	var gloomy := 0
	var lost_sick := 0.0
	var lost_gloomy := 0.0
	var full := sim.work_speed * Repairs.works(building) / 10000.0  # Its own wear is told apart.
	for id in ids:
		var settler := sim.settler_by_id(id)
		var pace := 0.0 if settler.refuses else Morale.pace(sim, settler) / 100.0
		if settler.sick > 0:
			sick += 1
			lost_sick += maxf(0.0, full - pace)
		elif pace < full:
			gloomy += 1
			lost_gloomy += full - pace
	_add_gain(reasons, Why.SICK, now, made_by.call(hands + lost_sick), {"count": sick})
	_add_gain(reasons, Why.GLOOMY, now, made_by.call(hands + lost_gloomy), {"count": gloomy})


static func _add_gain(reasons: Array[Dictionary], why: Why, now: int, could: int, more: Dictionary) -> void:
	more["gain"] = could - now
	_add(reasons, why, (could - now) * 100 / maxi(1, could), more)


static func _add(reasons: Array[Dictionary], why: Why, cost: int, more: Dictionary) -> void:
	if cost >= TELLS:
		more["why"] = why
		more["cost"] = cost
		reasons.append(more)
