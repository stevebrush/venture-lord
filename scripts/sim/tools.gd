extends RefCounted
## Axes, fish hooks and muskets. They are kept in storehouses, or at the landing place, and there
## is one for each person whose work needs it. People fetch theirs before they begin, even
## before they build the place, so that they needn't go back for it. They keep it by them while they have the job, and take it back when they leave.

const B := preload("res://scripts/sim/balance.gd")
const Building := preload("res://scripts/sim/building.gd")
const Crews := preload("res://scripts/sim/crews.gd")
const Claims := preload("res://scripts/sim/claims.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Hauling := preload("res://scripts/sim/hauling.gd")
const Settler := preload("res://scripts/sim/settler.gd")
const Tasks := preload("res://scripts/sim/tasks.gd")
const WorldMap := preload("res://scripts/sim/world_map.gd")


## What each person needs to work at a building, or NONE. Anyone can take one down. Nobody needs any where people
## choose their own work: see choosing.gd.
static func needed_at(sim: Colony, building: Building) -> B.Good:
	return B.Good.NONE if building.dismantling or sim.picks_work else building.def().get("tool", B.Good.NONE)


## Every one the colony has: in store, lying about, being carried or in someone's hands.
static func total(sim: Colony, tool: B.Good) -> int:
	var count := sim.total_on_ground(tool) + sim.total_carried(tool)
	for building in sim.buildings:
		count += building.amount(tool)
	for settler in sim.settlers:
		count += int(settler.tool == tool)
	return count


## How many aren't spoken for by people at other buildings.
static func spare(sim: Colony, tool: B.Good, building: Building = null) -> int:
	var count := total(sim, tool)
	for other in sim.buildings:
		if needed_at(sim, other) == tool and other != building:
			count -= sim.workers_at(other.id).size()
	return count


## How many could be handed over now: free, in store, and nobody on their way for them.
static func to_give(sim: Colony, tool: B.Good) -> int:
	var claims := Claims.of(sim)
	var count := 0
	for store in sim.buildings:
		count += _unclaimed(store, tool, claims)
	return clampi(spare(sim, tool), 0, count)


## How many could be handed over if people had to leave their work for it: every one but those
## that parties have with them.
static func at_hand(sim: Colony, tool: B.Good) -> int:
	var count := total(sim, tool)
	for settler in sim.settlers:
		if settler.site < 0:
			count -= int(settler.tool == tool) + (settler.load if settler.carrying == tool else 0)
	return count


## How many could be handed over before anyone had to leave their work, wherever they are.
static func can_spare(sim: Colony, tool: B.Good) -> int:
	return clampi(spare(sim, tool), 0, at_hand(sim, tool))


## Everyone at home with one in their hands, those who don't need it first.
static func _holders(sim: Colony, tool: B.Good) -> Array[Settler]:
	var found := sim.settlers.filter(func(each: Settler) -> bool: return each.tool == tool and each.site >= 0)
	found.sort_custom(func(a: Settler, b: Settler) -> bool:
		var spared := [_needs(sim, a, tool), _needs(sim, b, tool)]
		return int(spared[0]) < int(spared[1]) or spared[0] == spared[1] and a.id > b.id
	)
	return found


static func _needs(sim: Colony, settler: Settler, tool: B.Good) -> bool:
	var site := sim.building_by_id(settler.site)
	return site != null and needed_at(sim, site) == tool


## Takes this many: out of the stores first, then those that nobody needs, wherever they are, and
## then out of people's hands. Whoever is left with none to work with goes home.
static func hand_over(sim: Colony, tool: B.Good, count: int) -> void:
	count -= _take_stored(sim, tool, count)
	for settler in _holders(sim, tool):
		if count > 0 and not _needs(sim, settler, tool):
			settler.tool = B.Good.NONE
			count -= 1
	if count > 0:
		count -= _take_moving(sim, tool, count)
		count -= _take_stored(sim, tool, count)
		count -= _take_lying(sim, tool, count)
	for settler: Settler in _holders(sim, tool).slice(0, count):
		settler.tool = B.Good.NONE
		if _needs(sim, settler, tool):
			Crews.send_home(sim, settler)
	while spare(sim, tool) < 0:
		var short := sim.settlers.filter(func(each: Settler) -> bool: return _needs(sim, each, tool))
		short.sort_custom(func(a: Settler, b: Settler) -> bool:
			return int(a.tool == tool) < int(b.tool == tool) or (a.tool == tool) == (b.tool == tool) and a.id > b.id
		)
		Crews.send_home(sim, short[0])
	sim.revision += 1


static func _take_stored(sim: Colony, tool: B.Good, wanted: int) -> int:
	var claims := Claims.of(sim)
	var taken := 0
	for store in sim.buildings:
		var some := mini(wanted - taken, _unclaimed(store, tool, claims))
		store.add(tool, -some)
		taken += some
	return taken


## From whoever is carrying them to a store. Those still on their way to fetch some are stopped,
## so that these can be had from where they lie.
static func _take_moving(sim: Colony, tool: B.Good, wanted: int) -> int:
	var taken := 0
	for settler in sim.settlers:
		if settler.task != Settler.Task.HAUL or settler.good != tool or settler.to_id == Settler.TO_HAND or settler.site < 0:
			continue
		if settler.carrying == tool:
			var some := mini(wanted - taken, settler.load)
			settler.load -= some
			taken += some
			if settler.load > 0:
				continue
			settler.carrying = B.Good.NONE
		settler.clear_task()
	return taken


static func _take_lying(sim: Colony, tool: B.Good, wanted: int) -> int:
	var claims := Claims.of(sim)
	var taken := 0
	for key: Vector3i in sim.piles.keys():
		if key.z != tool:
			continue
		var some := clampi(sim.piles[key] - int(claims.piles.get(key, 0)), 0, wanted - taken)
		taken += some
		sim.piles[key] -= some
		if sim.piles[key] == 0:
			sim.piles.erase(key)
	return taken


## Has someone put away a tool they don't need, or fetch the one they do. Returns false
## if they have what they should.
static func see_to(sim: Colony, settler: Settler) -> bool:
	var site := sim.building_by_id(settler.site)
	var wanted := needed_at(sim, site) if site != null else B.Good.NONE
	if settler.tool == wanted:
		return false
	if settler.tool != B.Good.NONE:
		return _put_away(sim, settler)
	if _fetch(sim, settler, wanted):
		return true
	if not site.done:
		return false  # They can build it without.
	settler.clear_task()
	settler.wait = B.RETRY_TICKS
	return true


## Leaves whatever someone is holding where they stand.
static func drop(sim: Colony, settler: Settler) -> void:
	if settler.tool != B.Good.NONE:
		Hauling.add_pile(sim, settler.cell(), settler.tool, 1)
		settler.tool = B.Good.NONE


static func _put_away(sim: Colony, settler: Settler) -> bool:
	settler.clear_task()
	var claims := Claims.of(sim)
	var store := sim.buildings[0]  # Unless a storehouse has a slot free.
	var is_inside := false
	for each in sim.buildings:
		if each.kind != Defs.STOREHOUSE or not each.done or each.emptying:
			continue
		if each.room() > Hauling.goods_coming(each, claims):
			var is_closer := WorldMap.distance(settler.cell(), each.cell) < WorldMap.distance(settler.cell(), store.cell)
			if not is_inside or is_closer:
				store = each
				is_inside = true
	settler.task = Settler.Task.HAUL
	settler.good = settler.tool
	settler.carrying = settler.tool
	settler.load = 1
	settler.to_id = store.id
	settler.tool = B.Good.NONE
	return Tasks.set_off(sim, settler)


## Goes for the closest one there is, or returns false if there is none to be had.
static func _fetch(sim: Colony, settler: Settler, tool: B.Good) -> bool:
	var claims := Claims.of(sim)
	var pile := Hauling.nearest_pile(sim, settler, claims, tool)
	var best: Building = null
	for store in sim.buildings:
		if _unclaimed(store, tool, claims) > 0:
			if best == null or WorldMap.distance(settler.cell(), store.cell) < WorldMap.distance(settler.cell(), best.cell):
				best = store
	if pile != Colony.NOWHERE:
		if best == null or WorldMap.distance(settler.cell(), pile) < WorldMap.distance(settler.cell(), best.cell):
			return Hauling.start_haul(sim, settler, tool, 1, pile, Settler.FROM_GROUND, Settler.TO_HAND)
	if best != null:
		return Hauling.start_haul(sim, settler, tool, 1, best.cell, best.id, Settler.TO_HAND)
	return false


static func _unclaimed(store: Building, tool: B.Good, claims: Claims) -> int:
	return maxi(0, store.amount(tool) - int(claims.stock.get(Vector2i(store.id, tool), 0)))
