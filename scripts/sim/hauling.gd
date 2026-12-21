extends RefCounted
## Goods being moved: fetching and carrying, piles on the ground, and moving barrels
## from one store to another. Whoever needs something fetches it, and whoever makes
## something carries it in.

const B := preload("res://scripts/sim/balance.gd")
const Building := preload("res://scripts/sim/building.gd")
const Claims := preload("res://scripts/sim/claims.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Crews := preload("res://scripts/sim/crews.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Farming := preload("res://scripts/sim/farming.gd")
const Settler := preload("res://scripts/sim/settler.gd")
const Tasks := preload("res://scripts/sim/tasks.gd")
const Water := preload("res://scripts/sim/water.gd")
const WorldMap := preload("res://scripts/sim/world_map.gd")


## Everything in a storehouse, seed corn included.
static func barrels_inside(store: Building) -> int:
	return store.food() + store.amount(B.Good.SEED)


static func tools_inside(store: Building) -> int:
	var total := 0
	for tool in B.TOOLS:
		total += store.amount(tool)
	return total


## Barrels of fresh food at the landing place that there is room for in a storehouse.
static func barrels_to_move(sim: Colony) -> int:
	var room := 0
	for building in sim.buildings:
		if building.job() == Defs.Job.NONE and building.is_food_store():
			room += building.food_room()
	return mini(room, sim.buildings[0].fresh())


static func empty_store(sim: Colony, id: int, on: bool) -> String:
	var store := sim.building_by_id(id)
	if store == null or not store.done or store.kind != Defs.STOREHOUSE:
		return "Only storehouses can be emptied."
	if not on:
		Crews.release(sim, store)
	store.emptying = on
	sim.revision += 1
	return ""


## Barrels of anything to eat that people are bringing to a building.
static func food_coming(building: Building, claims: Claims) -> int:
	var total := 0
	for good in B.FOODS:
		total += claims.inbound.get(Vector2i(building.id, good), 0)
	return total


## Something to eat for a kitchen, or seed for a field: any that was dropped, or
## else from the closest storehouse or the landing place. Seed can also come
## straight from the trading post.
static func fetch(
	sim: Colony, settler: Settler, claims: Claims, to: Building, good: B.Good, room: int
) -> bool:
	var pile := nearest_pile(sim, settler, claims, good)
	if pile != Colony.NOWHERE:
		var key := Vector3i(pile.x, pile.y, good)
		var count := mini(room, sim.piles[key] - claims.piles.get(key, 0))
		return start_haul(sim, settler, good, count, pile, Settler.FROM_GROUND, to.id)
	var best: Building = null
	var best_count := 0
	for source in sim.buildings:
		if not source.is_food_store() and not (to.is_field() and Farming.has_seed(source)):
			continue
		var claimed: int = claims.stock.get(Vector2i(source.id, good), 0)
		var count := source.amount(good) - claimed
		if count <= 0:
			continue
		var gap := WorldMap.distance(source.cell, to.cell)
		if best == null or gap < WorldMap.distance(best.cell, to.cell):
			best = source
			best_count = count
	if best == null:
		return false
	return start_haul(
		sim, settler, good, mini(room, best_count), best.cell, best.id, to.id
	)


## The closest storehouse to a building with room for at least this many more
## barrels, or null.
static func closest_storehouse(sim: Colony, from: Building, claims: Claims, least: int) -> Building:
	var best: Building = null
	for store in sim.buildings:
		if store.job() != Defs.Job.NONE or not store.is_food_store():
			continue
		if store.food_room() - food_coming(store, claims) < least:
			continue
		var gap := WorldMap.distance(store.cell, from.cell)
		if best == null or gap < WorldMap.distance(best.cell, from.cell):
			best = store
	return best


## The closest pile of something that nobody is fetching yet.
static func nearest_pile(sim: Colony, settler: Settler, claims: Claims, good: int) -> Vector2i:
	var here := settler.cell()
	var best := Colony.NOWHERE
	var best_gap := INF
	for key in sim.piles:
		if key.z != good or sim.piles[key] <= claims.piles.get(key, 0):
			continue
		var cell := Vector2i(key.x, key.y)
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


## Takes barrels from the landing place, or from a storehouse that is being emptied,
## to the closest storehouse with room. What there is no room for goes from a
## storehouse to the landing place. Tools go the same way, after the food. Bad food is
## left on the beach. Once there is nothing left that someone isn't already seeing to,
## they are done.
static func find_moving_work(sim: Colony, settler: Settler, claims: Claims, from: Building) -> bool:
	var good := B.Good.FOOD
	var count := 0
	var goods := B.FOODS + [B.Good.SEED] if from.emptying else B.FRESH.duplicate()
	goods.append_array(B.TOOLS)
	for each: B.Good in goods:
		if count <= 0:
			good = each
			count = from.amount(each) - int(claims.stock.get(Vector2i(from.id, each), 0))
	var takes_room := good in B.FOODS
	var store := closest_storehouse(sim, from, claims, int(takes_room))
	if store == null and from.emptying:
		store = sim.buildings[0]
	if count <= 0 or store == null:
		Crews.send_home(settler)
		return false
	if takes_room:
		count = mini(count, store.food_room() - food_coming(store, claims))
	return start_haul(sim, settler, good, count, from.cell, from.id, store.id)


## Sends someone to fetch up to `count`, or as much as one person can carry.
static func start_haul(
	sim: Colony, settler: Settler, good: int, count: int, from: Vector2i, from_id: int, to_id: int
) -> bool:
	settler.clear_task()
	settler.task = Settler.Task.HAUL
	settler.good = good as B.Good
	settler.load = mini(count, B.LOAD[good])
	settler.target = from
	settler.from_id = from_id
	settler.to_id = to_id
	return Tasks.set_off(sim, settler)


## Called on reaching either end of a haul.
static func haul(sim: Colony, settler: Settler) -> void:
	if settler.carrying == B.Good.NONE:
		if settler.good == B.Good.WATER:  # There is always more where it came from.
			var well := sim.building_by_id(settler.from_id)
			settler.water = Water.well_water(sim, well) if well != null else Water.shore_water(sim)
		elif settler.from_id == Settler.FROM_GROUND:
			_take_from_pile(sim, Vector3i(settler.target.x, settler.target.y, settler.good), settler.load)
		else:
			sim.building_by_id(settler.from_id).add(settler.good, -settler.load)
		if settler.to_id == Settler.TO_HAND:
			settler.tool = settler.good
			settler.clear_task()
			return
		settler.carrying = settler.good
		Tasks.set_off(sim, settler)
		return
	var building := sim.building_by_id(settler.to_id)
	if settler.carrying == B.Good.WATER:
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
	var key := Vector3i(cell.x, cell.y, good)
	sim.piles[key] = sim.piles.get(key, 0) + count
	sim.revision += 1


static func _take_from_pile(sim: Colony, key: Vector3i, count: int) -> void:
	sim.piles[key] -= count
	if sim.piles[key] <= 0:
		sim.piles.erase(key)
	sim.revision += 1
