extends RefCounted
## The fishing spots along the shore, and the work of the fishing stages.

const B := preload("res://scripts/sim/balance.gd")
const Building := preload("res://scripts/sim/building.gd")
const Claims := preload("res://scripts/sim/claims.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Construction := preload("res://scripts/sim/construction.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Hauling := preload("res://scripts/sim/hauling.gd")
const Settler := preload("res://scripts/sim/settler.gd")
const Tasks := preload("res://scripts/sim/tasks.gd")
const WorldMap := preload("res://scripts/sim/world_map.gd")


static func knows_fish(sim: Colony, spot: Vector2i) -> bool:
	return sim.unlock_all or sim.map.known_fish.has(spot)


## How full a fishing stage's spot is, from 0 to 1.
static func fish_left(sim: Colony, dock: Building) -> float:
	return sim.map.fish.get(dock.spot, 0) / float(B.MOST_FISH)


## The fishing spot a stage would use if it stood here, or NOWHERE.
## Only counts those that have been found, unless told to count them `all`.
static func spot_beside(sim: Colony, rect: Rect2i, all := false) -> Vector2i:
	var reach := Rect2i(rect.end.x, rect.position.y - 1, 3, rect.size.y + 2)
	var middle := Vector2i(rect.end.x, rect.position.y)
	var best := Colony.NOWHERE
	for cell in sim.map.fish:
		if reach.has_point(cell) and (all or knows_fish(sim, cell)):
			if best == Colony.NOWHERE or WorldMap.distance(cell, middle) < WorldMap.distance(best, middle):
				best = cell
	return best


## Puts fishing spots along the shore, well apart, each where a stage could reach
## it.
static func stock_the_shore(sim: Colony) -> void:
	var size: Vector2i = Defs.DEFS[Defs.FISHING_STAGE]["size"]
	var rows: Array[int] = []
	for y in range(1, WorldMap.SIZE - 2):
		rows.insert(sim.rng.randi_range(0, rows.size()), y)
	# The first is always in easy reach of the landing place.
	rows.push_front(sim.map.landing.y + (6 if sim.rng.randf() < 0.5 else -6))
	var near := 0
	var far: Dictionary[bool, int] = {}
	for y in rows:
		var is_near := absi(y - sim.map.landing.y) <= B.NEAR_SHORE
		if near >= B.NEAR_SPOTS and is_near:
			continue
		# Half of the far ones are each way, so that both are worth exploring.
		var is_north := y < sim.map.landing.y
		if not is_near and int(far.get(is_north, 0)) >= B.FAR_SPOTS / 2:
			continue
		if sim.map.fish.keys().any(func(cell: Vector2i) -> bool: return absi(cell.y - y) < B.SPOTS_APART):
			continue
		var shore := 0
		while shore < WorldMap.SIZE and not sim.map.is_water(Vector2i(shore, y)):
			shore += 1
		var cell := Vector2i(shore + 1, y)
		if not sim.map.in_bounds(cell) or not sim.map.is_water(cell):
			continue
		sim.map.fish[cell] = B.MOST_FISH
		var reached := false
		for x in range(cell.x - size.x - 2, cell.x):
			for top in range(y - size.y, y + 2):
				if Construction.placement_problem(sim, Defs.FISHING_STAGE, Vector2i(x, top), true) == "":
					reached = true
		if not reached:
			sim.map.fish.erase(cell)
		elif is_near:
			near += 1
		else:
			far[is_north] = far.get(is_north, 0) + 1


static func is_by_the_water(sim: Colony, rect: Rect2i) -> bool:
	for y in range(rect.position.y, rect.end.y):
		var beside := Vector2i(rect.end.x, y)
		if sim.map.in_bounds(beside) and sim.map.is_water(beside):
			return true
	return false


## Fishers carry their catch to a store once there is a load of it, or once there
## are no more fish to wait for, and otherwise fish.
static func find_fishing_work(sim: Colony, settler: Settler, claims: Claims, dock: Building) -> bool:
	var claimed: int = claims.stock.get(Vector2i(dock.id, B.Good.FOOD), 0)
	var caught := dock.amount(B.Good.FOOD) - claimed
	var can_fish: bool = sim.map.fish.get(dock.spot, 0) >= B.FISH
	if caught >= B.LOAD[B.Good.FOOD] or (caught > 0 and not can_fish):
		# To the closest storehouse with room, or else the landing place.
		var store := Hauling.closest_storehouse(sim, dock, claims, B.LOAD[B.Good.FOOD])
		if store == null:
			store = sim.buildings[0]
		return Hauling.start_haul(sim, settler, B.Good.FOOD, caught, dock.cell, dock.id, store.id)
	if can_fish and dock.food_room() > 0:
		return Tasks.start_at(sim, settler, Settler.Task.FISH, dock.id)
	return false


static func fish(sim: Colony, settler: Settler) -> void:
	var dock := sim.building_by_id(settler.to_id)
	if dock.food_room() <= 0 or sim.map.fish.get(dock.spot, 0) < B.FISH:
		settler.clear_task()
		return
	dock.making += 1
	if dock.making >= B.FISH_TICKS:
		dock.making = 0
		sim.map.fish[dock.spot] -= B.FISH
		dock.add(B.Good.FOOD, 1)
		sim.barrels_caught += 1
		settler.clear_task()
