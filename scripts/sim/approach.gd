extends RefCounted
## How raiders could get to a place, with the walls as they are. There is no inside or outside to
## a wall: it only stands between one piece of land and another. With every gate shut, the walls cut the land
## into parts. Whatever part their town is in, they can walk to all of it. They have to climb to the
## rest, or force a gate, or come round by water. See palisade.gd for the walls themselves.

const Homesteads := preload("res://scripts/sim/homesteads.gd")
const Building := preload("res://scripts/sim/building.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Militia := preload("res://scripts/sim/militia.gd")
const Palisade := preload("res://scripts/sim/palisade.gd")
const Settler := preload("res://scripts/sim/settler.gd")
const Tasks := preload("res://scripts/sim/tasks.gd")
const W := preload("res://scripts/sim/war_balance.gd")
const WorldMap := preload("res://scripts/sim/world_map.gd")

## WALK also if there is no wall at all. CLIMB is where no bulwark protects a wall, WATER where the walls keep them off
## but the shore is open, and HELD where there is no good way.
enum Way { WALK, WATER, CLIMB, HELD }

const ROUND: Array[Vector2i] = [
	Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1), Vector2i(1, 1), Vector2i(-1, 1), Vector2i(-1, -1), Vector2i(1, -1),
]
const NO_LAND := -1  ## A wall, water or a bluff.
const TOGETHER := 12.0  ## Cells. Things this close count as one place to attack.


## The parts that the walls make of the land. Buildings make no difference to it.
class Lay:
	var parts := PackedInt32Array()  ## For each cell, which part it is in, or NO_LAND. Empty with no walls.
	var beyond := 0  ## The part that raiders come from.
	var ours: Dictionary[int, bool] = {}  ## Those that would be one with it, if there were no walls.
	var scraps: Dictionary[int, bool] = {}  ## Those that are only a bit of bank between a wall and the water.
	## For each cell of a wall, the parts right beside it, with the closest cell of each.
	var beside: Dictionary[Vector2i, Dictionary] = {}

	func part_at(cell: Vector2i) -> int:
		if not WorldMap.WHOLE.has_point(cell):
			return NO_LAND
		return 0 if parts.is_empty() else parts[WorldMap.index_of(cell)]

	## Whether a wall keeps raiders from walking there.
	func is_behind(cell: Vector2i) -> bool:
		var part := part_at(cell)
		return part != beyond and ours.has(part)

	func is_scrap(cell: Vector2i) -> bool:
		return scraps.has(part_at(cell))

	## The parts of the walls that they would come up against on their way from one part to another, each with the cell on the
	## far side from them and the one on theirs. If there are walls within walls, it is the outermost.
	func between(from: int, to: int) -> Dictionary[Vector2i, Array]:
		var found: Dictionary[Vector2i, Array] = {}
		if from == to:
			return found
		var joined: Dictionary[int, bool] = {to: true}
		var next: Array[int] = [to]
		while not next.is_empty():
			var part: int = next.pop_back()
			for cell in beside:
				if beside[cell].has(part):
					for other: int in beside[cell]:
						if other != from and not joined.has(other):
							joined[other] = true
							next.append(other)
		for cell in beside:
			if beside[cell].has(from):
				for part: int in beside[cell]:
					if part != from and joined.has(part):
						found[cell] = [beside[cell][part], beside[cell][from]]
						break
		return found


## How it lies now. It is worked out again only when a wall or gate has changed.
static func lay(sim: Colony) -> Lay:
	if sim.war.lay == null:
		var cells: Array[Vector2i] = []
		for wall in Palisade.standing(sim):
			cells.append_array(wall.up.keys())
		sim.war.lay = _work_out(sim, cells)
	return sim.war.lay


## How it would lie once this was up too, and whatever has been begun. `made` can be null.
static func lay_with(sim: Colony, made: Building) -> Lay:
	var walls := _walls_with(sim, made)
	var known := ""
	var cells: Array[Vector2i] = []
	for wall in walls:
		known += "%s%s%d;" % [wall.corners, wall.gates, wall.posts.size()]
		cells.append_array(Palisade.cells(wall))
	if sim.war.ahead == null or sim.war.ahead_for != known:
		sim.war.ahead = _work_out(sim, cells)
		sim.war.ahead_for = known
	return sim.war.ahead


