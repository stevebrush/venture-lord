extends RefCounted
## Eating, how long the food will last, and food going bad.
##
## People go to a kitchen when they are hungry, eat what the rations allow, and go
## back to what they were doing. If no meals are to be had, they eat cold food from
## the stores, which uses it up faster.

const B := preload("res://scripts/sim/balance.gd")
const Building := preload("res://scripts/sim/building.gd")
const Claims := preload("res://scripts/sim/claims.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Kitchens := preload("res://scripts/sim/kitchens.gd")
const Outposts := preload("res://scripts/sim/outposts.gd")
const Settler := preload("res://scripts/sim/settler.gd")
const Tasks := preload("res://scripts/sim/tasks.gd")
const Water := preload("res://scripts/sim/water.gd")
const Burial := preload("res://scripts/sim/burial.gd")
const WorldMap := preload("res://scripts/sim/world_map.gd")

const SEATS := 40  ## Places to eat around a kitchen.
const LIVE_OFF_THE_LAND: Array[Defs.Job] = [Defs.Job.HUNT, Defs.Job.FISH]  ## See _own_catch().


## How many more days the colony's food would last if everyone went on as they
## are and nothing spoiled. Outposts look after themselves.
static func days_of_food(sim: Colony) -> float:
	var cooks := sim.buildings.any(func(each: Building) -> bool: return each.job() == Defs.Job.COOK)
	var food := sim.total_food() * (B.BARREL if cooks else B.COLD_BARREL)
	for building in sim.buildings:
		if building.kind != Defs.OUTPOST:
			food += building.cooked + building.opened
	var daily := _eaten_a_day(sim)
	return food / daily if daily > 0.0 else 0.0


## Whole meals ready to eat, in all the kitchens.
static func meals_ready(sim: Colony) -> int:
	var total := 0
	for building in sim.buildings:
		total += building.cooked
	return total / B.MEAL


## How many days the meals that are ready would feed everyone.
static func days_of_meals(sim: Colony) -> float:
	var cooked := 0
	for building in sim.buildings:
		cooked += building.cooked
	var daily := _eaten_a_day(sim)
	return cooked / daily if daily > 0.0 else 0.0


## What everyone eats in a day on these rations, if they go on as they are.
static func _eaten_a_day(sim: Colony) -> float:
	var daily := 0.0
	for settler in sim.settlers:
		if settler.site >= 0 and Outposts.eats_in_common(sim, settler):  # Explorers eat what they took with them.
			daily += settler.effort() * B.TICKS_PER_DAY
	return daily * mini(100, B.RATIONS[sim.ration]) / 100.0


static func count_hungry(sim: Colony) -> int:
	var count := 0
	for settler in sim.settlers:
		count += int(settler.hunger_state() != Settler.Hunger.FED)
	return count


## Fresh food that goes bad here in a day, out of every 10,000 barrels.
static func spoil_rate(sim: Colony, building: Building) -> int:
	var rate := place_rate(sim, building) * spread(building) / 100
	if not sim.bodies.is_empty() and Burial.lying_near(sim, building.rect().get_center(), B.BODY_FOULS) > 0:
		rate = rate * B.BODY_SPOILS / 100
	return rate


## The same if none of it were bad already: only the place and the weather count.
static func place_rate(sim: Colony, building: Building) -> int:
	var rate := B.SPOIL_OPEN * (2 if sim.weather.raining else 1)
	if building.def()["covered"]:
		rate = B.SPOIL_STORED + (B.SPOIL_DAMP - B.SPOIL_STORED) * building.damp / B.DAMPEST
	return rate


## How fast the bad barrels make the others turn, as a percentage: 100 without any.
static func spread(building: Building) -> int:
	return 100 + B.SPOIL_SPREADS * building.amount(B.Good.BAD) / maxi(1, building.food())


## Whether someone could stop for a meal now. Whoever is carrying something, or on
## the way to fetch it, sees to that first.
static func can_stop_to_eat(settler: Settler) -> bool:
	if not settler.wants_meal() or settler.site < 0 or settler.carrying != B.Good.NONE:
		return false
	if settler.task == Settler.Task.HUNT and not settler.is_starving():  # They finish the day's hunting first.
		return false
	if settler.task in [Settler.Task.DESERT, Settler.Task.STEAL, Settler.Task.STOCKS]:
		return false
	return settler.task not in [Settler.Task.EAT, Settler.Task.HAUL]


## Sets off for the closest kitchen with a meal to spare, or else for cold food.
## Returns false if there is neither, and then they go on with whatever they were doing.
static func go_to_eat(sim: Colony, settler: Settler) -> bool:
	var kitchen := _own_catch(sim, settler)
	if kitchen == null:
		kitchen = _own_outpost(sim, settler)
	if kitchen == null:
		kitchen = _kitchen_for(sim, settler)
	if kitchen == null:
		kitchen = _cold_store_for(sim, settler)
	if kitchen == null:
		return false
	settler.clear_task()
	settler.task = Settler.Task.EAT
	settler.to_id = kitchen.id
	return Tasks.set_off(sim, settler)


## What someone is given: the colony's rations, or starvation rations for anyone with
## no work, or who won't do it, once the governor has said he who does not work shall
## not eat.
static func ration_for(sim: Colony, settler: Settler) -> B.Ration:
	if sim.no_work_no_food and settler.site >= 0 and settler.post == 0 and settler.sick == 0 and (settler.site == 0 or settler.refuses):
		return B.Ration.STARVATION
	return sim.ration


## Hunters and fishers live off what they catch: they eat at their camp or stage when
## there is something there, cooked over a fire, and only go home when there isn't.
static func _own_catch(sim: Colony, settler: Settler) -> Building:
	var post := sim.building_by_id(settler.site)
	if post == null or not post.done or post.job() not in LIVE_OFF_THE_LAND:
		return null
	return post if post.opened > 0 or _cold_food(post, Claims.of(sim)) != B.Good.NONE else null


## The people of an outpost eat there, over its fire. Without anything left, they eat with
## everyone else, and don't belong to it any more unless there is a storehouse near it to
## live on.
static func _own_outpost(sim: Colony, settler: Settler) -> Building:
	var post := Outposts.of(sim, settler)
	if post == null:
		return null
	if post.opened > 0 or _cold_food(post, Claims.of(sim)) != B.Good.NONE:
		return post
	if Outposts.is_out_of_food(post) and Outposts.larder(sim, post) == null:
		Outposts.give_up_on(sim, settler, post)
	return null


## Whether food is cooked over a fire where it is kept, with nobody to cook for the rest.
static func _is_roasted_at(store: Building) -> bool:
	return store.kind == Defs.OUTPOST or store.job() in LIVE_OFF_THE_LAND


## The closest kitchen with enough for this one after feeding all those already on
## their way there.
static func _kitchen_for(sim: Colony, settler: Settler) -> Building:
	var promised: Dictionary[int, int] = {}
	for other in sim.settlers:
		if other.task == Settler.Task.EAT and other.meal == 0:
			promised[other.to_id] = promised.get(other.to_id, 0) + other.portion(ration_for(sim, other))
	var least := mini(settler.portion(ration_for(sim, settler)), B.MEAL)
	var best: Building = null
	var best_gap := INF
	for kitchen in sim.buildings:
		if kitchen.job() != Defs.Job.COOK:
			continue
		if kitchen.cooked - promised.get(kitchen.id, 0) < maxi(1, least):
			continue
		var gap := WorldMap.distance(settler.cell(), kitchen.cell)
		if gap < best_gap and sim.map.reachable(settler.cell(), seat(sim, settler, kitchen.id)):
			best = kitchen
			best_gap = gap
	return best


## The closest store with something to eat as it comes, or null. Nobody settles for
## that while cooks are at work, unless they are really hungry, nor for what has gone bad
## while there is anything else.
static func _cold_store_for(sim: Colony, settler: Settler) -> Building:
	if settler.hunger < B.HUNGRY_AT and sim.buildings.any(func(each: Building) -> bool:
		return each.job() == Defs.Job.COOK and not sim.workers_at(each.id).is_empty() and Kitchens.can_cook(each)
	):
		return null
	var claims := Claims.of(sim)
	for foods: Array[B.Good] in [B.FRESH, B.FOODS]:
		var best: Building = null
		var best_gap := INF
		for store in sim.buildings:
			if not store.is_food_store() or store.kind == Defs.OUTPOST or (store.opened == 0 and _cold_food(store, claims) not in foods):
				continue
			var gap := WorldMap.distance(settler.cell(), store.cell)
			if gap < best_gap and sim.map.reachable(settler.cell(), seat(sim, settler, store.id)):
				best = store
				best_gap = gap
		if best != null:
			return best
	return null


## What there is to open here that nobody is on their way to fetch, or NONE.
static func _cold_food(store: Building, claims: Claims) -> B.Good:
	for good in B.FOODS:
		if store.amount(good) > claims.stock.get(Vector2i(store.id, good), 0):
			return good
	return B.Good.NONE


## Opens barrels until there is enough for someone, or no more to open.
static func _open_barrels(sim: Colony, store: Building, wanted: int) -> void:
	var claims := Claims.of(sim)
	# Cooked over a fire where they catch it, it goes as far as at a kitchen.
	var lasts := B.BARREL if _is_roasted_at(store) else B.COLD_BARREL
	while store.opened < wanted:
		var good := _cold_food(store, claims)
		if good == B.Good.NONE:
			return
		store.add(good, -1)
		mix_in(store, B.BAD_COLD if good == B.Good.BAD else 0, store.opened, lasts)
		store.opened += lasts
		sim.barrels_eaten_cold += 1


## Works out how bad the food is once a barrel has been added to what there was.
static func mix_in(building: Building, badness: int, there_was: int, more: int) -> void:
	building.rancid = (building.rancid * there_was + badness * more) / (there_was + more)


## Where someone sits down to eat, or NOWHERE if there is no way to it. Diners spread out
## around the kitchen.
static func seat(sim: Colony, settler: Settler, kitchen_id: int) -> Vector2i:
	var seats := Tasks.cells_around(sim, sim.building_by_id(kitchen_id).rect(), SEATS)
	return seats[settler.id % seats.size()] if not seats.is_empty() else Colony.NOWHERE


static func eat(sim: Colony, settler: Settler) -> void:
	if settler.meal == 0:
		var kitchen := sim.building_by_id(settler.to_id)
		var wanted := settler.portion(ration_for(sim, settler))
		var is_cold := kitchen.job() != Defs.Job.COOK
		var roasts := _is_roasted_at(kitchen)
		if is_cold:
			_open_barrels(sim, kitchen, wanted)
		var served := mini(wanted, kitchen.opened if is_cold else kitchen.cooked)
		if served <= 0:
			settler.clear_task()  # All gone. They go back to work for now.
			return
		settler.last_meal = Settler.Meal.COLD if is_cold and not roasts else Settler.Meal.HOT
		settler.drank = Water.water_near(sim, kitchen) * 100 if is_cold else kitchen.taint
		settler.ate = kitchen.rancid
		settler.tainted += (settler.drank + settler.ate) * served / B.MEAL
		if is_cold:
			kitchen.opened -= served
		else:
			kitchen.cooked -= served
		settler.eat(served, wanted)
		settler.meal = B.EAT_TICKS
	settler.meal -= 1
	if settler.meal == 0:
		settler.clear_task()


## Whichever food a building has that is used up first.
static func first_food(building: Building) -> B.Good:
	for good in B.FOODS:
		if building.amount(good) > 0:
			return good
	return B.Good.NONE


## Fresh food goes bad a little at a time, and bad food is lost in the end. What someone
## is on their way for is left alone.
static func spoil(sim: Colony, building: Building) -> void:
	if building.food() == 0 or sim.day() < B.SPOIL_FROM:
		return
	var a_barrel := B.SPOIL_OUT_OF * B.TICKS_PER_DAY
	building.rot += building.fresh() * spoil_rate(sim, building)
	building.ruin += building.amount(B.Good.BAD) * B.SPOIL_BAD
	if building.rot >= a_barrel:
		building.rot -= a_barrel
		var good := first_food(building)
		if good != B.Good.BAD and _is_unclaimed(sim, building, good):
			building.add(good, -1)
			building.add(B.Good.BAD, 1)
			sim.barrels_gone_bad += 1
			if sim.barrels_gone_bad == B.WARN_ROT:
				sim.tell({"kind": "food_bad", "at": building.title()})
	if building.ruin >= a_barrel:
		building.ruin -= a_barrel
		if _is_unclaimed(sim, building, B.Good.BAD):
			building.add(B.Good.BAD, -1)
			sim.barrels_spoiled += 1


## Once a day, if those are the governor's orders, whatever has gone bad is thrown out.
static func throw_out_bad(sim: Colony) -> void:
	if sim.keeps_bad_food:
		return
	var claims := Claims.of(sim)
	for building in sim.buildings:
		var count := building.amount(B.Good.BAD) - int(claims.stock.get(Vector2i(building.id, B.Good.BAD), 0))
		if count > 0:
			building.add(B.Good.BAD, -count)
			sim.barrels_spoiled += count


static func _is_unclaimed(sim: Colony, building: Building, good: B.Good) -> bool:
	return building.amount(good) > Claims.of(sim).stock.get(Vector2i(building.id, good), 0)
