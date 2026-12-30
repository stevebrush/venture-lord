extends RefCounted
## The deer in the woods, the geese of winter, and the hunters who go after them.
##
## Deer are counted by squares of the map. Woods hold more than open country, and none
## graze close to a building, though a hunter's camp doesn't trouble them. They are thinned by hunting and by felling the trees, and
## come back in the fawning season. Hunters fetch a musket, go out to where the deer are
## thickest within reach of their camp, and bring in a barrel of venison for each deer.
## They eat at the cook fires like everyone else, so a camp far from one is hard work.
##
## In winter geese and ducks cover the marshes and creeks. A camp near enough to water goes
## after them when it is quicker than hunting deer. They can't be thinned out: more fly in.

const Tally := preload("res://scripts/sim/tally.gd")
const B := preload("res://scripts/sim/balance.gd")
const Building := preload("res://scripts/sim/building.gd")
const Calendar := preload("res://scripts/sim/calendar.gd")
const Claims := preload("res://scripts/sim/claims.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Crews := preload("res://scripts/sim/crews.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Gifts := preload("res://scripts/sim/gifts.gd")
const Hauling := preload("res://scripts/sim/hauling.gd")
const Plenty := preload("res://scripts/sim/plenty.gd")
const Settler := preload("res://scripts/sim/settler.gd")
const WorldMap := preload("res://scripts/sim/world_map.gd")

enum Prey { NONE, DEER, FOWL }

const SQUARES := WorldMap.SIZE / B.DEER_BLOCK


## The cells of one square of the map.
static func square(block: Vector2i) -> Rect2i:
	return Rect2i(block * B.DEER_BLOCK, Vector2i(B.DEER_BLOCK, B.DEER_BLOCK))


static func block_of(cell: Vector2i) -> Vector2i:
	return cell / B.DEER_BLOCK


## How many deer the trees in each square could feed, leaving out any near a building.
static func room_for_deer(sim: Colony) -> Dictionary[Vector2i, int]:
	var trees: Dictionary[Vector2i, int] = {}
	for cell in sim.map.trees:
		var block := block_of(cell)
		trees[block] = trees.get(block, 0) + 1
	var shunned: Array[Vector2i] = []
	for building in sim.buildings:
		if building.kind != Defs.HUNTING_CAMP:
			shunned.append(building.rect().get_center())
	var room: Dictionary[Vector2i, int] = {}
	for block in trees:
		var middle := block * B.DEER_BLOCK + Vector2i.ONE * (B.DEER_BLOCK / 2)
		if not shunned.any(func(place: Vector2i) -> bool: return WorldMap.distance(place, middle) < B.DEER_SHY):
			room[block] = _room_with(trees[block])
	return room


## At the start, the woods are as full as they can be.
static func stock_the_woods(sim: Colony) -> void:
	sim.map.deer = room_for_deer(sim)


## Once a day: fawns once a year, and deer moving off where there is no longer room.
static func new_day(sim: Colony) -> void:
	var room := room_for_deer(sim)
	var is_fawning := Calendar.is_on(sim.day(), B.FAWN_DAY)
	for block: Vector2i in sim.map.deer.keys():
		var now: int = sim.map.deer[block]
		var most: int = room.get(block, 0)
		if now > most:
			now -= maxi(1, (now - most) * B.DEER_LEAVE / 100)
		elif is_fawning:
			now += now * B.FAWNS * (most - now) / most / 100
		if now <= 0:
			sim.map.deer.erase(block)
		else:
			sim.map.deer[block] = now


## The squares a camp's hunters can reach.
static func _in_reach(camp: Building) -> Array[Vector2i]:
	var middle := camp.rect().get_center()
	var found: Array[Vector2i] = []
	var reach := ceili(B.HUNT_REACH / B.DEER_BLOCK) + 1
	for block in WorldMap.cells_in(Rect2i(block_of(middle), Vector2i.ONE).grow(reach)):
		var centre := block * B.DEER_BLOCK + Vector2i.ONE * (B.DEER_BLOCK / 2)
		if WorldMap.distance(centre, middle) <= B.HUNT_REACH + B.DEER_BLOCK / 2.0:
			found.append(block)
	return found


## Deer within reach of a camp, or of a camp if it stood here.
static func deer_near(sim: Colony, camp: Building) -> int:
	var count := 0
	for block in _in_reach(camp):
		count += int(sim.map.deer.get(block, 0))
	return count


## What the woods within reach of a camp come to: the "deer" there are, the "room" there is
## for them, and how many that has lost to trees "felled" and to buildings "near".
static func woods(sim: Colony, camp: Building) -> Dictionary:
	var found := {"deer": deer_near(sim, camp), "room": 0, "felled": 0, "near": 0}
	for block in _in_reach(camp):
		var trees := 0
		var stumps := 0
		for cell in WorldMap.cells_in(square(block)):
			trees += int(sim.map.trees.has(cell) and not sim.map.girdled.has(cell))
			stumps += int(sim.map.stumps.has(cell))
		var could := _room_with(trees + stumps)
		var middle := block * B.DEER_BLOCK + Vector2i.ONE * (B.DEER_BLOCK / 2)
		if _is_shunned(sim, middle):
			found["near"] += could
		else:
			found["room"] += _room_with(trees)
			found["felled"] += could - _room_with(trees)
	return found


## The deer that so many trees in a square could feed.
static func _room_with(trees: int) -> int:
	const PLENTY := B.DEER_BLOCK * B.DEER_BLOCK / 2
	return B.DEER_MOST * mini(trees, PLENTY) / PLENTY


## Whether deer keep away from a place, as there is a building by it. A hunter's camp
## doesn't count.
static func _is_shunned(sim: Colony, middle: Vector2i) -> bool:
	return sim.buildings.any(func(building: Building) -> bool:
		return building.kind != Defs.HUNTING_CAMP and WorldMap.distance(building.rect().get_center(), middle) < B.DEER_SHY
	)


## About how many barrels so many hunters bring in, as things are, leaving out the walk home.
static func a_week(sim: Colony, camp: Building, hands: float) -> int:
	match prey(sim, camp):
		Prey.FOWL:
			return roundi(sim.plenty() * hands * 7 * B.TICKS_PER_DAY / ticks_for_fowl(sim, camp))
		Prey.DEER:
			return roundi(sim.plenty() * hands * 7 * B.TICKS_PER_DAY / ticks_for_a_deer(sim, camp))
	return 0


## How many other camps hunt some of the same woods. Between them they take the same deer.
static func camps_sharing(sim: Colony, camp: Building) -> int:
	var woods := _in_reach(camp)
	return sim.buildings.filter(func(other: Building) -> bool:
		return other.kind == Defs.HUNTING_CAMP and other.cell != camp.cell and _in_reach(other).any(func(block: Vector2i) -> bool: return woods.has(block))
	).size()


## Where the deer are thick and the walk is short, within reach, or NOWHERE if there are
## none worth going for.
static func best_block(sim: Colony, camp: Building) -> Vector2i:
	var best := Colony.NOWHERE
	var best_score := 0
	var middle := camp.rect().get_center()
	for block in _in_reach(camp):
		var deer: int = sim.map.deer.get(block, 0)
		var centre := block * B.DEER_BLOCK + Vector2i.ONE * (B.DEER_BLOCK / 2)
		var score := deer * 100 / (int(WorldMap.distance(centre, middle)) + B.DEER_BLOCK)
		if deer >= B.DEER and score > best_score:
			best = block
			best_score = score
	return best


## How long one hunter takes over a deer, as things are: longer with fewer about.
static func ticks_for_a_deer(sim: Colony, camp: Building) -> int:
	var block := best_block(sim, camp)
	var thick := 100 if block == Colony.NOWHERE else clampi(sim.map.deer[block] * 100 / B.DEER_MOST, B.THINNEST, 100)
	var ticks := B.HUNT_TICKS * 100 / thick
	return ticks * 100 / (B.GUIDE_HUNTS if Gifts.knows(sim, Gifts.Gift.GUIDE) else 100)


static func is_fowl_season(sim: Colony) -> bool:
	return Plenty.geese(sim, sim.day()).has(sim.day())


## Percent of the country about a camp that is marsh or water, where fowl settle.
static func how_wet(sim: Colony, camp: Building) -> int:
	var cells := WorldMap.cells_in(camp.rect().grow(B.FOWL_REACH))
	var wet := cells.filter(func(cell: Vector2i) -> bool: return _is_wet(sim, cell))
	return wet.size() * 100 / cells.size()


static func _is_wet(sim: Colony, cell: Vector2i) -> bool:
	return sim.map.in_bounds(cell) and (sim.map.is_water(cell) or sim.map.terrain_at(cell) == WorldMap.Terrain.MARSH)


## How long one hunter takes over a barrel of fowl in the season. Camps whose hunters would be
## on the same water get in each other's way.
static func ticks_for_fowl(sim: Colony, camp: Building) -> int:
	var others := sim.buildings.filter(func(other: Building) -> bool:
		return (
			other.kind == Defs.HUNTING_CAMP and other.cell != camp.cell and other.wet >= B.DRIEST
			and WorldMap.distance(other.cell, camp.cell) < B.FOWL_REACH and not sim.workers_at(other.id).is_empty()
		)
	).size()
	var ticks := B.FOWL_TICKS * B.WETTEST / clampi(camp.wet, B.DRIEST, B.WETTEST) * (1 + others) * 100 / B.FOWL_SIZES[Plenty.geese(sim, sim.day()).size]
	return ticks * 100 / (B.GUIDE_HUNTS if Gifts.knows(sim, Gifts.Gift.GUIDE) else 100)


## What a camp's hunters go after today: whichever they take more quickly.
static func prey(sim: Colony, camp: Building) -> Prey:
	var has_deer := best_block(sim, camp) != Colony.NOWHERE
	if is_fowl_season(sim) and camp.wet >= B.DRIEST and (not has_deer or ticks_for_fowl(sim, camp) < ticks_for_a_deer(sim, camp)):
		return Prey.FOWL
	return Prey.DEER if has_deer else Prey.NONE


## Once a day: word of the fowl as they come and go.
static func tell_season(sim: Colony) -> void:
	var camps := sim.buildings.filter(func(each: Building) -> bool: return each.kind == Defs.HUNTING_CAMP and each.done)
	var geese := Plenty.geese(sim, sim.day())
	if sim.day() == geese.from:
		sim.tell({"kind": "fowl_come", "size": geese.size, "has_camp": camps.any(func(camp: Building) -> bool: return camp.wet >= B.DRIEST)})
	elif sim.day() == geese.until and camps.any(func(camp: Building) -> bool: return camp.wet >= B.DRIEST):
		sim.tell({"kind": "fowl_leave"})


## Hunters carry their venison to a store once there is a load of it, or once there are
## no more deer to go after, and otherwise go out to where the deer are.
static func find_hunting_work(sim: Colony, settler: Settler, claims: Claims, camp: Building) -> bool:
	var claimed: int = claims.stock.get(Vector2i(camp.id, B.Good.CATCH), 0)
	var taken := camp.amount(B.Good.CATCH) - claimed
	var game := prey(sim, camp)
	if taken >= B.LOAD[B.Good.CATCH] or (taken > 0 and game == Prey.NONE):
		var store := Hauling.closest_storehouse(sim, camp, claims, B.LOAD[B.Good.CATCH])
		if store == null:
			store = sim.buildings[0]
		return Hauling.start_haul(sim, settler, B.Good.CATCH, taken, camp.cell, camp.id, store.id)
	if game == Prey.NONE or camp.room() <= 0:
		return false
	var spot := _by_the_water(sim, settler, camp) if game == Prey.FOWL else _stand_in(sim, settler, best_block(sim, camp))
	if spot == Colony.NOWHERE:
		return false
	settler.task = Settler.Task.HUNT
	settler.to_id = camp.id
	settler.target = spot
	settler.path = sim.map.find_path(settler.cell(), spot)
	return true


## Somewhere in the marsh or at the edge of the water that a hunter can get to.
static func _by_the_water(sim: Colony, settler: Settler, camp: Building) -> Vector2i:
	var area := camp.rect().grow(B.FOWL_REACH)
	for attempt in 60:
		var cell := area.position + Vector2i(sim.rng.randi_range(0, area.size.x - 1), sim.rng.randi_range(0, area.size.y - 1))
		if not sim.map.is_walkable(cell) or not WorldMap.cells_in(Rect2i(cell, Vector2i.ONE).grow(1)).any(func(near: Vector2i) -> bool: return _is_wet(sim, near)):
			continue
		if sim.map.reachable(settler.cell(), cell):
			return cell
	return Colony.NOWHERE


## Somewhere in the woods of a square that a hunter can get to: close by, if they are
## there already.
static func _stand_in(sim: Colony, settler: Settler, block: Vector2i) -> Vector2i:
	var area := square(block)
	if block_of(settler.cell()) == block:
		area = Rect2i(settler.cell(), Vector2i.ONE).grow(3).intersection(area)
	for attempt in 12:
		var cell := area.position + Vector2i(sim.rng.randi_range(0, area.size.x - 1), sim.rng.randi_range(0, area.size.y - 1))
		if sim.map.is_walkable(cell) and sim.map.reachable(settler.cell(), cell):
			return cell
	return Colony.NOWHERE


## One tick of stalking. A deer is taken when the camp's hunters between them have put in
## enough time, and whoever takes it goes back. Otherwise they move on after a while.
static func hunt(sim: Colony, settler: Settler) -> void:
	var camp := sim.building_by_id(settler.to_id)
	var game := prey(sim, camp) if camp != null else Prey.NONE
	if game == Prey.NONE or camp.room() <= 0:
		settler.clear_task()
		return
	camp.making += 1
	settler.load += 1
	if camp.making >= (ticks_for_fowl(sim, camp) if game == Prey.FOWL else ticks_for_a_deer(sim, camp)):
		camp.making = 0
		var brought := mini(sim.plenty(), camp.room())
		camp.add(B.Good.CATCH, brought)
		Tally.add(camp, Tally.What.CATCH, brought)
		if game == Prey.FOWL:
			sim.fowl_taken += 1
		else:
			sim.map.deer[best_block(sim, camp)] -= B.DEER
			sim.deer_taken += 1
		settler.clear_task()
	elif settler.load >= B.HUNT_STINT:
		settler.clear_task()


## Once a day: a camp with nothing left to hunt within reach sends its hunters home, once they
## have carried away what they took, and doesn't ask for any until there is.
static func dismiss_if_hunted_out(sim: Colony) -> void:
	for camp in sim.buildings:
		if camp.kind != Defs.HUNTING_CAMP or not camp.done:
			continue
		var has_game := prey(sim, camp) != Prey.NONE
		if camp.spent and has_game:
			camp.spent = false
		if camp.food() > 0 or has_game:
			continue
		camp.spent = true
		if not sim.workers_at(camp.id).is_empty():
			Crews.free_people(sim, sim.workers_at(camp.id))
			camp.closed = false  # It was not the player who sent them home.
			sim.tell({"kind": "hunted_out", "name": camp.title()}, camp)
