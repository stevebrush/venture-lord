extends RefCounted
## The work of a smokehouse: turning fresh fish and venison, which go bad in days, into
## food that keeps like any other. Cooks use the fresh catch first, so only what they won't
## get to is worth smoking, and that is all its people take.

const Tally := preload("res://scripts/sim/tally.gd")
const B := preload("res://scripts/sim/balance.gd")
const Building := preload("res://scripts/sim/building.gd")
const Cards := preload("res://scripts/sim/cards.gd")
const Claims := preload("res://scripts/sim/claims.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Food := preload("res://scripts/sim/food.gd")
const Gifts := preload("res://scripts/sim/gifts.gd")
const Hauling := preload("res://scripts/sim/hauling.gd")
const Kitchens := preload("res://scripts/sim/kitchens.gd")
const Morale := preload("res://scripts/sim/morale.gd")
const Settler := preload("res://scripts/sim/settler.gd")
const Tasks := preload("res://scripts/sim/tasks.gd")
const WorldMap := preload("res://scripts/sim/world_map.gd")


## Barrels of the fresh catch that the cooks will use within a day.
static func for_the_cooks(sim: Colony) -> int:
	return ceili(Food.eaten_a_day(sim) / Kitchens.barrel_lasts(sim))


## Barrels of it in the stores beyond that, which nobody is fetching yet.
static func to_spare(sim: Colony) -> int:
	var claims := Claims.of(sim)
	var there := 0
	for store in sim.buildings:
		if store.is_food_store():
			there += store.amount(B.Good.CATCH) - int(claims.stock.get(Vector2i(store.id, B.Good.CATCH), 0))
	return maxi(0, there - for_the_cooks(sim))


## Whether there is nothing for a smokehouse to do.
static func has_nothing(sim: Colony, house: Building) -> bool:
	return house.slots_taken() == 0 and sim.on_the_way(house, B.Good.CATCH) == 0 and to_spare(sim) == 0


## Whether it can't go on for want of firewood, and nobody is bringing any.
static func lacks_wood(sim: Colony, house: Building) -> bool:
	return (
		house.job() == Defs.Job.SMOKE
		and house.amount(B.Good.TIMBER) == 0
		and sim.on_the_way(house, B.Good.TIMBER) == 0
		and not sim.workers_at(house.id).is_empty()
		and not has_nothing(sim, house)
	)


## How many times as much is done once the neighbors have shown how, or a smoker has come. Both together do three times as much.
static func _racks(sim: Colony) -> int:
	var racks := B.RACKS if Gifts.knows(sim, Gifts.Gift.SMOKING) else 1
	return racks + 1 if sim.picks_work and Cards.has(sim, Cards.Card.SMOKER) else racks


## Barrels smoked over each load of timber.
static func per_load(sim: Colony) -> int:
	return B.SMOKED_PER_LOAD * _racks(sim)


## The most of a good that someone can carry at once. Smokers can be taught to carry more.
static func load_size(sim: Colony, settler: Settler, good: int) -> int:
	if good in [B.Good.CATCH, B.Good.FOOD]:
		var site := sim.building_by_id(settler.site)
		if site != null and site.job() == Defs.Job.SMOKE:
			return B.LOAD[good] * _racks(sim)
	return B.LOAD[good]


static func can_smoke(house: Building) -> bool:
	return house.amount(B.Good.CATCH) > 0 and house.amount(B.Good.TIMBER) > 0


## Smokers carry out what is ready once there is a load of it, see to the fire, and fetch
## and smoke what there is to spare.
static func find_work(sim: Colony, settler: Settler, claims: Claims, house: Building) -> bool:
	var most := load_size(sim, settler, B.Good.CATCH)
	var ready := house.amount(B.Good.FOOD) - int(claims.stock.get(Vector2i(house.id, B.Good.FOOD), 0))
	if ready >= most:
		return _carry_out(sim, settler, claims, house, ready)
	var spare := to_spare(sim)
	var coming := Hauling.goods_coming(house, claims)
	var raw := house.amount(B.Good.CATCH)
	var wood := house.amount(B.Good.TIMBER) + int(claims.inbound.get(Vector2i(house.id, B.Good.TIMBER), 0))
	if wood < B.LOW_FIREWOOD and raw + coming + spare > 0 and Kitchens.fetch_wood(sim, settler, claims, house):
		return true
	var fits := mini(spare, house.room() - coming)
	if fits >= most and raw + coming < most * 2 and Hauling.fetch(sim, settler, claims, house, B.Good.CATCH, fits):
		return true
	if can_smoke(house):
		return Tasks.start_at(sim, settler, Settler.Task.SMOKE, house.id)
	if ready > 0:
		return _carry_out(sim, settler, claims, house, ready)
	return fits > 0 and Hauling.fetch(sim, settler, claims, house, B.Good.CATCH, fits)


static func _carry_out(sim: Colony, settler: Settler, claims: Claims, house: Building, count: int) -> bool:
	return Hauling.start_haul(sim, settler, B.Good.FOOD, count, house.cell, house.id, _store_for(sim, house, claims).id)


## Where what it makes goes: the closest storehouse with room, or else the landing place.
static func _store_for(sim: Colony, house: Building, claims: Claims) -> Building:
	var store := Hauling.closest_storehouse(sim, house, claims, B.LOAD[B.Good.FOOD])
	return store if store != null else sim.buildings[0]


static func smoke(sim: Colony, settler: Settler) -> void:
	var house := sim.building_by_id(settler.to_id)
	if not can_smoke(house):
		settler.clear_task()
		return
	house.making += 1
	if house.making < B.SMOKE_TICKS / _racks(sim):
		return
	house.making = 0
	house.add(B.Good.CATCH, -1)
	house.add(B.Good.FOOD, 1)
	house.burned += 1
	if house.burned >= per_load(sim):
		house.burned = 0
		house.add(B.Good.TIMBER, -1)
		sim.loads_burned += 1
		Tally.add(house, Tally.What.WOOD)
	sim.barrels_smoked += 1
	Tally.add(house, Tally.What.SMOKED)
	settler.clear_task()


## What the work here depends on: its "hands", as a number of people who are well, the
## "racks" that do as much as so many times the fire and the loads, and how
## far it is to the stores the "catch" comes from and goes back to, and to "wood".
static func workings(sim: Colony, house: Building) -> Dictionary:
	var hands := 0.0
	for settler in sim.settlers:
		if house.id > 0 and settler.site == house.id and not settler.refuses:
			hands += Morale.pace(sim, settler) / 100.0
	var store := _store_for(sim, house, Claims.of(sim))
	return {
		"hands": hands, "racks": _racks(sim), "catch": WorldMap.distance(store.cell, house.cell),
		"wood": Kitchens.far_to(sim, house, [B.Good.TIMBER]),
	}


## About how many barrels it could smoke in a week.
static func a_week(workings: Dictionary) -> int:
	var racks: int = workings["racks"]
	var walks: float = workings["catch"] * 2.0 / B.LOAD[B.Good.CATCH]
	walks += workings["wood"] / (B.LOAD[B.Good.TIMBER] * B.SMOKED_PER_LOAD)
	return roundi(workings["hands"] * 7 * B.TICKS_PER_DAY / ((B.SMOKE_TICKS + walks * 2.0 / B.WALK_SPEED) / racks))
