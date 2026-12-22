extends RefCounted
## The deer in the woods, and the hunters who go after them.
##
## Deer are counted by squares of the map. Woods hold more than open country, and none
## graze close to a building, though a hunter's camp doesn't trouble them. They are thinned by hunting and by felling the trees, and
## come back in the fawning season. Hunters fetch a musket, go out to where the deer are
## thickest within reach of their camp, and bring in a barrel of venison for each deer.
## It goes off as fast as anything left in the open. They eat at the camp, roasting some
## of it at the fire, so as not to walk home for every meal.

const B := preload("res://scripts/sim/balance.gd")
const Building := preload("res://scripts/sim/building.gd")
const Calendar := preload("res://scripts/sim/calendar.gd")
const Claims := preload("res://scripts/sim/claims.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Crews := preload("res://scripts/sim/crews.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Gifts := preload("res://scripts/sim/gifts.gd")
const Hauling := preload("res://scripts/sim/hauling.gd")
const Settler := preload("res://scripts/sim/settler.gd")
const WorldMap := preload("res://scripts/sim/world_map.gd")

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
	var room: Dictionary[Vector2i, int] = {}
	for block in trees:
		var middle := block * B.DEER_BLOCK + Vector2i.ONE * (B.DEER_BLOCK / 2)
		var is_near := sim.buildings.any(func(building: Building) -> bool:  # A hunter's camp doesn't count.
			return building.kind != Defs.HUNTING_CAMP and WorldMap.distance(building.rect().get_center(), middle) < B.DEER_SHY
		)
		if not is_near:
			room[block] = B.DEER_MOST * mini(trees[block], B.DEER_BLOCK * B.DEER_BLOCK / 2) / (B.DEER_BLOCK * B.DEER_BLOCK / 2)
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


## Hunters carry their venison to a store once there is a load of it, or once there are
## no more deer to go after, and otherwise go out to where the deer are.
static func find_hunting_work(sim: Colony, settler: Settler, claims: Claims, camp: Building) -> bool:
	var claimed: int = claims.stock.get(Vector2i(camp.id, B.Good.FOOD), 0)
	var taken := camp.amount(B.Good.FOOD) - claimed
	var block := best_block(sim, camp)
	if block != Colony.NOWHERE:
		taken -= B.KEPT_AT_CAMP  # Something to eat there.
	if taken >= B.LOAD[B.Good.FOOD] or (taken > 0 and block == Colony.NOWHERE):
		var store := Hauling.closest_storehouse(sim, camp, claims, B.LOAD[B.Good.FOOD])
		if store == null:
			store = sim.buildings[0]
		return Hauling.start_haul(sim, settler, B.Good.FOOD, taken, camp.cell, camp.id, store.id)
	if block == Colony.NOWHERE or camp.room() <= 0:
		return false
	var spot := _stand_in(sim, settler, block)
	if spot == Colony.NOWHERE:
		return false
	settler.task = Settler.Task.HUNT
	settler.to_id = camp.id
	settler.target = spot
	settler.path = sim.map.find_path(settler.cell(), spot)
	return true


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
	var block := best_block(sim, camp) if camp != null else Colony.NOWHERE
	if camp == null or block == Colony.NOWHERE or camp.room() <= 0:
		settler.clear_task()
		return
	camp.making += 1
	settler.load += 1
	if camp.making >= ticks_for_a_deer(sim, camp):
		camp.making = 0
		sim.map.deer[block] -= B.DEER
		camp.add(B.Good.FOOD, 1)
		sim.deer_taken += 1
		settler.clear_task()
	elif settler.load >= B.HUNT_STINT:
		settler.clear_task()


## Once a day: a camp with no deer left within reach sends its hunters home, once they
## have carried away what they took, and doesn't ask for any until the deer come back.
static func dismiss_if_hunted_out(sim: Colony) -> void:
	for camp in sim.buildings:
		if camp.kind != Defs.HUNTING_CAMP or not camp.done:
			continue
		var has_deer := best_block(sim, camp) != Colony.NOWHERE
		if camp.spent and has_deer:
			camp.spent = false
		if camp.food() > 0 or has_deer:
			continue
		camp.spent = true
		if not sim.workers_at(camp.id).is_empty():
			Crews.free_people(sim, sim.workers_at(camp.id))
			sim.tell({"kind": "hunted_out", "name": camp.title()})
