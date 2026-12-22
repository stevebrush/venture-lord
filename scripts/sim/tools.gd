extends RefCounted
## Axes, fish hooks and muskets. They are kept in storehouses, or at the landing place, and there
## is one for each person whose work needs it. People fetch theirs before they begin,
## keep it by them while they have the job, and take it back when they leave.

const B := preload("res://scripts/sim/balance.gd")
const Building := preload("res://scripts/sim/building.gd")
const Claims := preload("res://scripts/sim/claims.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Hauling := preload("res://scripts/sim/hauling.gd")
const Settler := preload("res://scripts/sim/settler.gd")
const Tasks := preload("res://scripts/sim/tasks.gd")
const WorldMap := preload("res://scripts/sim/world_map.gd")


## What each person needs to work at a building, or NONE.
static func needed_at(building: Building) -> B.Good:
	return building.def().get("tool", B.Good.NONE)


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
		if needed_at(other) == tool and other != building:
			count -= sim.workers_at(other.id).size()
	return count


## How many could be handed over now: free, in store, and nobody on their way for them.
static func to_give(sim: Colony, tool: B.Good) -> int:
	var claims := Claims.of(sim)
	var count := 0
	for store in sim.buildings:
		count += _unclaimed(store, tool, claims)
	return clampi(spare(sim, tool), 0, count)


## Takes this many out of the stores. See to_give().
static func hand_over(sim: Colony, tool: B.Good, count: int) -> void:
	var claims := Claims.of(sim)
	for store in sim.buildings:
		var taken := mini(count, _unclaimed(store, tool, claims))
		store.add(tool, -taken)
		count -= taken


## Has someone put away a tool they don't need, or fetch the one they do. Returns false
## if they have what they should.
static func see_to(sim: Colony, settler: Settler) -> bool:
	var site := sim.building_by_id(settler.site)
	var wanted := needed_at(site) if site != null else B.Good.NONE
	if settler.tool == wanted or (wanted != B.Good.NONE and not site.done and settler.tool == B.Good.NONE):
		return false
	if settler.tool != B.Good.NONE:
		return _put_away(sim, settler)
	return _fetch(sim, settler, wanted)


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
		var is_theirs := each.kind == Defs.OUTPOST and each.id == settler.post
		if not (each.kind == Defs.STOREHOUSE or is_theirs) or not each.done or each.emptying:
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


## Goes for the closest one there is. Without one they can't work, so they wait.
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
	settler.clear_task()
	settler.wait = B.RETRY_TICKS
	return true


static func _unclaimed(store: Building, tool: B.Good, claims: Claims) -> int:
	return maxi(0, store.amount(tool) - int(claims.stock.get(Vector2i(store.id, tool), 0)))
