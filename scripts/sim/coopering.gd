extends RefCounted
## The work of a cooperage. While someone is at work there, the casks in the stores near it
## are kept tight, so that less of the food in them rots, and rats get at less of it. The
## rest of the time its people split lumber into staves, for the ships to take home.

const B := preload("res://scripts/sim/balance.gd")
const Building := preload("res://scripts/sim/building.gd")
const Claims := preload("res://scripts/sim/claims.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Construction := preload("res://scripts/sim/construction.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Kitchens := preload("res://scripts/sim/kitchens.gd")
const Morale := preload("res://scripts/sim/morale.gd")
const Orders := preload("res://scripts/sim/orders.gd")
const Settler := preload("res://scripts/sim/settler.gd")
const Tasks := preload("res://scripts/sim/tasks.gd")
const Winter := preload("res://scripts/sim/winter.gd")


## Whether a store is close enough to a cooperage that covers `rect`.
static func reaches(rect: Rect2i, store: Building) -> bool:
	return store.is_food_store() and Vector2(store.rect().get_center()).distance_to(Vector2(rect.get_center())) <= B.COOPER_REACH


static func stores_near(sim: Colony, rect: Rect2i) -> Array[Building]:
	return sim.buildings.filter(func(each: Building) -> bool: return reaches(rect, each))


## Barrels of food in those.
static func barrels_near(sim: Colony, rect: Rect2i) -> int:
	var total := 0
	for store in stores_near(sim, rect):
		total += store.food()
	return total


## Whether there is anyone at a cooperage who can see to the casks.
static func is_kept(sim: Colony, house: Building) -> bool:
	return house.job() == Defs.Job.COOPER and sim.settlers.any(func(each: Settler) -> bool:
		return each.site == house.id and each.sick == 0 and not each.refuses
	)


## Whether the casks in a store are kept tight.
static func keeps_tight(sim: Colony, store: Building) -> bool:
	if store.fitted:  # A storekeeper has seen to it. See fittings.gd.
		return true
	return sim.buildings.any(func(house: Building) -> bool:
		return house.kind == Defs.COOPERAGE and reaches(house.rect(), store) and is_kept(sim, house)
	)


## Whether London wants more staves than there are.
static func wants_staves(sim: Colony) -> bool:
	return sim.staves < B.ORDER_STAVES and Orders.current(sim).has(Orders.Order.STAVES)


## Lumber that nobody will need to build with, or to burn before spring.
static func wood_to_spare(sim: Colony) -> int:
	return Construction.lumber_to_spare(sim) - Winter.until_spring(sim)


static func lacks_wood(sim: Colony, house: Building) -> bool:
	return (
		house.job() == Defs.Job.COOPER and wants_staves(sim) and house.amount(B.Good.TIMBER) == 0
		and sim.on_the_way(house, B.Good.TIMBER) == 0 and not sim.workers_at(house.id).is_empty()
	)


static func find_work(sim: Colony, settler: Settler, claims: Claims, house: Building) -> bool:
	var wood := house.amount(B.Good.TIMBER) + int(claims.inbound.get(Vector2i(house.id, B.Good.TIMBER), 0))
	if wants_staves(sim) and wood < B.LOW_FIREWOOD and wood_to_spare(sim) > 0 and Kitchens.fetch_wood(sim, settler, claims, house):
		return true
	return Tasks.start_at(sim, settler, Settler.Task.COOPER, house.id)


## A tick at the bench: on staves if any are wanted, or else on the casks.
static func work(sim: Colony, settler: Settler) -> void:
	var house := sim.building_by_id(settler.to_id)
	if wants_staves(sim) and house.amount(B.Good.TIMBER) > 0:
		house.making += settler.cooper_rate()
		if house.making >= B.STAVE_TICKS:
			house.making -= B.STAVE_TICKS
			house.add(B.Good.TIMBER, -1)
			sim.staves += 1
	Tasks.end_stint(settler, B.COOPER_STINT)


## About how many bundles of staves are made here in a week, with wood to make them of, and
## the time it takes to fetch that.
static func a_week(sim: Colony, house: Building) -> int:
	var walk := Kitchens.far_to(sim, house, [B.Good.TIMBER]) * 2.0 / B.LOAD[B.Good.TIMBER] / B.WALK_SPEED
	var made := 0.0
	for settler in sim.settlers:
		if settler.site == house.id and not settler.refuses:
			made += Morale.pace(sim, settler) / 100.0 / (B.STAVE_TICKS / float(settler.cooper_rate()) + walk)
	return roundi(made * 7 * B.TICKS_PER_DAY)