static func _walls_with(sim: Colony, made: Building) -> Array[Building]:
	var walls := Palisade.standing(sim).filter(func(each: Building) -> bool: return not each.dismantling and (made == null or each.id != made.edits))
	if made != null and not walls.has(made):
		walls.append(made)
	return walls


static func _work_out(sim: Colony, blocked: Array[Vector2i]) -> Lay:
	var land := Lay.new()
	if blocked.is_empty():
		return land
	var ground := sim.map.ground_regions([] as Array[Vector2i])
	land.parts = sim.map.ground_regions(blocked)
	var home := ground[WorldMap.index_of(Tasks.gathering_cell(sim))]
	var sizes: Dictionary[int, int] = {}
	for i in ground.size():
		if ground[i] == home and land.parts[i] >= 0:
			sizes[land.parts[i]] = sizes.get(land.parts[i], 0) + 1
	for part in sizes:
		land.ours[part] = true
	land.beyond = land.part_at(sim.map.town)
	if not sizes.has(land.beyond):  # The town is across the water, or on the coast of another land.
		land.beyond = NO_LAND
		for part in sizes:
			if land.beyond == NO_LAND or sizes[part] > sizes[land.beyond]:
				land.beyond = part
	_find_scraps(sim, land, sizes)
	for cell in blocked:
		var those := {}
		for step in ROUND:
			var part := land.part_at(cell + step)
			if part != NO_LAND and not those.has(part):
				those[part] = cell + step
		land.beside[cell] = those
	return land


static func _find_scraps(sim: Colony, land: Lay, sizes: Dictionary[int, int]) -> void:
	for part in sizes:
		if part != land.beyond and sizes[part] < W.SCRAP and land.part_at(Tasks.gathering_cell(sim)) != part:
			land.scraps[part] = false
	if land.scraps.is_empty():
		return
	for i in land.parts.size():
		if land.scraps.has(land.parts[i]):
			var cell := Vector2i(i % WorldMap.SIZE, i / WorldMap.SIZE)
			if WorldMap.ORTHOGONAL.any(func(step: Vector2i) -> bool: return WorldMap.WHOLE.has_point(cell + step) and sim.map.is_water(cell + step)):
				land.scraps[land.parts[i]] = true
	for building in sim.buildings:
		if building.done and not Palisade.is_part(building):
			land.scraps.erase(land.part_at(building.cell))
	for part: int in land.scraps.keys():
		if not land.scraps[part]:
			land.scraps.erase(part)


## Whether raiders couldn't walk here, once the gates are shut.
static func is_behind(sim: Colony, cell: Vector2i) -> bool:
	return sim.war.is_on and lay(sim).is_behind(cell)


# --- What there is to attack -------------------------------------------------


## Whether raiders would think of it: where people live, or keep their food. Outposts are far from any help.
static func matters(building: Building) -> bool:
	return building.done and not Palisade.is_part(building) and building.kind != Defs.OUTPOST and (building.def()["covered"] or building.is_food_store())


## How much there is at a building for them: the people who live there, and food. Those with no roof are by the landing place.
static func worth(sim: Colony, building: Building) -> int:
	var people := sim.settlers.filter(func(each: Settler) -> bool: return each.home == building.id).size()
	if building == sim.buildings[0]:
		people = sim.settlers.filter(func(each: Settler) -> bool: return each.home == 0 and each.site >= 0).size()
	return people + (15 + mini(30, building.food() / 10) if building.is_food_store() else Homesteads.RAIDERS_WANT if building.kind == Defs.HOMESTEAD else 1)


## Where to stand by a building, and not in a gate right beside it, with the walls as in `land`, or as they are now. For the
## landing place, it is the middle of the camp.
static func place_by(sim: Colony, building: Building, land: Lay = null) -> Vector2i:
	if building == sim.buildings[0]:
		return Tasks.gathering_cell(sim)
	var cells := sim.map.cells_beside(building.rect())
	if land == null:
		land = lay(sim)
	for cell in cells:
		if land.part_at(cell) != NO_LAND:
			return cell
	return cells[0] if not cells.is_empty() else Tasks.gathering_cell(sim)


