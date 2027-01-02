extends RefCounted
## Fields, where people choose their own work, which the code calls farms, as `Defs.FIELD` is that of the older rules. Each is a fenced field, always
## of the same size, with a small shed for tools in one corner. Its harvest lies there only until it is carried to the stores. What grows there,
## and when, is in crops.gd and crop.gd, and the daily work of it in farming.gd. See docs/farming-plan.md.
##
## `Building.rect()` is the shed, and `Building.field()` all that the fence goes round. `Building.land` is every cell of that which could
## be farmed, with the work done on it so far: TILL or more is dug, less than 0 is what it still takes to clear a tree, and LEFT is a tree
## that the player wants left alone. Nothing grows on the rest, such as marsh. `Building.sown` is where this year's crop grows.

const B := preload("res://scripts/sim/balance.gd")
const Building := preload("res://scripts/sim/building.gd")
const Choosing := preload("res://scripts/sim/choosing.gd")
const Claims := preload("res://scripts/sim/claims.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Crop := preload("res://scripts/sim/crop.gd")
const Crops := preload("res://scripts/sim/crops.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Farming := preload("res://scripts/sim/farming.gd")
const Gifts := preload("res://scripts/sim/gifts.gd")
const Hauling := preload("res://scripts/sim/hauling.gd")
const Palisade := preload("res://scripts/sim/palisade.gd")
const Settler := preload("res://scripts/sim/settler.gd")
const Tasks := preload("res://scripts/sim/tasks.gd")
const Town := preload("res://scripts/sim/town.gd")
const WorldMap := preload("res://scripts/sim/world_map.gd")

## What is done about the trees inside the fence.
enum Trees { FELL, RING, LEAVE }

const LEFT := -1000000
const FEWEST := 24  ## Cells that a farm has to have to be worth it.
const TILL := 5 * B.TICKS_PER_DAY / 4  ## Work for one person to dig a cell.
const FELL := 4 * B.TICKS_PER_DAY  ## To cut a tree down and drag it off,
const FELLED := 3  ## and the lumber that is any use. The rest is burned where it fell.
const RING := B.TICKS_PER_DAY / 2  ## To cut a ring through the bark.
const IN_SHADE := 50  ## Percent of a crop under a tree that was ringed.
const OLD_FIELD := 16  ## Cells of the field that the numbers in Crops.KINDS are for.
const GIVES := 60  ## Percent of what each of those cells gives.
const FEW_DUG := 4  ## Days until there is enough dug to be worth sowing.
const CATCHES := 8  ## Ticks for fire to get from one square of a crop to the next,
const BURNS := 45  ## and for a square to burn.
const LAST_DAYS := 8  ## With so many left to sow, they stop digging and sow what is ready.


static func is_dug(farm: Building, cell: Vector2i) -> bool:
	return farm.land.get(cell, 0) >= TILL


static func dug(farm: Building) -> Array[Vector2i]:
	var found: Array[Vector2i] = []
	for cell in farm.land:
		if farm.land[cell] >= TILL:
			found.append(cell)
	return found


## Cells that are still to be dug.
static func undug(farm: Building) -> Array[Vector2i]:
	var found: Array[Vector2i] = []
	for cell in farm.land:
		if farm.land[cell] != LEFT and farm.land[cell] < TILL:
			found.append(cell)
	return found


# --- Its ground ---------------------------------------------------------------


## Where the corner of the shed goes, for the middle of the field to be at a cell.
static func corner_for(middle: Vector2i, facing: int) -> Vector2i:
	var all := Building.field_round(Rect2i(Vector2i.ZERO, Defs.size_of(Defs.FARM, facing)), facing)
	return middle - all.position - all.size / 2


## Why a farm can't have this ground, or "" if it can. Marsh, trees and the like are no reason.
static func place_problem(sim: Colony, shed: Rect2i, facing: int) -> String:
	var all := Building.field_round(shed, facing)
	for cell in WorldMap.cells_in(all):
		if not sim.map.in_bounds(cell):
			return "That's off the edge of the map."
		if not sim.map.is_explored(cell):
			return "Nobody has been there yet."
		if sim.map.roads.has(cell) or sim.map.road_plan.has(cell):
			return "There is a road here."
	if not Town.is_gone(sim) and WorldMap.distance(sim.map.town, sim.map.town.clamp(all.position, all.end - Vector2i.ONE)) < B.TOWN_KEEPS:
		return "This is your neighbors' land."
	for each in sim.buildings:
		if each.kind == Defs.PALISADE:
			if Palisade.cells(each).any(all.has_point):
				return "The palisade is in the way."
		elif WorldMap.cells_in(all.intersection(each.rect())).size() > 0 or each.is_farm() and not each.land.is_empty() and each.field().intersects(all):
			return "The %s is in the way." % each.title().to_lower()
	return "Too little of this can be farmed." if workable(sim, all, shed).size() < FEWEST else ""


## The cells inside the fence that could be farmed, trees or no trees, and that people can get to from the shed without leaving it.
static func workable(sim: Colony, all: Rect2i, shed: Rect2i) -> Array[Vector2i]:
	var found: Array[Vector2i] = []
	var within := WorldMap.cells_in(all)
	for cell in within:
		if not shed.has_point(cell) and _grows(sim, cell):
			found.append(cell)
	return _joined(sim, found, within, shed)


## Those of some cells that people can walk to from the shed without leaving the field. Only water cuts land off.
static func _joined(sim: Colony, cells: Array[Vector2i], within: Array[Vector2i], shed: Rect2i) -> Array[Vector2i]:
	var left: Dictionary[Vector2i, bool] = {}
	for cell in within:
		if sim.map.in_bounds(cell) and (not sim.map.is_water(cell) or sim.map.terrain_at(cell) == WorldMap.Terrain.FORD):
			left[cell] = true
	var next: Array[Vector2i] = WorldMap.cells_in(shed)
	var there: Dictionary[Vector2i, bool] = {}
	while not next.is_empty():
		for cell in WorldMap.cells_in(Rect2i(next.pop_back() - Vector2i.ONE, Vector2i.ONE * 3)):
			if left.has(cell) and not there.has(cell):
				there[cell] = true
				next.append(cell)
	return cells.filter(func(cell: Vector2i) -> bool: return there.has(cell))


static func _grows(sim: Colony, cell: Vector2i) -> bool:
	var map := sim.map
	if not map.in_bounds(cell) or map.is_water(cell) or map.spring == cell or map.rill.has(cell):
		return false
	return map.terrain_at(cell) not in [WorldMap.Terrain.MARSH, WorldMap.Terrain.SAND] and map.slope_at(cell) <= Crops.HILL_SLOPE


## How good each square inside the fence is, for the player to see while it is placed.
enum Square { NOTHING, ORDINARY, DARK }


## Every square but the shed's. Those where nothing grows, and those that keep the farm from going there, are NOTHING.
static func squares(sim: Colony, farm: Building) -> Dictionary[Vector2i, Square]:
	var all := farm.field()
	var found: Dictionary[Vector2i, Square] = {}
	for cell in WorldMap.cells_in(all):
		if sim.map.in_bounds(cell) and not farm.rect().has_point(cell):
			var is_open := farm.land.has(cell) and sim.map.is_explored(cell) and not sim.map.roads.has(cell) and not sim.map.road_plan.has(cell)
			is_open = is_open and (Town.is_gone(sim) or WorldMap.distance(sim.map.town, cell) >= B.TOWN_KEEPS)
			found[cell] = Square.NOTHING if not is_open else Square.DARK if sim.map.dark.has(cell) else Square.ORDINARY
	for each in sim.buildings:
		if each.id == farm.id:
			continue
		for cell: Vector2i in Palisade.cells(each) if each.kind == Defs.PALISADE else each.ground():
			if found.has(cell):
				found[cell] = Square.NOTHING
	return found


## Those of its squares that have a tree to deal with, or one that is left alone.
static func wooded(sim: Colony, farm: Building) -> Array[Vector2i]:
	var found: Array[Vector2i] = []
	for cell in farm.land:
		if sim.map.trees.has(cell) and not sim.map.girdled.has(cell):
			found.append(cell)
	return found


## Those inside the fence where nothing will ever grow.
static func lost(farm: Building) -> Array[Vector2i]:
	return WorldMap.cells_in(farm.field()).filter(func(cell: Vector2i) -> bool: return not farm.land.has(cell) and not farm.rect().has_point(cell))


## Draws up the field of a farm that is being planned.
static func lay_out(sim: Colony, farm: Building) -> void:
	farm.land = {}
	var soil := 0
	for cell in workable(sim, farm.field(), farm.rect()):
		farm.land[cell] = 0
		soil += sim.map.soil_at(cell)
	farm.crop.soil = soil / maxi(1, farm.land.size())
	farm.crop.natural = farm.crop.soil
	farm.crop.planned = false
	set_trees(sim, farm, farm.clearing)


## What is to be done about its trees. What was done so far is kept.
static func set_trees(sim: Colony, farm: Building, how: int) -> void:
	farm.clearing = how
	for cell in wooded(sim, farm):
		var was: int = farm.land[cell]
		if how == Trees.LEAVE:
			farm.land[cell] = LEFT
		else:
			var takes := RING if how == Trees.RING else FELL
			farm.land[cell] = maxi(was, -takes) if was < 0 and was != LEFT else -takes
	look_over(sim, farm)
	Crops.set_kind(farm, farm.crop.kind)


## Works out what its land is worth, and lets them have any that there is no tree on any more.
static func look_over(sim: Colony, farm: Building) -> void:
	for cell in farm.land:
		if farm.land[cell] < 0 and (not sim.map.trees.has(cell) or sim.map.girdled.has(cell)):
			farm.land[cell] = 0
	farm.tended = farm.land.values().filter(func(done: int) -> bool: return done != LEFT).size()
	farm.worth = worth(sim, farm, farm.land.keys().filter(func(cell: Vector2i) -> bool: return farm.land[cell] != LEFT))


## What so much ground gives, where each good cell is 100.
static func worth(sim: Colony, farm: Building, cells: Array, clearing := -1) -> int:
	var how := farm.clearing if clearing < 0 else clearing
	var total := 0
	for cell: Vector2i in cells:
		var each := Crops.HILL_HARVEST if sim.map.slope_at(cell) > 0 else 100
		if sim.map.trees.has(cell) and (sim.map.girdled.has(cell) or how == Trees.RING):
			each = each * IN_SHADE / 100
		total += each
	return total


## Barrels from ground worth so much, on soil of 100.
static func harvest(kind: int, worth_of_it: int) -> int:
	return int(Crops.KINDS[kind]["harvest"]) * worth_of_it * GIVES / (OLD_FIELD * 10000)


## Why trees can't be dealt with like this, or "" if they can.
static func clearing_problem(sim: Colony, how: int) -> String:
	return "The neighbors know how." if how == Trees.RING and not Gifts.knows(sim, Gifts.Gift.GIRDLING) else ""


static func clear_trees(sim: Colony, id: int, how: int) -> String:
	var farm := sim.building_by_id(id)
	if farm == null or not farm.is_farm() or farm.dismantling or how not in Trees.values():
		return "There is no field there."
	if clearing_problem(sim, how) != "":
		return clearing_problem(sim, how)
	set_trees(sim, farm, how)
	_call_off(sim, farm)
	sim.revision += 1
	Choosing.look_round(sim)
	return ""


static func _call_off(sim: Colony, farm: Building) -> void:
	for id in sim.workers_at(farm.id):
		var settler := sim.settler_by_id(id)
		if settler.task == Settler.Task.FARM:
			settler.clear_task()


# --- Working it --------------------------------------------------------------


## Whether they should put seed in the ground now: all of it is dug, or there is hardly any time left to sow.
static func is_ready(sim: Colony, farm: Building) -> bool:
	if not Crops.can_sow(sim, farm) or dug(farm).is_empty():
		return false
	return undug(farm).is_empty() or Crops.days_left(sim, farm.crop.kind) <= LAST_DAYS


## Whether there is anything to do on it besides the crop itself.
static func wants_digging(farm: Building) -> bool:
	return not undug(farm).is_empty()


## Days until all of it is dug, if everyone who fits works on it.
static func days_to_dig(sim: Colony, farm: Building) -> int:
	return ceili(digging(sim, farm) / (hands(farm) * B.TICKS_PER_DAY * sim.work_speed / 100.0))


## Work there is left in clearing and digging it, in person-ticks.
static func digging(sim: Colony, farm: Building) -> int:
	var left := 0
	for cell in undug(farm):
		left += TILL - farm.land[cell]
	return left


## How many can work on it: one for so many cells.
static func hands(farm: Building) -> int:
	return farm.workers_full()


## Takes settlers to lumber that lies in the way, or to the next cell to dig.
static func find_digging(sim: Colony, settler: Settler, claims: Claims, farm: Building) -> bool:
	for key in sim.piles:
		var at := Vector2i(key.x, key.y)
		if key.z != B.Good.TIMBER or not farm.land.has(at):
			continue
		var count: int = sim.piles[key] - claims.piles.get(key, 0)
		if count > 0:
			var store := _lumber_store(sim, at)
			if store != null:
				return Hauling.start_haul(sim, settler, B.Good.TIMBER, count, at, Settler.FROM_GROUND, store.id)
	return wants_digging(farm) and Tasks.start_at(sim, settler, Settler.Task.FARM, farm.id)


static func _lumber_store(sim: Colony, from: Vector2i) -> Building:
	var best: Building = null
	for each in sim.buildings:
		if each.keeps(B.Good.TIMBER) and each.room() > 0 and not each.dismantling and (best == null or WorldMap.distance(each.cell, from) < WorldMap.distance(best.cell, from)):
			best = each
	return best


## The cell to go to next: one to dig, or along the rows of what grows.
static func next_cell(sim: Colony, settler: Settler, farm: Building) -> Vector2i:
	if _is_to_dig(sim, farm):
		var taken: Dictionary[Vector2i, bool] = {}
		for id in sim.workers_at(farm.id):
			if id != settler.id and sim.settler_by_id(id).task == Settler.Task.FARM:
				taken[sim.settler_by_id(id).target] = true
		var best := Colony.NOWHERE
		var least := INF
		for cell in undug(farm):
			# What is begun first, and then what lies nearest to them and to the shed.
			var gap := WorldMap.distance(cell, settler.cell()) + WorldMap.distance(cell, farm.rect().get_center()) * 0.5 - (20.0 if farm.land[cell] > 0 or farm.land[cell] not in [0, LEFT, -FELL, -RING] else 0.0)
			if gap < least and not taken.has(cell) and sim.map.reachable(settler.cell(), cell):
				best = cell
				least = gap
		return best
	var rows := in_rows(farm.sown.keys() if farm.crop.state != Crop.State.NONE else dug(farm))
	if rows.is_empty():
		return Colony.NOWHERE
	var here := rows.find(settler.cell())
	if here >= 0:
		return rows[(here + 1) % rows.size()]
	var others := sim.workers_at(farm.id)
	return rows[maxi(0, others.find(settler.id)) * rows.size() / maxi(1, others.size())]


## Cells in the order that someone would walk them: up one row and down the next.
static func in_rows(cells: Array) -> Array[Vector2i]:
	var rows: Array[Vector2i] = []
	rows.assign(cells)
	rows.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return a.y < b.y if a.y != b.y else (a.x < b.x if posmod(a.y, 2) == 0 else a.x > b.x)
	)
	return rows


## Whether they dig now, and don't sow, weed or pick.
static func _is_to_dig(sim: Colony, farm: Building) -> bool:
	match farm.crop.state:
		Crop.State.NONE:
			return wants_digging(farm) and not is_ready(sim, farm)
		Crop.State.GROWING:
			return wants_digging(farm) and farm.crop.weeds() < B.HOE_STINT
	return false


## Clears and digs the cell that someone went to. Returns false if there is something else to do there.
static func dig(sim: Colony, settler: Settler, farm: Building) -> bool:
	if not _is_to_dig(sim, farm):
		return false
	var cell := settler.target
	if not farm.land.has(cell) or farm.land[cell] == LEFT or farm.land[cell] >= TILL:
		settler.clear_task()
		return true
	farm.land[cell] += 1
	if farm.land[cell] == 0 and sim.map.trees.has(cell) and not sim.map.girdled.has(cell):
		if farm.clearing == Trees.RING:
			sim.map.girdled[cell] = true
			sim.revision += 1
		else:
			sim.map.fell_tree(cell)
			sim.map.stumps.erase(cell)
			sim.trees_felled += 1
			sim.loads_cut += FELLED
			Hauling.add_pile(sim, cell, B.Good.TIMBER, FELLED)
			sim.revision += 1
			look_over(sim, farm)
			settler.clear_task()
	elif farm.land[cell] >= TILL:
		sim.map.stumps.erase(cell)
		sim.revision += 1
		settler.clear_task()
	if settler.task == Settler.Task.FARM:
		Tasks.end_stint(settler, B.DIG_STINT)
	return true


## The seed goes into all that is dug, or as much of it as there is seed for, starting by the shed.
static func sow(sim: Colony, farm: Building) -> void:
	var crop := farm.crop
	var ready := dug(farm)
	crop.seed = mini(sim.seeds[crop.kind], ceili(ready.size() / float(Crops.SEED_CELLS)))
	sim.seeds[crop.kind] -= crop.seed
	var shed := farm.rect().get_center()
	ready.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return a.distance_squared_to(shed) < b.distance_squared_to(shed) if a.distance_squared_to(shed) != b.distance_squared_to(shed) else a < b
	)
	farm.sown = {}
	farm.burnt = {}
	for cell in ready.slice(0, crop.seed * Crops.SEED_CELLS):
		farm.sown[cell] = true
	crop.cells = farm.sown.size()
	crop.full = harvest(crop.kind, worth(sim, farm, farm.sown.keys()))


