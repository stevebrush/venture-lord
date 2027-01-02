extends RefCounted
## Taking buildings down, which takes people and time. They carry out whatever is inside,
## pull it down, and carry off what lumber is left of it, all to the nearest place that
## keeps it, so that nothing is left lying about. Then it is gone.

const Training := preload("res://scripts/sim/training.gd")
const B := preload("res://scripts/sim/balance.gd")
const Building := preload("res://scripts/sim/building.gd")
const Clapboard := preload("res://scripts/sim/clapboard.gd")
const Carts := preload("res://scripts/sim/carts.gd")
const Claims := preload("res://scripts/sim/claims.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Crews := preload("res://scripts/sim/crews.gd")
const Crop := preload("res://scripts/sim/crop.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Fittings := preload("res://scripts/sim/fittings.gd")
const Hauling := preload("res://scripts/sim/hauling.gd")
const Kitchens := preload("res://scripts/sim/kitchens.gd")
const Weirs := preload("res://scripts/sim/weirs.gd")
const Upgrades := preload("res://scripts/sim/upgrades.gd")
const Outposts := preload("res://scripts/sim/outposts.gd")
const Palisade := preload("res://scripts/sim/palisade.gd")
const Repairs := preload("res://scripts/sim/repairs.gd")
const Settler := preload("res://scripts/sim/settler.gd")
const Tasks := preload("res://scripts/sim/tasks.gd")
const WorldMap := preload("res://scripts/sim/world_map.gd")


## Why a building can't be taken down, or "" if it can.
static func problem(building: Building) -> String:
	if building.kind == Defs.LANDING:
		return "The ships need somewhere to land."
	if building.kind == Defs.GRAVEYARD:
		return "The dead lie there."
	if building.kind == Defs.BULWARK:
		return "It is part of the palisade. Change that instead."
	if building.dismantling:
		return "It is being taken down already."
	if not building.done and not building.ruined:
		return "It isn't finished. Abandon it instead."
	return ""


## Lumber that comes of taking a building down.
static func lumber_back(building: Building) -> int:
	if building.kind == Defs.PALISADE:
		return Palisade.lumber_back(building)
	if building.ruined:
		return 0
	var used := int(building.def()["timber"]) + (Carts.COST if building.carted else 0)
	if building.boarded and building.boarded_with_lumber:
		used += Clapboard.BOARDS[building.kind]
	return used * B.DISMANTLE_RETURNS / 100


## Where what is in a building, or comes off it, would be taken: lumber to a lumber camp and
## the rest to a storehouse, or to the landing place if that is nearer or there is no room.
static func place_for(sim: Colony, from: Building, good: int, claims: Claims) -> Building:
	var best: Building = sim.buildings[0]
	if good != B.Good.TIMBER:
		var store := Hauling.closest_storehouse(sim, from, claims, 1)
		return best if store == null else store
	for camp in sim.buildings:
		if camp.done and camp.kind == Defs.LUMBER_CAMP and camp != from:
			if WorldMap.distance(camp.cell, from.cell) < WorldMap.distance(best.cell, from.cell):
				best = camp
	return best


## Starts taking down a finished building, with those who work there and whoever is idle.
static func start(sim: Colony, id: int) -> String:
	var building := sim.building_by_id(id)
	if building == null:
		return "There's nothing there."
	if problem(building) != "":
		return problem(building)
	var meals := Kitchens.barrels_back(sim, building)
	if meals > 0:
		building.add(Kitchens.good_back(building), meals)
	if building.kind == Defs.PALISADE:
		Palisade.give_up(building)
		_begin(sim, building)
		return ""
	building.delivered = int(building.def()["timber"])
	building.work = int(building.def()["work"])
	if building.is_farm():
		building.crop = Crop.new()
	elif building.is_field():  # There is nothing there to take down.
		building.work = 0
		building.crop = Crop.new()
	_begin(sim, building)
	return ""


## Gives up a site that isn't finished. Any lumber already there is carried off.
static func abandon(sim: Colony, id: int) -> String:
	var building := sim.building_by_id(id)
	if building == null or building.done or building.dismantling or building.ruined:
		return "Only unfinished buildings can be cancelled."
	if building.kind == Defs.PALISADE:
		Palisade.give_up(building)
		_begin(sim, building)
		return ""
	if building.kind == Defs.OUTPOST:
		Outposts.bring_back(sim, building)
	building.stock.clear()
	if building.delivered > 0:
		building.add(B.Good.TIMBER, building.delivered)
	building.work = 0
	_begin(sim, building)
	return ""


static func _begin(sim: Colony, building: Building) -> void:
	building.dismantling = true
	if building.is_farm():
		sim.map.wall_in(building.field(), false)
	building.land = {}  # A farm's fields go back to grass.
	building.sown = {}
	building.alight = {}
	building.burnt = {}
	_put_out_of_use(sim, building)
	if not remove_if_clear(sim, building):
		var free := Crews.able_to_carry(sim)
		var loads := building.slots_taken() + building.amount(B.Good.TIMBER) + (lumber_back(building) if building.work > 0 else 0)
		var enough := maxi(int(building.def()["workers"]), loads / B.LOADS_EACH)
		var crew := Crews.suggest_workers(sim, building).filter(func(each: int) -> bool:
			return free.has(each) or sim.settler_by_id(each).site == building.id
		).slice(0, enough)
		for settler in sim.settlers:
			if settler.site == building.id and not crew.has(settler.id):
				Crews.send_home(sim, settler)
			elif crew.has(settler.id):
				settler.site = building.id
	sim.revision += 1


## Leaves a building standing, but of no use, with nobody in it. What was inside lies there in the open until people have
## carried it off.
static func fall_to_ruin(sim: Colony, building: Building) -> void:
	var meals := Kitchens.barrels_back(sim, building)
	if meals > 0:
		building.add(Kitchens.good_back(building), meals)
	_put_out_of_use(sim, building)
	building.ruined = true
	building.boarded = false
	building.bricked = false
	building.boarded_with_lumber = false
	building.mend_first = false
	building.renewing = false
	building.is_cold = false
	building.delivered = int(building.def()["timber"])
	building.work = int(building.def()["work"])
	Crews.release(sim, building)
	sim.revision += 1


## Nobody works there, lives there or goes there any more.
static func _put_out_of_use(sim: Colony, building: Building) -> void:
	Clapboard.give_up(sim, building)
	Carts.give_up(sim, building)
	Weirs.give_up(sim, building)
	building.has_weir = false
	Upgrades.give_up(sim, building)
	Fittings.give_up(sim, building)
	Training.give_up(sim, building)
	building.trained = false
	Repairs.give_up(sim, building)
	building.fitted = false
	building.done = false
	building.broken = false
	building.emptying = false
	building.spent = false
	building.fewer = 0
	building.places = 0
	building.closed = building.closed and not sim.picks_work
	building.cooked = 0
	building.opened = 0
	building.rats = 0
	building.stock.erase(B.Good.WATER)
	building.foul = 0
	building.stock.erase(B.Good.STUMP)
	for cell: Vector2i in sim.map.marked.keys():
		if sim.map.marked[cell] == building.id:
			sim.map.marked.erase(cell)
	for settler in sim.settlers:
		if settler.home == building.id:
			settler.home = 0
		if settler.is_busy() and building.id in [settler.to_id, settler.from_id]:
			_send_on(sim, settler, building)
		elif settler.site == building.id and settler.task != Settler.Task.HAUL:
			Tasks.give_up(sim, settler)


## Whoever was bringing something to a building that is coming down takes it elsewhere.
static func _send_on(sim: Colony, settler: Settler, building: Building) -> void:
	var is_carrying := settler.carrying != B.Good.NONE
	if settler.task == Settler.Task.HAUL and is_carrying and settler.carrying not in [B.Good.WATER, B.Good.BODY, B.Good.STUMP]:
		if settler.to_id == building.id:
			settler.to_id = place_for(sim, building, settler.carrying, Claims.of(sim)).id
			Tasks.set_off(sim, settler)
		return
	Tasks.give_up(sim, settler)


## Carries things out, takes the building down, and carries off the lumber. A ruin is only emptied.
static func find_work(sim: Colony, settler: Settler, claims: Claims, site: Building) -> bool:
	var is_clear := true
	for good: int in Hauling.MOVED:
		is_clear = is_clear and site.amount(good) <= 0
		if _carry(sim, settler, claims, site, good, 1):
			return true
	if not is_clear:
		return false  # Others are seeing to the last of it.
	if _carry(sim, settler, claims, site, B.Good.TIMBER, 1 if site.work == 0 or site.is_ruin() else B.LOAD[B.Good.TIMBER]):
		return true
	return site.work > 0 and not site.is_ruin() and Tasks.start_at(sim, settler, Settler.Task.BUILD, site.id)


## Whether there was at least this much of something to be carried off.
static func _carry(sim: Colony, settler: Settler, claims: Claims, site: Building, good: int, least: int) -> bool:
	var count := site.amount(good) - int(claims.stock.get(Vector2i(site.id, good), 0))
	if count < least:
		return false
	var to := place_for(sim, site, good, claims)
	if int(to.def()["slots"]) >= 0 and good in B.SLOTTED:
		count = mini(count, to.room() - Hauling.goods_coming(to, claims))
	return Hauling.start_haul(sim, settler, good, count, site.cell, site.id, to.id)


## One tick of pulling it down, which goes quicker than putting it up. The lumber comes free
## bit by bit.
static func tear_down(sim: Colony, settler: Settler, site: Building) -> void:
	var loads := 0
	if site.kind == Defs.PALISADE:
		loads = Palisade.tear_down(sim, site, settler.build_rate() * B.TEARS_DOWN)
	else:
		var before := _freed(site)
		site.work = maxi(0, site.work - settler.build_rate() * B.TEARS_DOWN)
		loads = _freed(site) - before
	if loads > 0:
		site.add(B.Good.TIMBER, loads)
	if site.work == 0:
		for other in sim.settlers:
			if other.task == Settler.Task.BUILD and other.to_id == site.id:
				other.clear_task()
		remove_if_clear(sim, site)
	elif loads > 0 and site.amount(B.Good.TIMBER) >= B.LOAD[B.Good.TIMBER]:
		settler.clear_task()  # To carry it off.


## Lumber that has come off it so far.
static func _freed(site: Building) -> int:
	var all := int(site.def()["work"])
	return lumber_back(site) * (all - site.work) / all


## Takes what is left of a building off the map, once there is nothing more to do there.
static func remove_if_clear(sim: Colony, building: Building) -> bool:
	if building.work > 0 or building.stock.values().any(func(count: int) -> bool: return count > 0):
		return false
	sim.buildings.erase(building)
	if not building.is_open():
		sim.map.unblock(building.rect())
	elif building.kind == Defs.GRAVEYARD:
		sim.map.wall_in(building.rect(), false)
	elif building.kind == Defs.HOMESTEAD:
		sim.map.unblock(building.house_rect())
	sim.banks.clear()  # There may be a shorter way to the water now.
	for settler in sim.settlers:
		var is_for_it := settler.to_id == building.id or settler.from_id == building.id and settler.carrying == B.Good.NONE
		if settler.is_busy() and is_for_it:
			Tasks.give_up(sim, settler)
	Crews.release(sim, building)
	sim.revision += 1
	return true


## Once a day, for those where the last of the food was eaten or went bad.
static func new_day(sim: Colony) -> void:
	for building: Building in sim.buildings.duplicate():
		if building.dismantling:
			remove_if_clear(sim, building)


## All of it at once, for testing.
static func finish_now(sim: Colony, building: Building) -> void:
	if building.kind == Defs.PALISADE:
		building.add(B.Good.TIMBER, Palisade.tear_down(sim, building, building.work))
	elif building.work > 0:
		building.add(B.Good.TIMBER, lumber_back(building) - _freed(building))
	building.work = 0
	_empty(sim, building)
	remove_if_clear(sim, building)


## Puts what is inside in the stores at once.
static func _empty(sim: Colony, building: Building) -> void:
	var claims := Claims.of(sim)
	for good: int in building.stock:
		if good == B.Good.TIMBER:
			place_for(sim, building, good, claims).add(good, building.amount(good))
		elif building.amount(good) > 0:
			Hauling.take_in(sim, good as B.Good, building.amount(good), building.cell)
	building.stock.clear()
