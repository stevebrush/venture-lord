extends RefCounted
## The fishing spots along the shore, and the work of the fishing stages.

const Tally := preload("res://scripts/sim/tally.gd")
const B := preload("res://scripts/sim/balance.gd")
const Building := preload("res://scripts/sim/building.gd")
const Calendar := preload("res://scripts/sim/calendar.gd")
const Claims := preload("res://scripts/sim/claims.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Construction := preload("res://scripts/sim/construction.gd")
const Crews := preload("res://scripts/sim/crews.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Gifts := preload("res://scripts/sim/gifts.gd")
const Hauling := preload("res://scripts/sim/hauling.gd")
const Plenty := preload("res://scripts/sim/plenty.gd")
const Settler := preload("res://scripts/sim/settler.gd")
const Tasks := preload("res://scripts/sim/tasks.gd")
const WorldMap := preload("res://scripts/sim/world_map.gd")


## Those near the landing place are known from the start: the shore was the first thing
## anyone saw. Exploring finds the rest.
static func know_the_near(sim: Colony) -> void:
	for spot in sim.map.fish:
		if WorldMap.distance(spot, sim.map.landing) <= B.NEAR_SHORE:
			sim.map.known_fish[spot] = true


## Once a day, where people choose their own work: whoever has seen the water has seen the fish in it.
static func find_what_is_seen(sim: Colony) -> void:
	if not sim.picks_work:
		return
	var found := 0
	var last := Colony.NOWHERE
	for spot in sim.map.fish:
		if not sim.map.known_fish.has(spot) and sim.map.is_explored(spot):
			last = spot
			sim.map.known_fish[spot] = true
			found += 1
	if found > 0:
		sim.revision += 1
		if sim.day() > 1:  # What they saw from the ship is no news.
			sim.tell({"kind": "fish_found", "count": found}, last)


static func knows_fish(sim: Colony, spot: Vector2i) -> bool:
	return sim.unlock_all or sim.map.known_fish.has(spot)


enum Season { USUAL, RUN, NONE }


## Whether the sturgeon are running, or there are no fish for the winter.
static func season(sim: Colony) -> Season:
	if Plenty.sturgeon(sim, sim.day()).has(sim.day()):
		return Season.RUN
	return Season.NONE if Calendar.is_in_season(sim.day(), B.FISH_LEAVE, B.FISH_RETURN) else Season.USUAL


## Whether there is anything to catch at a stage's spot now.
static func can_catch(sim: Colony, dock: Building) -> bool:
	match season(sim):
		Season.RUN:
			return true
		Season.NONE:
			return false
	return sim.map.fish.get(dock.spot, 0) >= B.FISHED_OUT


## Once a day: word of the seasons as they come round.
static func tell_season(sim: Colony) -> void:
	var has_stage := sim.buildings.any(func(each: Building) -> bool: return each.kind == Defs.FISHING_STAGE and each.done)
	var run := Plenty.sturgeon(sim, sim.day())
	if sim.day() == run.from:
		sim.tell({"kind": "run_begins", "has_stage": has_stage, "size": run.size})
	elif has_stage and sim.picks_work and sim.day() == run.until:
		sim.tell({"kind": "run_ends"})
	elif has_stage and Calendar.is_on(sim.day(), B.FISH_LEAVE):
		sim.tell({"kind": "fish_leave"})
	elif has_stage and Calendar.is_on(sim.day(), B.FISH_RETURN):
		sim.tell({"kind": "fish_return"})


## How full a fishing stage's spot is, from 0 to 1.
static func fish_left(sim: Colony, dock: Building) -> float:
	return sim.map.fish.get(dock.spot, 0) / float(B.MOST_FISH)


## The fishing spot a stage would use if it stood here, or NOWHERE. It reaches out over
## the water from any side that is beside it.
## Only counts those that have been found, unless told to count them `all`. Where people choose their own work each has room for
## one landing, so those that have one are left out, unless `even_taken`.
static func spot_beside(sim: Colony, rect: Rect2i, all := false, even_taken := false) -> Vector2i:
	var taken: Dictionary[Vector2i, bool] = {}
	if sim.picks_work and not even_taken:
		for dock in sim.buildings:
			if dock.kind == Defs.FISHING_STAGE:
				taken[dock.spot] = true
	var best := Colony.NOWHERE
	var best_gap := INF
	for way in WorldMap.ORTHOGONAL:
		if not _has_water_beside(sim, rect, way):
			continue
		var reach := _beside(rect, way, B.STAGE_REACH, 1)
		for cell in sim.map.fish:
			if reach.has_point(cell) and not taken.has(cell) and (all or knows_fish(sim, cell)):
				var gap := WorldMap.distance(cell, cell.clamp(rect.position, rect.end - Vector2i.ONE))
				if gap < best_gap:
					best = cell
					best_gap = gap
	return best


static func is_by_the_water(sim: Colony, rect: Rect2i) -> bool:
	return WorldMap.ORTHOGONAL.any(func(way: Vector2i) -> bool: return _has_water_beside(sim, rect, way))


static func _has_water_beside(sim: Colony, rect: Rect2i, way: Vector2i) -> bool:
	return WorldMap.cells_in(_beside(rect, way, 1, 0)).any(func(cell: Vector2i) -> bool:
		return sim.map.in_bounds(cell) and sim.map.is_water(cell)
	)


## The cells along one side of an area, `deep` cells out from it, and `wider` than it at
## each end.
static func _beside(rect: Rect2i, way: Vector2i, deep: int, wider: int) -> Rect2i:
	var across := rect.grow_individual(0, wider, 0, wider) if way.x != 0 else rect.grow_individual(wider, 0, wider, 0)
	match way:
		Vector2i.RIGHT:
			return Rect2i(rect.end.x, across.position.y, deep, across.size.y)
		Vector2i.LEFT:
			return Rect2i(rect.position.x - deep, across.position.y, deep, across.size.y)
		Vector2i.DOWN:
			return Rect2i(across.position.x, rect.end.y, across.size.x, deep)
	return Rect2i(across.position.x, rect.position.y - deep, across.size.x, deep)


## Puts fishing spots along the shore, and some up the river, well apart, each where a
## stage could reach it.
static func stock_the_shore(sim: Colony, dice: RandomNumberGenerator) -> void:
	var near := 0
	var up_river := 0
	var far: Dictionary[Vector2i, int] = {}  ## How many each way, and how many times NEAR_SHORE off.
	for cell in _likely_spots(sim, dice):
		var gap := WorldMap.distance(cell, sim.map.landing)
		var is_near := gap <= B.NEAR_SHORE
		if sim.map.creek.has(cell):
			continue
		var is_river := sim.map.river.has(cell)
		if is_river and (is_near or up_river >= B.RIVER_SPOTS):
			continue
		if near >= B.NEAR_SPOTS and is_near:
			continue
		# As many each way, so that both are worth exploring, and some of them close.
		var stretch := int(gap / B.NEAR_SHORE)
		var part := Vector2i(int(sim.map.is_left(cell)), stretch)
		var most := B.FAR_SPOTS[clampi(stretch - 1, 0, B.FAR_SPOTS.size() - 1)]
		if not is_near and not is_river and int(far.get(part, 0)) >= most:
			continue
		if sim.map.fish.keys().any(func(other: Vector2i) -> bool: return WorldMap.distance(cell, other) < B.SPOTS_APART):
			continue
		sim.map.fish[cell] = B.MOST_FISH
		if not _can_be_reached(sim, cell):
			sim.map.fish.erase(cell)
		elif is_river:
			up_river += 1
		elif is_near:
			near += 1
		else:
			far[part] = far.get(part, 0) + 1


## Water a step out from the shore, in any order, but starting with somewhere in easy
## reach of the landing place.
static func _likely_spots(sim: Colony, dice: RandomNumberGenerator) -> Array[Vector2i]:
	var spots: Array[Vector2i] = []
	for cell in WorldMap.cells_in(WorldMap.WHOLE):
		if sim.map.is_water(cell) and not sim.map.is_walkable(cell) and WorldMap.ORTHOGONAL.any(func(way: Vector2i) -> bool:
			var shore := cell + way * 2
			return sim.map.in_bounds(shore) and not sim.map.is_water(shore) and sim.map.is_water(cell + way)
		):
			spots.append(cell)
	for i in range(spots.size() - 1, 0, -1):
		var other := dice.randi_range(0, i)
		var kept := spots[i]
		spots[i] = spots[other]
		spots[other] = kept
	for i in spots.size():
		var gap := WorldMap.distance(spots[i], sim.map.landing)
		if gap >= B.FIRST_SPOT.x and gap <= B.FIRST_SPOT.y:
			spots.push_front(spots[i])
			break
	return spots


static func _can_be_reached(sim: Colony, spot: Vector2i) -> bool:
	var size: Vector2i = Defs.DEFS[Defs.FISHING_STAGE]["size"]
	var around := Rect2i(spot, Vector2i.ONE).grow_individual(size.x + 2, size.y + 2, 2, 2)
	return WorldMap.cells_in(around).any(func(cell: Vector2i) -> bool:
		return Construction.placement_problem(sim, Defs.FISHING_STAGE, cell, true) == ""
	)


## Fishers carry their catch to a store once there is a load of it, or once there
## are no more fish to wait for, and otherwise fish.
static func find_fishing_work(sim: Colony, settler: Settler, claims: Claims, dock: Building) -> bool:
	var claimed: int = claims.stock.get(Vector2i(dock.id, B.Good.CATCH), 0)
	var caught := dock.amount(B.Good.CATCH) - claimed
	var can_fish := can_catch(sim, dock)
	if caught >= B.LOAD[B.Good.CATCH] or (caught > 0 and not can_fish):
		# To the closest storehouse with room, or else the landing place.
		var store := Hauling.closest_storehouse(sim, dock, claims, B.LOAD[B.Good.CATCH])
		if store == null:
			store = sim.buildings[0]
		return Hauling.start_haul(sim, settler, B.Good.CATCH, caught, dock.cell, dock.id, store.id)
	if can_fish and dock.room() > 0:
		return Tasks.start_at(sim, settler, Settler.Task.FISH, dock.id)
	return false


## How long one person takes over a barrel.
static func ticks_for_a_barrel(sim: Colony) -> int:
	var ticks := B.FISH_TICKS * 100 / (B.WEIR_CATCH if not sim.picks_work and Gifts.knows(sim, Gifts.Gift.WEIRS) else 100)
	var run := Plenty.sturgeon(sim, sim.day())
	return ticks * 100 / B.RUN_SIZES[run.size] if run.has(sim.day()) else ticks


## How many people with a net each of those at a stage is worth. See weirs.gd.
static func times(dock: Building) -> int:
	return B.WEIR_TIMES if dock.has_weir else 1


## Barrels so many people catch in a week, with nets.
static func a_week(sim: Colony, hands: float) -> float:
	return hands * 7.0 * B.TICKS_PER_DAY / ticks_for_a_barrel(sim)


## The most people who can go on fishing a spot for ever.
static func steady(sim: Colony) -> int:
	return int(B.FISH_A_WEEK * sim.plenty() / float(B.FISH) / a_week(sim, 1.0))


static func fish(sim: Colony, settler: Settler) -> void:
	var dock := sim.building_by_id(settler.to_id)
	if dock.room() <= 0 or not can_catch(sim, dock):
		settler.clear_task()
		return
	dock.making += times(dock)
	if dock.making >= ticks_for_a_barrel(sim):
		dock.making = 0
		if season(sim) != Season.RUN:
			sim.map.fish[dock.spot] -= B.FISH
		dock.add(B.Good.CATCH, 1)
		Tally.add(dock, Tally.What.CATCH)
		sim.barrels_caught += 1
		settler.clear_task()


## Once a day: a stage whose fish are gone sends its people home, once they have carried
## away what they caught, and doesn't ask for any until there are fish worth going after.
static func dismiss_if_fished_out(sim: Colony) -> void:
	var now := season(sim)
	for dock in sim.buildings:
		if dock.kind != Defs.FISHING_STAGE or not dock.done:
			continue
		var fish: int = sim.map.fish.get(dock.spot, 0)
		if dock.spent and (now == Season.RUN or now == Season.USUAL and fish >= B.FISH_BACK):
			dock.spent = false
		if dock.food() > 0 or can_catch(sim, dock):
			continue
		dock.spent = true
		if not sim.workers_at(dock.id).is_empty():
			Crews.free_people(sim, sim.workers_at(dock.id))
			dock.closed = false  # It was not the player who sent them home.
			if now == Season.USUAL:  # Everyone knows that there are none in winter.
				sim.tell({"kind": "fished_out", "name": dock.title()}, dock)
