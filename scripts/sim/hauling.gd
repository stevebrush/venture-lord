extends RefCounted
## Goods being moved: fetching and carrying, piles on the ground, and moving barrels
## from one store to another. Whoever needs something fetches it, and whoever makes
## something carries it in.

const B := preload("res://scripts/sim/balance.gd")
const Building := preload("res://scripts/sim/building.gd")
const Carts := preload("res://scripts/sim/carts.gd")
const Claims := preload("res://scripts/sim/claims.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Crews := preload("res://scripts/sim/crews.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Kitchens := preload("res://scripts/sim/kitchens.gd")
const Dismantling := preload("res://scripts/sim/dismantling.gd")
const Outposts := preload("res://scripts/sim/outposts.gd")
const Rats := preload("res://scripts/sim/rats.gd")
const Repairs := preload("res://scripts/sim/repairs.gd")
const Settler := preload("res://scripts/sim/settler.gd")
const Smoking := preload("res://scripts/sim/smoking.gd")
const Tasks := preload("res://scripts/sim/tasks.gd")
const Water := preload("res://scripts/sim/water.gd")
const WaterHouse := preload("res://scripts/sim/water_house.gd")
const WorldMap := preload("res://scripts/sim/world_map.gd")

## What people move from one store to another, in the order they take it. Where there isn't
## room for everything, it is the barrels that have gone bad that stay behind.
const MOVED: Array[B.Good] = [B.Good.CATCH, B.Good.VEGETABLES, B.Good.FOOD, B.Good.CORN, B.Good.WHEAT, B.Good.SEED, B.Good.AXE, B.Good.HOOKS, B.Good.MUSKET, B.Good.BAD_CATCH, B.Good.BAD, B.Good.BAD_CORN]


## The barrels (x) and the tools (y) at the landing place, or at an outpost, that there is
## room for in a storehouse.
static func to_move(sim: Colony, from: Building = sim.buildings[0]) -> Vector2i:
	var room := _room_in_storehouses(sim)
	var count := Vector2i.ZERO
	for good in MOVED:
		var fits := mini(room, from.amount(good))
		room -= fits
		count += Vector2i(0, fits) if good in B.TOOLS else Vector2i(fits, 0)
	return count


## How many of those barrels are fresh food, which won't keep where it is.
static func fresh_to_move(sim: Colony, from: Building = sim.buildings[0]) -> int:
	return mini(_room_in_storehouses(sim), from.fresh())


## Whether food is lying at the landing place with no storehouse to take it to.
static func needs_a_storehouse(sim: Colony) -> bool:
	return sim.buildings[0].fresh() >= B.LOAD[B.Good.FOOD] and _room_in_storehouses(sim) == 0


## Whether food is left at the landing place, with a storehouse standing and nobody carrying
## it there. The sign for it waits until there is one.
static func is_left_out(sim: Colony) -> bool:
	var landing := sim.buildings[0]
	return (
		landing.fresh() >= B.LOAD[B.Good.FOOD] and sim.workers_at(landing.id).is_empty()
		and sim.buildings.any(func(each: Building) -> bool: return each.kind == Defs.STOREHOUSE and each.done and not each.emptying)
	)


## Puts away what a party or a trader brought: in the storehouses with room, the closest
## to a place first, and only what doesn't fit at the landing place.
static func take_in(sim: Colony, good: B.Good, count: int, near: Vector2i) -> void:
	var stores := sim.buildings.filter(func(each: Building) -> bool: return each.kind == Defs.STOREHOUSE and each.done and not each.emptying)
	stores.sort_custom(func(a: Building, b: Building) -> bool:
		var gaps := [_how_far(sim, a, near), _how_far(sim, b, near)]
		return gaps[0] < gaps[1] or (gaps[0] == gaps[1] and a.id < b.id)
	)
	var claims := Claims.of(sim)
	for store: Building in stores:
		var fits := clampi(store.room() - goods_coming(store, claims), 0, maxi(0, count))
		if fits > 0:
			store.add(good, fits)
			count -= fits
	if count > 0:
		sim.buildings[0].add(good, count)


## How far a store is to take something. With rats about, fuller ones count as farther off.
static func _how_far(sim: Colony, store: Building, from: Vector2i) -> float:
	return WorldMap.distance(store.cell, from) + (store.food() / B.RATS_SHUN if Rats.are_ashore(sim) else 0)


static func _room_in_storehouses(sim: Colony) -> int:
	var room := 0
	for building in sim.buildings:
		if building.job() == Defs.Job.NONE and building.is_food_store():
			room += maxi(0, building.room())
	return room


## How many things more people could move from a place, besides what is seen to already.
static func left_to_fetch(sim: Colony, from: Building) -> int:
	var claims := Claims.of(sim)
	var left := from.slots_taken()
	for good in MOVED:
		left -= int(claims.stock.get(Vector2i(from.id, good), 0))
	if not from.emptying:  # What there is no room for stays.
		var room := 0
		for building in sim.buildings:
			if building.job() == Defs.Job.NONE and building.is_food_store():
				room += maxi(0, building.room() - goods_coming(building, claims))
		left = mini(left, room)
	return maxi(0, left)


static func empty_store(sim: Colony, id: int, on: bool) -> String:
	var store := sim.building_by_id(id)
	if store == null or not store.done or store.kind != Defs.STOREHOUSE:
		return "Only storehouses can be emptied."
	if not on:
		Crews.release(sim, store)
	store.emptying = on
	sim.revision += 1
	return ""


## Barrels and tools that people are bringing to a building.
static func goods_coming(building: Building, claims: Claims) -> int:
	var total := 0
	for good in B.SLOTTED:
		total += claims.inbound.get(Vector2i(building.id, good), 0)
	return total


## Something to eat for a kitchen, or seed for a field: any that was dropped, or
## else from the closest storehouse or the landing place.
static func fetch(
	sim: Colony, settler: Settler, claims: Claims, to: Building, good: B.Good, room: int
) -> bool:
	var pile := nearest_pile(sim, settler, claims, good)
	if pile != Colony.NOWHERE:
		var key := Vector3i(pile.x, pile.y, good)
		var count := mini(room, sim.piles[key] - claims.piles.get(key, 0))
		return start_haul(sim, settler, good, count, pile, Settler.FROM_GROUND, to.id)
	var best: Building = null
	var best_gap := INF
	var best_count := 0
	for source in sim.buildings:
		if not source.is_food_store():
			continue
		var claimed: int = claims.stock.get(Vector2i(source.id, good), 0)
		var count := source.amount(good) - claimed
		if count <= 0:
			continue
		var gap := WorldMap.distance(source.cell, to.cell)
		if gap < best_gap:
			best = source
			best_gap = gap
			best_count = count
	if best == null:
		return false
	return start_haul(
		sim, settler, good, mini(room, best_count), best.cell, best.id, to.id
	)


## The closest storehouse to a building with at least this many slots free, or null. What is
## caught or grown near an outpost goes there, until there is a storehouse near it too.
static func closest_storehouse(sim: Colony, from: Building, claims: Claims, least: int) -> Building:
	var best: Building = null
	for store in sim.buildings:
		if store.job() != Defs.Job.NONE or not store.is_food_store():
			continue
		if store.room() - goods_coming(store, claims) < least:
			continue
		if best == null or _how_far(sim, store, from.cell) < _how_far(sim, best, from.cell):
			best = store
	var post := Outposts.near(sim, from)
	if from.job() == Defs.Job.MOVE or post == null or not post.done or post.room() - goods_coming(post, claims) < least:
		return best
	if best == null:
		return post
	var is_closer := WorldMap.distance(best.cell, from.cell) <= WorldMap.distance(post.cell, from.cell)
	return best if is_closer or Outposts.near(sim, best) == post else post


## The closest pile of something that nobody is fetching yet.
static func nearest_pile(sim: Colony, settler: Settler, claims: Claims, good: int, but: Dictionary[Vector2i, bool] = {}) -> Vector2i:
	var here := settler.cell()
	var best := Colony.NOWHERE
	var best_gap := INF
	for key in sim.piles:
		if key.z != good or sim.piles[key] <= claims.piles.get(key, 0):
			continue
		var cell := Vector2i(key.x, key.y)
		if but.has(cell):
			continue
		var gap := WorldMap.distance(here, cell)
		if gap < best_gap or (gap == best_gap and cell < best):
			if sim.map.reachable(here, cell):
				best = cell
				best_gap = gap
	return best


## Brings up to `wanted` loads from the store that is the shortest walk, or from
## where they lie if none has any.
static func fetch_timber(sim: Colony, settler: Settler, claims: Claims, to: Building, wanted: int) -> bool:
	var best: Building = null
	var best_score := INF
	var best_count := 0
	for store in sim.buildings:
		var claimed: int = claims.stock.get(Vector2i(store.id, B.Good.TIMBER), 0)
		var count := store.amount(B.Good.TIMBER) - claimed
		if not store.keeps(B.Good.TIMBER) or count <= 0:
			continue
		var score := WorldMap.distance(settler.cell(), store.cell)
		score += WorldMap.distance(store.cell, to.cell)
		if score < best_score:
			best = store
			best_score = score
			best_count = count
	if best != null:
		return start_haul(
			sim, settler, B.Good.TIMBER, mini(wanted, best_count), best.cell, best.id, to.id
		)
	var pile := nearest_pile(sim, settler, claims, B.Good.TIMBER)
	if pile == Colony.NOWHERE:
		return false
	var key := Vector3i(pile.x, pile.y, B.Good.TIMBER)
	var lying := sim.piles[key] - int(claims.piles.get(key, 0))
	return start_haul(
		sim, settler, B.Good.TIMBER, mini(wanted, lying), pile, Settler.FROM_GROUND, to.id
	)


## Where people choose their own work, those with nothing to do carry food from the fullest storehouse to the emptiest once
## there are rats, as fewer live where there is less to eat.
static func even_out(sim: Colony, settler: Settler) -> bool:
	if not sim.picks_work or not Rats.are_ashore(sim) or settler.site != 0 or settler.sick > 0:
		return false
	var full: Building = null
	var empty: Building = null
	var most := 0
	var least := 0
	var eveners := 0
	for each in sim.settlers:
		eveners += int(each.site == 0 and each.task == Settler.Task.HAUL)
	if eveners >= B.EVENERS:
		return false
	var claims := Claims.of(sim)
	var stores := sim.buildings.filter(func(each: Building) -> bool: return each.kind == Defs.STOREHOUSE and each.done and not each.is_shut() and not each.emptying and not each.dismantling)
	for store: Building in stores:
		var food := store.food() - _leaving(store, claims)
		if full == null or food > most:
			full = store
			most = food
	for store: Building in stores:
		var food := store.food() + goods_coming(store, claims)
		if store != full and store.room() > goods_coming(store, claims) and WorldMap.distance(store.cell, full.cell) <= B.EVEN_WITHIN and (empty == null or food < least):
			empty = store
			least = food
	if empty == null or most - least < B.EVEN_OUT or WorldMap.distance(settler.cell(), full.cell) > B.EVEN_WITHIN:
		return false
	var good := B.Good.NONE
	var count := 0
	for each in Rats.EATEN:
		var there := full.amount(each) - int(claims.stock.get(Vector2i(full.id, each), 0))
		if there > count:
			good = each
			count = there
	return count > 0 and start_haul(sim, settler, good, count, full.cell, full.id, empty.id)


## Barrels of food that people are on their way to take from a store.
static func _leaving(store: Building, claims: Claims) -> int:
	var total := 0
	for good in Rats.EATEN:
		total += int(claims.stock.get(Vector2i(store.id, good), 0))
	return total


## Takes everything from the landing place, an outpost or a storehouse that is being emptied,
## to the closest storehouse with room. What there is no room for goes from a
## storehouse to the landing place. Once there is nothing left that someone isn't already
## seeing to, they are done.
static func find_moving_work(sim: Colony, settler: Settler, claims: Claims, from: Building) -> bool:
	var good := B.Good.FOOD
	var count := 0
	for each in MOVED:
		if count <= 0:
			good = each
			count = from.amount(each) - int(claims.stock.get(Vector2i(from.id, each), 0))
	var store := closest_storehouse(sim, from, claims, 1)
	if store == null and from.emptying:
		store = sim.buildings[0]
	if count <= 0 or store == null:
		Crews.send_home(sim, settler)
		return false
	count = mini(count, store.room() - goods_coming(store, claims))
	return start_haul(sim, settler, good, count, from.cell, from.id, store.id)


## Sends someone to fetch up to `count`, or as much as one person can carry.
static func start_haul(
	sim: Colony, settler: Settler, good: int, count: int, from: Vector2i, from_id: int, to_id: int
) -> bool:
	settler.clear_task()
	settler.task = Settler.Task.HAUL
	settler.good = good as B.Good
	var most := Carts.HOLDS if good == B.Good.TIMBER and Carts.has_one(sim, settler) else Smoking.load_size(sim, settler, good)
	settler.load = mini(count, most)
	settler.target = from
	settler.from_id = from_id
	settler.to_id = to_id
	return Tasks.set_off(sim, settler)


## Called on reaching either end of a haul.
static func haul(sim: Colony, settler: Settler) -> void:
	if settler.carrying == B.Good.NONE:
		var source: Building = null
		if settler.good == B.Good.WATER:  # There is always more where it came from, but for a water house.
			var well := sim.building_by_id(settler.from_id)
			if WaterHouse.is_one(well):
				settler.load = mini(settler.load, well.amount(B.Good.WATER))
				if settler.load <= 0:
					settler.clear_task()
					return
				settler.water = WaterHouse.quality(well)
				WaterHouse.draw(well, settler.load)
			else:
				settler.water = Water.well_water(sim, well) if well != null else Water.water_at(sim, settler.cell())
			WaterHouse.eat_on_the_way(sim, settler)
		elif settler.from_id == Settler.FROM_GROUND:
			_take_from_pile(sim, Vector3i(settler.target.x, settler.target.y, settler.good), settler.load)
		else:
			source = sim.building_by_id(settler.from_id)
			settler.load = mini(settler.load, source.amount(settler.good))  # A thief may have been there first.
			if settler.load <= 0:
				settler.clear_task()
				return
			source.add(settler.good, -settler.load)
		if settler.to_id == Settler.TO_HAND:
			settler.tool = settler.good
			settler.clear_task()
		else:
			settler.carrying = settler.good
			Tasks.set_off(sim, settler)
		if source != null and source.dismantling:
			Dismantling.remove_if_clear(sim, source)
		elif source != null and source.is_ruin():
			Repairs.begin_again(sim, source)
		return
	var building := sim.building_by_id(settler.to_id)
	if Repairs.is_carrying_to(sim, settler, building):
		Repairs.bring(sim, settler, building)
		return
	if settler.carrying == B.Good.WATER:
		if sim.picks_work and building.job() == Defs.Job.COOK and not Kitchens.pour(sim, building, settler.water):
			settler.load = 0
		building.foul += settler.load * settler.water
	if building.done:
		building.add(settler.carrying, settler.load)
	else:
		building.delivered += settler.load
	settler.carrying = B.Good.NONE
	settler.clear_task()


## Nothing left on a site may be shut in under the building.
static func move_piles_off(sim: Colony, site: Building) -> void:
	for key: Vector3i in sim.piles.keys():
		if not site.rect().has_point(Vector2i(key.x, key.y)):
			continue
		var beside := sim.map.cells_beside(site.rect())
		var to := beside[0]
		for spot in beside:
			if sim.building_at(spot) == null:
				to = spot
				break
		var count := sim.piles[key]
		sim.piles.erase(key)
		add_pile(sim, to, key.z, count)
		call_off_fetching(sim, key)


## Anyone on their way to fetch from this pile needs something else to do.
static func call_off_fetching(sim: Colony, key: Vector3i) -> void:
	for settler in sim.settlers:
		if (
			settler.task == Settler.Task.HAUL
			and settler.carrying == B.Good.NONE
			and settler.from_id == Settler.FROM_GROUND
			and settler.target == Vector2i(key.x, key.y)
			and settler.good == key.z
		):
			Tasks.give_up(sim, settler)


static func add_pile(sim: Colony, cell: Vector2i, good: int, count: int) -> void:
	if count <= 0:
		return
	var key := Vector3i(cell.x, cell.y, good)
	sim.piles[key] = sim.piles.get(key, 0) + count
	sim.revision += 1


static func _take_from_pile(sim: Colony, key: Vector3i, count: int) -> void:
	sim.piles[key] -= count
	if sim.piles[key] <= 0:
		sim.piles.erase(key)
	sim.revision += 1