# --- Fire --------------------------------------------------------------------


## Whether raiders can burn what grows there.
static func can_burn(farm: Building) -> bool:
	return farm.is_farm() and farm.done and farm.crop.state in [Crop.State.GROWING, Crop.State.RIPE] and not farm.sown.is_empty() and farm.alight.is_empty()


## Somebody has put a torch to the crop where he stands, or right beside him. It gets `reach` squares from there, each way.
static func light(sim: Colony, farm: Building, at: Vector2i, reach: int) -> void:
	for cell in farm.sown:
		if cell.distance_squared_to(at) <= 2 and (not farm.alight.has(cell) or farm.alight[cell].y < reach):
			farm.alight[cell] = Vector2i(0, reach)
			sim.revision += 1
			return


## A tick of every field that burns. What is burned is gone, and the rest can still be picked. The shed is never burned.
static func burn(sim: Colony) -> void:
	for farm in sim.buildings:
		if farm.alight.is_empty():
			continue
		for cell: Vector2i in farm.alight.keys():
			farm.alight[cell].x += 1
			if farm.alight[cell].x == CATCHES and farm.alight[cell].y > 0:
				for way in WorldMap.ORTHOGONAL:
					if farm.sown.has(cell + way) and not farm.alight.has(cell + way):
						farm.alight[cell + way] = Vector2i(0, farm.alight[cell].y - 1)
						sim.revision += 1
			elif farm.alight[cell].x >= BURNS:
				farm.alight.erase(cell)
				farm.sown.erase(cell)
				farm.burnt[cell] = true
				farm.crop.burn_down(farm.sown.size())
				sim.revision += 1
		if farm.sown.is_empty():
			farm.alight = {}
			farm.crop.freeze()
			Crops.clear(farm)
			Farming.stop_farming(sim, farm)
			Choosing.look_round(sim)


## Work for one person to sow it.
static func sowing(farm: Building) -> int:
	return B.SOW_TICKS * maxi(1, farm.sown.size()) / OLD_FIELD


static func new_day(sim: Colony) -> void:
	for farm in sim.buildings:
		if farm.is_farm() and farm.land.values().any(func(done: int) -> bool: return done < 0):
			look_over(sim, farm)
