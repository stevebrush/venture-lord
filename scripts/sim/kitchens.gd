extends RefCounted
## The work of cooks: fetching food, firewood and water, and turning them into meals.

const Tally := preload("res://scripts/sim/tally.gd")
const B := preload("res://scripts/sim/balance.gd")
const Building := preload("res://scripts/sim/building.gd")
const Claims := preload("res://scripts/sim/claims.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Construction := preload("res://scripts/sim/construction.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Food := preload("res://scripts/sim/food.gd")
const Hauling := preload("res://scripts/sim/hauling.gd")
const Meals := preload("res://scripts/sim/meals.gd")
const Morale := preload("res://scripts/sim/morale.gd")
const PublicHouse := preload("res://scripts/sim/public_house.gd")
const Reach := preload("res://scripts/sim/reach.gd")
const Settler := preload("res://scripts/sim/settler.gd")
const Tasks := preload("res://scripts/sim/tasks.gd")
const Water := preload("res://scripts/sim/water.gd")
const Woodcutting := preload("res://scripts/sim/woodcutting.gd")
const WorldMap := preload("res://scripts/sim/world_map.gd")


## Whether a kitchen that is in use has run out of firewood, and nobody is bringing more.
static func lacks_wood(sim: Colony, kitchen: Building) -> bool:
	return (
		kitchen.job() == Defs.Job.COOK
		and kitchen.amount(B.Good.TIMBER) == 0
		and sim.on_the_way(kitchen, B.Good.TIMBER) == 0
		and not is_unmanned(sim, kitchen)
	)


## The same for anything to cook.
static func lacks_food(sim: Colony, kitchen: Building) -> bool:
	if kitchen.job() != Defs.Job.COOK or kitchen.food() > 0 or is_unmanned(sim, kitchen):
		return false
	return not B.FOODS.any(func(good: B.Good) -> bool: return sim.on_the_way(kitchen, good) > 0)


## Cooks fetch firewood, water and food while the kitchen is low on them, and
## otherwise turn the food into meals.
static func find_kitchen_work(sim: Colony, settler: Settler, claims: Claims, kitchen: Building) -> bool:
	var load_size: int = B.LOAD[B.Good.FOOD]
	var raw := kitchen.food()
	var coming := Hauling.goods_coming(kitchen, claims)
	var room := kitchen.room() - coming
	var wood: int = kitchen.amount(B.Good.TIMBER)
	wood += claims.inbound.get(Vector2i(kitchen.id, B.Good.TIMBER), 0)
	if wood < B.LOW_FIREWOOD and fetch_wood(sim, settler, claims, kitchen):
		return true
	var water: int = kitchen.amount(B.Good.WATER)
	water += claims.inbound.get(Vector2i(kitchen.id, B.Good.WATER), 0)
	if water < B.LOW_WATER and fetch_water(sim, settler, kitchen):
		return true
	if room >= load_size and raw + coming < load_size * 2:
		if _fetch_food(sim, settler, claims, kitchen, room):
			return true
	if can_cook(kitchen):
		return Tasks.start_at(sim, settler, Settler.Task.COOK, kitchen.id)
	# Nothing to do at the fire, so lay in more of everything.
	if water < B.MOST_WATER and fetch_water(sim, settler, kitchen):
		return true
	if wood < B.MOST_FIREWOOD and fetch_wood(sim, settler, claims, kitchen):
		return true
	return room >= load_size and _fetch_food(sim, settler, claims, kitchen, room)


static func can_cook(kitchen: Building) -> bool:
	return (
		kitchen.food() > 0
		and kitchen.amount(B.Good.TIMBER) > 0
		and kitchen.amount(B.Good.WATER) > 0
		and not is_full(kitchen)
	)


## Whether there are cooks there who will have meals ready before long.
static func is_at_work(place: Building, sim: Colony) -> bool:
	return place.done and place.job() == Defs.Job.COOK and not place.is_shut() and not is_unmanned(sim, place) and not lacks_wood(sim, place) and not lacks_food(sim, place)


## How many hungry people wait at each place that cooks for a meal that isn't ready, by its id. Each counts at the closest in reach.
static func waiting(sim: Colony) -> Dictionary[int, int]:
	var counts: Dictionary[int, int] = {}
	var cooking := sim.buildings.filter(is_at_work.bind(sim))
	for settler in sim.settlers:
		if settler.site < 0 or settler.hunger < B.HUNGRY_AT or settler.task == Settler.Task.EAT or settler.carrying != B.Good.NONE:
			continue
		var closest: Building = null
		var gap := B.EATS_WITHIN
		for place: Building in cooking:
			var far := Reach.for_someone(sim, settler, place)
			if far <= gap:
				gap = far
				closest = place
		if closest != null:
			counts[closest.id] = counts.get(closest.id, 0) + 1
	return counts


## Whether it has all the meals ready that it can hold.
static func is_full(kitchen: Building) -> bool:
	return kitchen.cooked >= int(kitchen.def()["most_meals"]) * B.MEAL


## Whether it cooks more than people come for.
static func is_nearly_full(kitchen: Building) -> bool:
	return kitchen.cooked >= int(kitchen.def()["most_meals"]) * B.MEAL * 3 / 4


## Whether this is a place to cook that nobody works at.
static func is_unmanned(sim: Colony, place: Building) -> bool:
	return place.job() == Defs.Job.COOK and sim.workers_at(place.id).is_empty()


## Whether there are cooks at work somewhere else close by.
static func has_cooks_near(sim: Colony, place: Building) -> bool:
	return sim.buildings.any(func(other: Building) -> bool:
		return other != place and are_close(place, other) and other.job() == Defs.Job.COOK and not is_unmanned(sim, other)
	)


## Whether a cook fire does nothing that a kitchen close by won't, so that the player could
## take it down.
static func is_redundant(sim: Colony, fire: Building) -> bool:
	if fire.kind != Defs.COOK_FIRE or not fire.done:
		return false
	var kitchens := sim.buildings.filter(func(each: Building) -> bool:
		return each.kind == Defs.KITCHEN and each.done and are_close(each, fire) and not is_unmanned(sim, each)
	)
	if kitchens.is_empty() or only_near(sim, fire) > 0:
		return false
	# One that has only just opened needs time to fill, while the fire still cooks.
	if not is_unmanned(sim, fire) and not kitchens.any(func(each: Building) -> bool:
		return each.cooked >= int(each.def()["most_meals"]) * B.MEAL / 2
	):
		return false
	var fed := 0
	for each: Building in kitchens:
		fed += feeds(sim, each)
	return fed >= sim.settlers.size() - sim.away_count()


## Barrels that the meals ready at a place go back into, if it is taken down.
static func barrels_back(sim: Colony, place: Building) -> int:
	return place.cooked / (barrel_meals(sim, place) * B.MEAL) if place.job() == Defs.Job.COOK else 0


## What those are: meals of bad food don't get any better.
static func good_back(place: Building) -> B.Good:
	return B.Good.BAD if place.rancid >= B.TASTES_BAD else B.Good.FOOD


## How many people are close enough to eat at one place, and too far from all others with
## cooks: those who work there, or cut trees there, or are there with nothing to do.
static func only_near(sim: Colony, place: Building) -> int:
	var here := middle(place.rect())
	var others: Array[Vector2] = []
	var other_places: Array[Rect2i] = []
	for each in sim.buildings:
		if each != place and each.job() == Defs.Job.COOK and not is_unmanned(sim, each):
			others.append(middle(each.rect()))
			other_places.append(each.rect())
	var is_only := func(at: Vector2, reach := B.EATS_WITHIN) -> bool:
		return at.distance_to(here) <= reach and not others.any(func(other: Vector2) -> bool: return at.distance_to(other) <= reach)
	var eats_at := func(cooks: Rect2i, site: Rect2i) -> bool:
		return middle(cooks).distance_to(middle(site)) <= B.EATS_WITHIN or Reach.by_road(sim.map, cooks, site) <= B.EATS_WITHIN
	var sites: Dictionary[int, bool] = {}  # By id, those whose people count.
	for site in sim.buildings:
		if site != place and eats_at.call(place.rect(), site.rect()) and not other_places.any(func(other: Rect2i) -> bool: return eats_at.call(other, site.rect())):
			sites[site.id] = true
	for cell in sim.map.marked:
		if not sites.has(sim.map.marked[cell]) and is_only.call(Vector2(cell)):
			sites[sim.map.marked[cell]] = true
	if sim.picks_work:
		for camp in sim.buildings:
			if camp.kind == Defs.LUMBER_CAMP and camp.done and not sites.has(camp.id) and Woodcutting.next_trees(sim, camp, camp.workers_full()).any(func(cell: Vector2i) -> bool: return is_only.call(Vector2(cell))):
				sites[camp.id] = true
	var count := 0
	for settler in sim.settlers:
		if settler.site > 0:
			count += int(sites.has(settler.site))
		elif settler.site == 0 and settler.task == Settler.Task.NONE:
			count += int(is_only.call(Vector2(settler.cell()), Food.goes_to_eat(settler)))
	return count


## Whether people at one place will go to the other to eat.
static func are_close(place: Building, other: Building) -> bool:
	return middle(place.rect()).distance_to(middle(other.rect())) <= B.EATS_WITHIN


## About how many people one place can feed, with the cooks it has now. It allows for how
## far they have to go for food, water and wood.
static func feeds(sim: Colony, place: Building) -> int:
	return 0 if is_unmanned(sim, place) else could_feed(place, workings(sim, place))


## What that depends on: how much work its "cooks" do, as a number of people who are well,
## how far it is to "food", "water" and "wood", the "meals" from a barrel, and how many
## "people" there are and what they eat "daily".
static func workings(sim: Colony, place: Building) -> Dictionary:
	var cooks := 0.0
	for id in sim.workers_at(place.id) if place.id > 0 else []:
		var settler := sim.settler_by_id(id)
		if not settler.refuses:
			cooks += Morale.pace(sim, settler) / 100.0
	return {
		"cooks": cooks,
		"food": far_to(sim, place, B.FRESH),
		"water": float(Water.water_for(sim, place).get("far", 0.0)),
		"wood": far_to(sim, place, [B.Good.TIMBER]),
		"meals": barrel_meals(sim, place),
		"people": sim.settlers.size() - sim.away_count(),
		"daily": Food.eaten_a_day(sim),
	}


static func could_feed(place: Building, workings: Dictionary) -> int:
	if workings["cooks"] <= 0.0 or workings["daily"] <= 0.0:
		return 0
	var walks: float = workings["water"] / B.LOAD[B.Good.WATER]
	walks += workings["food"] / B.LOAD[B.Good.FOOD]
	walks += workings["wood"] / (B.LOAD[B.Good.TIMBER] * int(place.def()["load_barrels"]))
	var labor: float = int(place.def()["cook_ticks"]) + walks * 2.0 / B.WALK_SPEED
	var barrels: float = workings["cooks"] * B.TICKS_PER_DAY / labor
	return roundi(barrels * workings["meals"] * B.MEAL * workings["people"] / workings["daily"] * B.COOKS_REACH_ALL / 100.0)


## Those who last ate cold, though this is the closest place that cooks to where they work
## (or are, if they have no work): how many work "far" from it, and how many "near". It
## isn't its cooks' fault if there are meals to spare now.
static func ate_cold(sim: Colony, place: Building) -> Dictionary:
	var counts := {"far": 0, "near": 0}
	var cooking := sim.buildings.filter(func(each: Building) -> bool: return each.job() == Defs.Job.COOK and not is_unmanned(sim, each))
	for settler in sim.settlers:
		if settler.site < 0 or settler.last_meal != Settler.Meal.COLD or settler.since_meal > B.MEAL_REMEMBERED:
			continue
		var site := sim.building_by_id(settler.site)
		var at := middle(site.rect()) if site != null and site != place else Vector2(settler.cell())
		var gap := at.distance_to(middle(place.rect()))
		if cooking.any(func(each: Building) -> bool: return each != place and at.distance_to(middle(each.rect())) < gap):
			continue
		counts["far" if gap > Food.goes_to_eat(settler) else "near"] += 1
	if is_nearly_full(place):
		counts["near"] = 0
	return counts


## How far it is to the closest place with any of these, or 0 if there is none.
static func far_to(sim: Colony, place: Building, goods: Array) -> float:
	var best := INF
	for source in sim.buildings:
		if source != place and source.job() != Defs.Job.COOK and goods.any(func(good: B.Good) -> bool: return source.keeps(good) and source.amount(good) > 0):
			best = minf(best, WorldMap.distance(source.cell, place.cell))
	return best if best < INF else 0.0


## Where its cooks go most of the time: the closest food and lumber, and their water. For one that isn't finished, a storehouse or well
## that is still being built counts too, as it may well be there by then.
static func fetches_from(sim: Colony, place: Building) -> Array[Rect2i]:
	var found: Array[Rect2i] = []
	for goods: Array in [B.FRESH, [B.Good.TIMBER]]:
		var best: Building = null
		for store in sim.buildings:
			if store == place or store.dismantling or store.job() == Defs.Job.COOK:
				continue
			var has_some := goods.any(func(good: B.Good) -> bool: return store.keeps(good) and store.amount(good) > 0 and (good == B.Good.TIMBER or store.is_food_store()))
			if (has_some or not place.done and not store.done and store.kind == Defs.STOREHOUSE) and (best == null or WorldMap.distance(store.cell, place.cell) < WorldMap.distance(best.cell, place.cell)):
				best = store
		if best != null and not found.has(best.rect()):
			found.append(best.rect())
	var rising: Building = null
	for well in sim.buildings:
		if not place.done and not well.done and well.kind == Defs.WELL and (rising == null or WorldMap.distance(well.cell, place.cell) < WorldMap.distance(rising.cell, place.cell)):
			rising = well
	var water := Water.water_for(sim, place, rising)
	if not water.is_empty():
		found.append(water["well"].rect() if water["well"] != null else Rect2i(water["cell"], Vector2i.ONE))
	return found


## Whether there is a well or a water house close enough for a kitchen here.
static func is_by_a_well(sim: Colony, rect: Rect2i) -> bool:
	var places := sim.buildings.filter(func(each: Building) -> bool: return each.done and each.kind in [Defs.WELL, Defs.WATER_HOUSE])
	if sim.picks_work:
		return places.any(func(well: Building) -> bool: return Reach.touches(well.rect(), B.WELL_SERVES, rect, sim.map))
	return places.any(func(well: Building) -> bool: return middle(rect).distance_to(middle(well.rect())) <= B.KITCHEN_REACH)


static func middle(rect: Rect2i) -> Vector2:
	return Vector2(rect.position) + Vector2(rect.size - Vector2i.ONE) / 2.0


## Whether a baker works here, and is well enough to. Only ovens are any use to one.
static func has_baker(sim: Colony, kitchen: Building) -> bool:
	return kitchen.kind == Defs.KITCHEN and sim.settlers.any(func(each: Settler) -> bool:
		return kitchen.id > 0 and each.site == kitchen.id and each.skill == B.Skill.BAKER and each.sick == 0 and not each.refuses
	)


## How many meals a barrel makes here.
static func barrel_meals(sim: Colony, kitchen: Building) -> int:
	if sim.picks_work:
		return Meals.MEALS
	return int(kitchen.def()["barrel_meals"]) + (B.BAKER_MEALS if has_baker(sim, kitchen) else 0)


## How far a barrel goes in the colony: as far as where the cooks are makes it, or, with
## several places, about the middle of those.
static func barrel_lasts(sim: Colony) -> int:
	var total := 0
	var count := 0
	var has_place := false
	for each in sim.buildings:
		if each.job() == Defs.Job.COOK:
			has_place = true
			if not sim.workers_at(each.id).is_empty():
				total += barrel_meals(sim, each) * B.MEAL
				count += 1
	if count > 0:
		return total / count
	return B.BARREL if has_place else B.COLD_BARREL


## Sends a cook, or whoever brews, for water. There is always the shore, so they never go without.
static func fetch_water(sim: Colony, settler: Settler, kitchen: Building) -> bool:
	var source := Water.water_for(sim, kitchen)
	if source.is_empty():
		return false
	var well: Building = source["well"]
	return Hauling.start_haul(
		sim, settler, B.Good.WATER, B.LOAD[B.Good.WATER], source["cell"],
		well.id if well != null else Settler.FROM_GROUND, kitchen.id
	)


## Where people choose their own work, cooks never mix good water with worse: what is left of the old is thrown out, with the meals
## made of it, as soon as better comes in. Returns whether to keep what has just been brought, which they don't if there is better by now.
static func pour(sim: Colony, kitchen: Building, water: int) -> bool:
	if water > int(Water.water_for(sim, kitchen).get("water", water)):
		return false
	if kitchen.foul > water * kitchen.amount(B.Good.WATER):
		kitchen.add(B.Good.WATER, -kitchen.amount(B.Good.WATER))
		kitchen.foul = 0
	if kitchen.cooked > 0 and kitchen.taint > Water.harm(sim, water):
		kitchen.cooked = 0
		kitchen.taint = 0
	return true


## Firewood for a kitchen, if there is any that isn't set aside for building.
static func fetch_wood(sim: Colony, settler: Settler, claims: Claims, kitchen: Building) -> bool:
	var spare := Construction.lumber_to_spare(sim)
	return spare > 0 and Hauling.fetch_timber(sim, settler, claims, kitchen, mini(spare, B.LOAD[B.Good.TIMBER]))


## Food for a kitchen: the fresh catch, then the ship's provisions, corn after that, and what has gone bad only when there is nothing else.
static func _fetch_food(sim: Colony, settler: Settler, claims: Claims, kitchen: Building, room: int) -> bool:
	for good in Meals.in_turn(sim, kitchen) if sim.picks_work else B.FOODS:
		if good == B.Good.WHEAT and PublicHouse.wants_wheat(sim) and (kitchen.food() > 0 or _has_other(sim, kitchen)):
			continue  # It is for ale.
		if sim.picks_work and good in B.FRESH and kitchen.amount(good) > 0 and _has_other(sim, kitchen):
			continue  # Something else first, so that there is more than one thing in the pot.
		if Hauling.fetch(sim, settler, claims, kitchen, good, room):
			return true
	return false


## Whether the stores have some food that this place has none of.
static func _has_other(sim: Colony, kitchen: Building) -> bool:
	var for_ale := PublicHouse.wants_wheat(sim)
	return B.FRESH.any(func(good: B.Good) -> bool:
		return not (good == B.Good.WHEAT and for_ale) and kitchen.amount(good) == 0 and sim.on_the_way(kitchen, good) == 0 and sim.buildings.any(func(store: Building) -> bool:
			return store.is_food_store() and store.amount(good) > 0
		)
	)


static func cook(sim: Colony, settler: Settler) -> void:
	var kitchen := sim.building_by_id(settler.to_id)
	if not can_cook(kitchen):
		settler.clear_task()
		return
	kitchen.making += 1
	if kitchen.making >= int(kitchen.def()["cook_ticks"]):
		kitchen.making = 0
		var food := Food.first_food(kitchen)
		if sim.picks_work:
			for each in Meals.in_turn(sim, kitchen):
				if kitchen.amount(each) > 0:
					food = each
					break
			Meals.cooked(sim, kitchen, food)
		var made := barrel_meals(sim, kitchen) * B.MEAL
		kitchen.add(food, -1)
		Food.mix_in(kitchen, B.BAD_COOKED if food not in B.FRESH else 0, kitchen.cooked, made)
		kitchen.burned += 1
		if kitchen.burned >= int(kitchen.def()["load_barrels"]):
			kitchen.burned = 0
			kitchen.add(B.Good.TIMBER, -1)
			sim.loads_burned += 1
			Tally.add(kitchen, Tally.What.WOOD)
		# A measure of the water goes in, as good or bad as all of it together.
		var bad := roundi(float(kitchen.foul) / kitchen.amount(B.Good.WATER))
		kitchen.foul = maxi(0, kitchen.foul - bad)
		kitchen.add(B.Good.WATER, -1)
		if kitchen.amount(B.Good.WATER) == 0:
			kitchen.foul = 0
		kitchen.taint = (kitchen.taint * kitchen.cooked + Water.harm(sim, bad) * made) / (kitchen.cooked + made)
		kitchen.cooked += made
		sim.barrels_cooked += 1
		Tally.add(kitchen, Tally.What.MEALS, made / B.MEAL)
		Tally.add(kitchen, Tally.What.FOOD)
		settler.clear_task()