## The place that is worth most to them, with all that is close by and on the same side of any wall. `ease` gives how much
## that counts for, in percent, for how they could get there. Leave it out for the middle of the colony.
static func best_place(sim: Colony, ease := {}) -> Vector2i:
	var land := lay(sim)
	var those := sim.buildings.filter(matters)
	var places: Array[Vector2i] = []
	var worths: Array[int] = []
	for each: Building in those:
		places.append(place_by(sim, each))
		worths.append(worth(sim, each))
	var best := Tasks.gathering_cell(sim)
	var most := 0
	for i in places.size():
		var total := 0
		for j in places.size():
			if land.part_at(places[i]) == land.part_at(places[j]) and WorldMap.distance(places[i], places[j]) <= TOGETHER:
				total += worths[j]
		total *= int(ease.get(way_to(sim, places[i]), 100)) if not ease.is_empty() else 100
		if total > most:
			most = total
			best = places[i]
	return best


# --- How they would get there ------------------------------------------------


## The best way to a place for raiders, with those who are at the bulwarks now.
static func way_to(sim: Colony, place: Vector2i) -> Way:
	var land := lay(sim)
	if not land.is_behind(place):
		return Way.WALK
	if way_over(sim, land.beyond, land.part_at(place)) == Way.CLIMB:
		return Way.CLIMB
	return Way.WATER if not landings(sim, land, place, manned(sim)).is_empty() else Way.HELD


## The same for those who are in one part of the land already, and have no canoes.
static func way_over(sim: Colony, from: int, to: int) -> Way:
	if from == to:
		return Way.WALK
	var posts := lay(sim).between(from, to)
	return Way.CLIMB if Palisade.bare(sim).any(func(cell: Vector2i) -> bool: return posts.has(cell)) else Way.HELD


## Whether a wall keeps them from walking to the middle of the colony, and they couldn't simply come round it by water.
static func is_walled(sim: Colony) -> bool:
	return way_to(sim, best_place(sim)) in [Way.CLIMB, Way.HELD]


## The bulwarks with men at them. A watchtower keeps nobody from landing.
static func manned(sim: Colony) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for bulwark in Militia.on_walls(sim):
		if not Militia.guards_at(sim, bulwark.cell).is_empty():
			cells.append(bulwark.cell)
	return cells


## Where they could get out of canoes to go to a place: anywhere on the shore of the part it is in that isn't right
## beside it, nor where men at a bulwark, any of `kept`, would shoot at them as they landed.
static func landings(sim: Colony, land: Lay, place: Vector2i, kept: Array[Vector2i], within := W.LANDS_WITHIN) -> Array[Vector2i]:
	var found: Array[Vector2i] = []
	var part := land.part_at(place)
	for cell in WorldMap.cells_in(Rect2i(place, Vector2i.ONE).grow(int(within))):
		if not WorldMap.WHOLE.has_point(cell) or sim.map.is_water(cell) or not sim.map.is_walkable(cell) or land.part_at(cell) != part:
			continue
		if WorldMap.distance(cell, place) < W.HANGS_BACK or not WorldMap.ORTHOGONAL.any(func(step: Vector2i) -> bool: return WorldMap.WHOLE.has_point(cell + step) and sim.map.is_water(cell + step)):
			continue
		if not kept.any(func(bulwark: Vector2i) -> bool: return WorldMap.distance(bulwark, cell) <= W.SHORE_KEPT):
			found.append(cell)
	return found if found.size() >= W.LANDS_ROOM else [] as Array[Vector2i]


## What a wall that is planned, or stands, would do: which buildings raiders could still "walk" to, how many it is a matter
## of in "all", and whether they could come by "water" to any that they couldn't walk to, with men at every bulwark.
static func with_wall(sim: Colony, made: Building) -> Dictionary:
	var land := lay_with(sim, made)
	var kept: Array[Vector2i] = []
	for wall in _walls_with(sim, made):
		kept.append_array(wall.bulwarks)
	var those := sim.buildings.filter(matters)
	var open: Array[Building] = []
	var by_water := false
	for each: Building in those:
		var place := place_by(sim, each, land)
		if not land.is_behind(place):
			open.append(each)
		elif not by_water:
			by_water = not landings(sim, land, place, kept).is_empty()
	return {"walk": open, "all": those.size(), "water": by_water}
