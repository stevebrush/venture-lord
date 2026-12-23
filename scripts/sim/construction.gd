extends RefCounted
## Putting buildings up and taking them down: where they can go, what they cost, and
## the work of building them.
##
## A building is paid for when it is started: the lumber it costs is set aside, and
## nobody else can use it. What can be built grows with what the colony has done.

const B := preload("res://scripts/sim/balance.gd")
const Boats := preload("res://scripts/sim/boats.gd")
const Building := preload("res://scripts/sim/building.gd")
const Claims := preload("res://scripts/sim/claims.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Crews := preload("res://scripts/sim/crews.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Exploring := preload("res://scripts/sim/exploring.gd")
const Farming := preload("res://scripts/sim/farming.gd")
const Fishing := preload("res://scripts/sim/fishing.gd")
const Gifts := preload("res://scripts/sim/gifts.gd")
const Households := preload("res://scripts/sim/households.gd")
const Hunting := preload("res://scripts/sim/hunting.gd")
const Hauling := preload("res://scripts/sim/hauling.gd")
const Kitchens := preload("res://scripts/sim/kitchens.gd")
const Morale := preload("res://scripts/sim/morale.gd")
const Outposts := preload("res://scripts/sim/outposts.gd")
const Settler := preload("res://scripts/sim/settler.gd")
const Tasks := preload("res://scripts/sim/tasks.gd")
const Trading := preload("res://scripts/sim/trading.gd")
const Water := preload("res://scripts/sim/water.gd")
const Woodcutting := preload("res://scripts/sim/woodcutting.gd")
const WorldMap := preload("res://scripts/sim/world_map.gd")


## Days of building left if this many people without the skill did it.
static func days_for(building: Building, count: float) -> float:
	return float(int(building.def()["work"]) - building.work) / (count * B.TICKS_PER_DAY)


## Days of building left if these people did it, not counting fetching timber.
## Returns -1 for nobody.
static func days_to_build(sim: Colony, building: Building, workers: Array[int]) -> float:
	var rate := 0.0
	for settler in sim.settlers:
		if workers.has(settler.id):
			rate += settler.build_rate() * Morale.pace(sim, settler) / 100.0
	if rate == 0.0:
		return -1.0
	return days_for(building, rate)


## Barrels it would take to do the rest of the building, over and above what the
## same people would eat at rest.
static func food_to_build(sim: Colony, building: Building, workers: Array[int]) -> float:
	var person_days := days_for(building, 1)
	if not workers.is_empty():
		person_days = days_to_build(sim, building, workers) * workers.size()
	return person_days * B.TICKS_PER_DAY * (B.TOIL - 1) / B.BARREL


## Loads of timber that aren't set aside for a building already started. Logs
## still lying about count, since people go and get them if they have to.
static func lumber_to_spare(sim: Colony) -> int:
	var spare := sim.total_stored(B.Good.TIMBER) + sim.total_on_ground(B.Good.TIMBER)
	for site in sim.buildings:
		if not site.done:
			spare -= site.timber_missing()
	for settler in sim.settlers:
		if settler.task != Settler.Task.HAUL or settler.good != B.Good.TIMBER:
			continue
		var to := sim.building_by_id(settler.to_id)
		if settler.carrying != B.Good.NONE:
			# On its way into a store, or to a site that was going to need it.
			spare += settler.load if to.keeps(B.Good.TIMBER) or not to.done else 0
		elif to.done and not to.keeps(B.Good.TIMBER):
			spare -= settler.load  # Firewood that cooks are on their way for.
	return spare


## Whether there is lumber, but none of it for burning, as it is all for sites already
## started.
static func is_all_set_aside(sim: Colony) -> bool:
	return lumber_to_spare(sim) <= 0 and sim.total_stored(B.Good.TIMBER) + sim.total_on_ground(B.Good.TIMBER) > 0


## Why the colony can't pay for a kind of building, or "" if it can.
static func lumber_problem(sim: Colony, kind: String) -> String:
	var cost: int = Defs.DEFS[kind]["timber"]
	var spare := maxi(0, lumber_to_spare(sim))
	if spare < cost:
		return "You need %d lumber, and have %d." % [cost, spare]
	return ""


## What has to happen before a kind of building can be started, or NONE if
## nothing does any more.
static func waits_for(sim: Colony, kind: String) -> Defs.Unlock:
	var unlock: Defs.Unlock = Defs.DEFS[kind].get("unlock", Defs.Unlock.NONE)
	if sim.unlock_all:
		return Defs.Unlock.NONE
	if unlock == Defs.Unlock.SEED and sim.has_had_seed:
		return Defs.Unlock.NONE
	if unlock == Defs.Unlock.DEATH and not sim.dead.is_empty():
		return Defs.Unlock.NONE
	if unlock == Defs.Unlock.WELL and not Water.wells(sim).is_empty():
		return Defs.Unlock.NONE
	if unlock == Defs.Unlock.HUNTERS and sim.buildings.any(func(each: Building) -> bool: return each.kind == Defs.HUNTING_CAMP and each.done):
		return Defs.Unlock.NONE
	return unlock


## Why a building can't go here, or "" if it can. With `if_all_known`, it is as if the
## whole country had been explored, and every fishing spot found.
static func placement_problem(sim: Colony, kind: String, cell: Vector2i, if_all_known := false, facing := 0) -> String:
	if not Defs.CAN_BUILD.has(kind):
		return "That can't be built."
	var rect := Rect2i(cell, Defs.size_of(kind, facing))
	var planned: Array[Rect2i] = []
	for building in sim.buildings:
		if building.rect().intersects(rect):
			return "Something is already there."
		if not building.done and not building.is_open():
			planned.append(building.rect())
	for spot in WorldMap.cells_in(rect):
		if not sim.map.in_bounds(spot):
			return "That's off the edge of the map."
		if not if_all_known and not sim.map.is_explored(spot):
			return "Nobody has been there yet."
		if sim.map.is_water(spot):
			return "Can't build on water."
		if kind == Defs.WELL and sim.map.terrain_at(spot) == WorldMap.Terrain.MARSH:
			return "The water in a marsh isn't fit to drink."
		if kind == Defs.FIELD and sim.map.terrain_at(spot) == WorldMap.Terrain.SAND:
			return "Corn won't grow in sand."
		if kind == Defs.WELL and sim.map.terrain_at(spot) == WorldMap.Terrain.SAND:
			return "There is only salt water under the beach."
	if WorldMap.distance(sim.map.town, rect.get_center()) < B.TOWN_KEEPS:
		return "This is your neighbors' land."
	if kind == Defs.FIELD:
		if not sim.map.is_gentle(rect, B.FIELD_SLOPE):
			return "It's too steep here for corn."
	elif not sim.map.is_level(rect):
		return "The ground isn't level."
	var trees := Woodcutting.trees_for(sim, null, rect).size()
	if trees > 0 and kind != Defs.OUTPOST and not (kind == Defs.FIELD and Gifts.knows(sim, Gifts.Gift.GIRDLING)):
		return "%s in the way. Have a lumber camp cut %s down first." % (
			["1 tree", "it"] if trees == 1 else ["%d trees" % trees, "them"]
		)
	if kind == Defs.KITCHEN and not Kitchens.is_by_a_well(sim, rect):
		return "It has to be within %d feet of a well." % (B.KITCHEN_REACH * B.FEET)
	if kind == Defs.FISHING_STAGE:
		if not Fishing.is_by_the_water(sim, rect):
			return "It has to be at the water's edge."
		if Fishing.spot_beside(sim, rect, if_all_known) == Colony.NOWHERE:
			return "There are no fish here that you know of. Look for ripples in the water."
	# Such as across a river, from where they live.
	var from := Tasks.gathering_cell(sim)
	if WorldMap.cells_in(rect).all(func(spot: Vector2i) -> bool: return not sim.map.reachable(from, spot)):
		return "Nobody can get there."
	if not Defs.DEFS[kind].get("open", false) and sim.map.would_cut_off(Tasks.gathering_cell(sim), rect, planned):
		return "That would block the way through."
	if not Defs.DEFS[kind].get("open", false):
		planned.append(rect)
		if _is_walled_in(sim, rect, planned):
			return "There would be no way to it."
		for building in sim.buildings:
			if building.rect().grow(1).intersects(rect) and _is_walled_in(sim, building.rect(), planned):
				return "That would wall in the %s." % building.title().to_lower()
	return ""


## Whether nobody could stand beside an area once all of these have been built.
static func _is_walled_in(sim: Colony, rect: Rect2i, planned: Array[Rect2i]) -> bool:
	return sim.map.cells_beside(rect).all(func(cell: Vector2i) -> bool:
		return planned.any(func(other: Rect2i) -> bool: return other.has_point(cell))
	)


## A building as it would be if it were placed here. It isn't in the colony yet.
static func plan_building(sim: Colony, kind: String, cell: Vector2i, facing := 0) -> Building:
	var building := Building.new()
	building.kind = kind
	building.cell = cell
	building.facing = posmod(facing, 4) if Defs.can_turn(kind) else 0
	var marsh := 0
	for spot in WorldMap.cells_in(building.rect().grow(B.DAMP_REACH)):
		if sim.map.in_bounds(spot) and sim.map.terrain_at(spot) == WorldMap.Terrain.MARSH:
			marsh += 1
	building.damp = mini(marsh, B.DAMPEST)
	building.boggy = WorldMap.cells_in(building.rect()).any(func(spot: Vector2i) -> bool:
		return sim.map.in_bounds(spot) and sim.map.terrain_at(spot) == WorldMap.Terrain.MARSH
	)
	if building.is_field():
		var total := 0
		for spot in WorldMap.cells_in(building.rect()):
			total += sim.map.soil_at(spot) if sim.map.in_bounds(spot) else 0
		building.crop.soil = total / building.rect().get_area()
	if kind == Defs.WELL:
		var inside := WorldMap.cells_in(building.rect()).filter(func(spot: Vector2i) -> bool: return sim.map.hollows.has(spot))
		building.sweet = inside.size() * 2 >= building.rect().get_area()
	if kind == Defs.HUNTING_CAMP:
		building.wet = Hunting.how_wet(sim, building)
	if kind == Defs.FISHING_STAGE:
		building.spot = Fishing.spot_beside(sim, building.rect())
	for other in sim.buildings:
		if other.kind == kind:
			building.number = maxi(building.number, other.number + 1)
	return building


## Why a planned building can't be started with these people and, for a lumber
## camp, these trees, which can also be chosen later. Returns "" if it can. Doesn't check the ground it is on.
static func start_problem(sim: Colony, plan: Building, workers: Array[int], trees: Array[Vector2i]) -> String:
	var problem := lumber_problem(sim, plan.kind)
	if problem == "":
		problem = Crews.workers_problem(sim, plan, workers)
	if problem == "" and plan.is_field() and Farming.seed_to_spare(sim) < B.SEED_PER_FIELD:
		problem = "You need seed corn to plant here."
	if problem == "" and plan.kind == Defs.OUTPOST:
		problem = Outposts.food_problem(sim)
	if problem != "" or plan.kind != Defs.LUMBER_CAMP:
		return problem
	for cell in trees:
		if Woodcutting.trees_for(sim, plan, Rect2i(cell, Vector2i.ONE)).is_empty():
			return "Some of those trees can't be cut."
	return ""


static func place_building(
	sim: Colony, kind: String, cell: Vector2i, workers: Array[int], trees: Array[Vector2i],
	facing := 0
) -> String:
	var problem := placement_problem(sim, kind, cell, false, facing)
	if problem == "" and waits_for(sim, kind) != Defs.Unlock.NONE:
		problem = "That can't be built yet."
	if problem == "":
		problem = start_problem(sim, plan_building(sim, kind, cell, facing), workers, trees)
	if problem != "":
		return problem
	var building := add_building(sim, kind, cell, facing)
	if kind == Defs.LUMBER_CAMP:
		for spot in trees:
			sim.map.marked[spot] = building.id
	sim.map.clear_stumps(building.rect())
	if building.is_field():  # Any trees are girdled, and die where they stand.
		for spot in WorldMap.cells_in(building.rect()):
			if sim.map.trees.has(spot):
				sim.map.girdled[spot] = true
	if kind == Defs.OUTPOST:
		Outposts.found(sim, building)
	_use_timber_on_site(sim, building)
	return Crews.send_workers(sim, building.id, workers)


static func cancel_building(sim: Colony, id: int) -> String:
	var building := sim.building_by_id(id)
	if building == null or building.done:
		return "Only unfinished buildings can be cancelled."
	sim.buildings.erase(building)
	for cell: Vector2i in sim.map.marked.keys():
		if sim.map.marked[cell] == id:
			sim.map.marked.erase(cell)
	if building.delivered > 0:
		Hauling.add_pile(sim, building.cell, B.Good.TIMBER, building.delivered)
	sim.revision += 1
	for settler in sim.settlers:
		if settler.to_id == id and settler.is_busy():
			Tasks.give_up(sim, settler)
	Crews.release(sim, building)
	if building.kind == Defs.OUTPOST:
		Outposts.bring_back(sim, building)
	return ""


## Why a building can't be taken down now, or "" if it can.
static func dismantle_problem(sim: Colony, building: Building) -> String:
	if building.kind == Defs.LANDING:
		return "The ships need somewhere to land."
	if building.kind == Defs.GRAVEYARD:
		return "The dead lie there."
	if not building.done:
		return "It isn't finished. Abandon it instead."
	if building.kind in [Defs.STOREHOUSE, Defs.OUTPOST] and building.slots_taken() > 0:
		return "Move everything out first."
	return ""


## Lumber that comes of taking a building down.
static func lumber_back(building: Building) -> int:
	return int(building.def()["timber"]) * B.DISMANTLE_RETURNS / 100


## Takes down a building there and then. What it gives back, and any goods in it, are left
## where it stood. Meals that are ready go back into barrels.
static func dismantle(sim: Colony, id: int) -> String:
	var building := sim.building_by_id(id)
	if building == null:
		return "There's nothing there."
	var problem := dismantle_problem(sim, building)
	if problem != "":
		return problem
	sim.buildings.erase(building)
	if not building.is_open():
		sim.map.unblock(building.rect())
	sim.banks.clear()  # There may be a shorter way to the water now.
	for cell: Vector2i in sim.map.marked.keys():
		if sim.map.marked[cell] == id:
			sim.map.marked.erase(cell)
	var left := building.stock.duplicate()
	left[B.Good.TIMBER] = left.get(B.Good.TIMBER, 0) + lumber_back(building)
	var meals_in := Kitchens.good_back(building)
	left[meals_in] = left.get(meals_in, 0) + Kitchens.barrels_back(sim, building)
	var spots := WorldMap.cells_in(building.rect())
	var next := 0
	for good: int in left:
		if left[good] > 0 and good != B.Good.WATER:
			Hauling.add_pile(sim, spots[next % spots.size()], good, left[good])
			next += 1
	for settler in sim.settlers:
		if settler.is_busy() and id in [settler.to_id, settler.from_id]:
			Tasks.give_up(sim, settler)
		if settler.home == id:
			settler.home = 0
	Crews.release(sim, building)
	sim.revision += 1
	return ""


## Timber for a building site, out of what was set aside for it.
static func find_timber_for(sim: Colony, settler: Settler, claims: Claims, site: Building) -> bool:
	var expected: int = claims.inbound.get(Vector2i(site.id, B.Good.TIMBER), 0)
	var wanted := site.timber_missing() - expected
	return wanted > 0 and Hauling.fetch_timber(sim, settler, claims, site, wanted)


static func build(sim: Colony, settler: Settler) -> void:
	var site := sim.building_by_id(settler.to_id)
	if site.work >= site.work_allowed():
		settler.clear_task()
		return
	site.work = mini(site.work + settler.build_rate(), site.work_allowed())
	if site.work >= int(site.def()["work"]):
		finish(sim, site)
	elif site.is_field():
		Tasks.end_stint(settler, B.DIG_STINT)


static func finish(sim: Colony, site: Building) -> void:
	site.done = true
	if not site.is_open():
		sim.map.block(site.rect())
	sim.revision += 1
	for settler in sim.settlers:
		if settler.task == Settler.Task.BUILD and settler.to_id == site.id:
			settler.clear_task()
	if site.job() in [Defs.Job.COOK, Defs.Job.SMOKE]:
		site.add(B.Good.TIMBER, B.START_FIREWOOD)
	if site.job() == Defs.Job.NONE or site.kind == Defs.OUTPOST:
		Crews.release(sim, site)
	if site.kind == Defs.STOREHOUSE:
		sim.tell({
			"kind": "storehouse", "name": site.title(), "barrels": sim.buildings[0].fresh(),
		})
	if site.kind == Defs.OUTPOST:
		Outposts.look_round(sim, site)
	if site.kind == Defs.WELL:
		sim.tell({"kind": "well", "sweet": site.sweet, "is_first": Water.wells(sim).size() == 1})
	Hauling.move_piles_off(sim, site)

	if sim.neighbors.path.any(func(step: Vector2i) -> bool: return not sim.map.is_walkable(step)):
		Trading.send_party(sim, sim.neighbors.path.back())

	var beside := sim.map.cells_beside(site.rect())
	for settler in sim.settlers:
		if Boats.is_afloat(sim, settler):
			continue
		if not sim.map.is_walkable(settler.cell()):
			var here := settler.cell()
			var out := beside[0]
			for spot in beside:
				if WorldMap.distance(here, spot) < WorldMap.distance(here, out):
					out = spot
			settler.pos = Vector2(out)
			Tasks.replan(sim, settler)
		else:
			for step in settler.path:
				if not sim.map.is_walkable(step):
					Tasks.replan(sim, settler)
					break
	Exploring.mend_ways(sim)


static func add_building(sim: Colony, kind: String, cell: Vector2i, facing := 0) -> Building:
	var building := plan_building(sim, kind, cell, facing)
	building.id = sim.next_building_id
	sim.next_building_id += 1
	sim.buildings.append(building)
	sim.revision += 1
	return building


## Timber already lying on a site counts as delivered. Nobody has to carry it.
## Any more than it needs is moved out of the way.
static func _use_timber_on_site(sim: Colony, site: Building) -> void:
	for cell in WorldMap.cells_in(site.rect()):
		var key := Vector3i(cell.x, cell.y, B.Good.TIMBER)
		var used := mini(sim.piles.get(key, 0), site.timber_missing())
		if used <= 0:
			continue
		site.delivered += used
		sim.piles[key] -= used
		if sim.piles[key] == 0:
			sim.piles.erase(key)
		sim.revision += 1
		Hauling.call_off_fetching(sim, key)
	Hauling.move_piles_off(sim, site)
