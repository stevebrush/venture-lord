extends RefCounted
## On trial, in Survival (`sim.picks_work`): how good a place is to work at, which is how many of four things are near
## it: a bed, food, somewhere to pray and company. People choose the better places. See choosing.gd. Only work sites, which bring
## something in, need the four. Services look after people and buildings, and need nothing but their staff.
## It only asks, and never changes anything.

const B := preload("res://scripts/sim/balance.gd")
const Building := preload("res://scripts/sim/building.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Reach := preload("res://scripts/sim/reach.gd")

enum Part { BED, FOOD, FAITH, COMPANY }

## The work of a work site, besides minding hogs, and that of a service.
const WORK: Array[Defs.Job] = [Defs.Job.FELL, Defs.Job.FISH, Defs.Job.FARM, Defs.Job.HUNT, Defs.Job.SMOKE, Defs.Job.COOPER, Defs.Job.SPLIT, Defs.Job.DIG, Defs.Job.TAR]
const SERVICE: Array[Defs.Job] = [
	Defs.Job.COOK, Defs.Job.SERVE, Defs.Job.MEND, Defs.Job.BREW, Defs.Job.PINS, Defs.Job.NURSE, Defs.Job.PATROL, Defs.Job.GUARD, Defs.Job.BURY, Defs.Job.WATER,
]
const WITHIN := B.NEEDS_WITHIN  ## Cells, for all but food, a chapel and a nine-pin court. See reach.gd.
## What gives each, by Part. A tent is no bed, nor are the barrels at the landing place a meal, but there is food at an outpost.
const GIVEN_BY := [
	[Defs.BUNKHOUSE, Defs.HUT, Defs.HOUSE],
	[Defs.COOK_FIRE, Defs.KITCHEN, Defs.OUTPOST],
	[Defs.SAIL_CHURCH, Defs.CHAPEL],
	[Defs.PUBLIC_HOUSE, Defs.NINE_PINS],
]


## Whether a building gives one of them to those who work near it, now that it stands. `planned` counts what is being built too.
static func gives(building: Building, part: Part, planned := false) -> bool:
	if building.kind not in GIVEN_BY[part] or not (building.done or planned) or building.dismantling:
		return false
	return not building.is_shut()


## How far off a kind of building still counts.
static func within(kind: String) -> float:
	if kind in GIVEN_BY[Part.FOOD]:
		return B.EATS_WITHIN
	if kind == Defs.CHAPEL:
		return B.CHAPEL_WITHIN
	return B.PINS_WITHIN if kind == Defs.NINE_PINS else WITHIN


## Whether a building is near enough to count for a place of work.
static func is_near(sim: Colony, rect: Rect2i, building: Building) -> bool:
	return Reach.touches(building.rect(), within(building.kind), rect, sim.map)


## The closest place that gives one of them, however far off, or null. Any that is near enough comes before one that isn't. For food it is a cook fire or kitchen, if one is near
## enough, as nobody eats cold food from a store who can walk to a hot meal: see Food.go_to_eat().
static func closest(sim: Colony, rect: Rect2i, part: Part, planned := false) -> Building:
	if part == Part.FOOD:
		var cooks := _closest_of(sim, rect, part, planned, true)
		if cooks != null and is_near(sim, rect, cooks):
			return cooks
	return _closest_of(sim, rect, part, planned, false)


static func _closest_of(sim: Colony, rect: Rect2i, part: Part, planned: bool, only_cooks: bool) -> Building:
	var best: Building = null
	for each in sim.buildings:
		if each.rect() == rect or only_cooks and each.kind not in [Defs.COOK_FIRE, Defs.KITCHEN]:
			continue
		if not gives(each, part, planned):
			continue
		if best == null or is_near(sim, rect, each) and not is_near(sim, rect, best) or (
			is_near(sim, rect, each) == is_near(sim, rect, best) and Reach.gap(each.rect(), rect, sim.map) < Reach.gap(best.rect(), rect, sim.map)
		):
			best = each
	return best


## Those of the four that whoever works there has near.
static func parts(sim: Colony, rect: Rect2i, planned := false) -> Array[Part]:
	var found: Array[Part] = []
	for part: Part in Part.values():
		if sim.buildings.any(func(each: Building) -> bool: return gives(each, part, planned) and is_near(sim, rect, each)):
			found.append(part)
	return found


## Those that whoever works at a building has, with what it gives them itself: nobody at a public house lacks one.
static func parts_for(sim: Colony, building: Building, planned := false) -> Array[Part]:
	var near := parts(sim, building.rect(), planned)
	var found: Array[Part] = []
	for part: Part in Part.values():
		if near.has(part) or gives_itself(building, part):
			found.append(part)
	return found


## What a building needs near it, for those who work or live there.
static func wants(building: Building) -> Array[Part]:
	var found: Array[Part] = []
	if building.kind == Defs.HOMESTEAD:
		found.append(Part.FAITH)
	elif is_rated(building):
		for part: Part in Part.values():
			if not gives_itself(building, part):
				found.append(part)
	return found


## What its stars are for, those that it gives itself among them.
static func rated_for(building: Building) -> Array[Part]:
	var found: Array[Part] = []
	found.assign(Part.values())
	return found if is_rated(building) else wants(building)


## Whether nobody who works at a building lacks something, as they have it there. A cabin is only for its own crew.
static func gives_itself(building: Building, part: Part) -> bool:
	return building.kind in GIVEN_BY[part] or part == Part.BED and building.has_cabin()


## Whether a building is a work site once it stands, and so is rated.
static func is_rated(building: Building) -> bool:
	return building.def()["job"] in WORK or building.kind == Defs.HOG_PEN


## Whether it is a service with a staff, which comes wherever it stands.
static func is_service(building: Building) -> bool:
	return building.def()["job"] in SERVICE


## The work sites near enough to a building of some kind to have what it gives, if it stands here, and don't give
## it themselves. A church is for the couples of homesteads too.
static func served(sim: Colony, kind: String, rect: Rect2i) -> Array[Building]:
	var given := Part.values().filter(func(part: Part) -> bool: return kind in GIVEN_BY[part])
	return sim.buildings.filter(func(each: Building) -> bool:
		if each.dismantling or each.is_ruin() or each.rect() == rect or not Reach.touches(rect, within(kind), each.rect(), sim.map):
			return false
		if each.kind == Defs.HOMESTEAD:
			return given.has(Part.FAITH)
		return is_rated(each) and given.any(func(part: Part) -> bool: return not gives_itself(each, part))
	)


## Whatever gives one of the four, now or once it is built.
static func givers(sim: Colony, part: Part) -> Array[Building]:
	return sim.buildings.filter(func(each: Building) -> bool: return gives(each, part, true))


## The cells that one of the four reaches, now or once it is built.
static func covered(sim: Colony, part: Part) -> Dictionary[Vector2i, int]:
	var found: Dictionary[Vector2i, int] = {}
	for each in givers(sim, part):
		for cell in Reach.cells(each.rect(), within(each.kind), sim.map):
			found[cell] = 1
	return found


## How many of the four reach each cell that any does.
static func worth(sim: Colony) -> Dictionary[Vector2i, int]:
	var found: Dictionary[Vector2i, int] = {}
	for part: Part in Part.values():
		for cell in covered(sim, part):
			found[cell] = found.get(cell, 0) + 1
	return found


## The places that want one of the four: open ones where people work, and the homesteads for a church.
static func wanting(sim: Colony, part: Part) -> Array[Building]:
	return sim.buildings.filter(func(each: Building) -> bool:
		return (each.done or each.is_field()) and not each.dismantling and not each.closed and not each.is_ruin() and wants(each).has(part)
	)


## Those of them that will have none, even once all that has been begun is built.
static func lacking(sim: Colony, part: Part) -> Array[Building]:
	return wanting(sim, part).filter(func(each: Building) -> bool: return not parts(sim, each.rect(), true).has(part))


## The part that a kind of building is there to give to the places near it, or -1.
static func part_of(kind: String) -> int:
	for part: Part in Part.values():
		if kind in GIVEN_BY[part] and kind != Defs.OUTPOST:
			return part
	return -1
