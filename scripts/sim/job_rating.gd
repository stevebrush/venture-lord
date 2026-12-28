extends RefCounted
## On trial, in Survival (`sim.picks_work`): how good a place is to work at, which is how many of four things are near
## it: a bed, food, somewhere to pray and company. People choose the better places. See choosing.gd.
## It only asks, and never changes anything.

const B := preload("res://scripts/sim/balance.gd")
const Building := preload("res://scripts/sim/building.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Kitchens := preload("res://scripts/sim/kitchens.gd")

enum Part { BED, FOOD, FAITH, COMPANY }

const WITHIN := B.EATS_WITHIN  ## Cells, from the middle of one to the middle of the other.
## What gives each, by Part. A tent is no bed, but there is food at the landing place and at an outpost.
const GIVEN_BY := [
	[Defs.BUNKHOUSE, Defs.HOUSE],
	[Defs.COOK_FIRE, Defs.KITCHEN, Defs.LANDING, Defs.OUTPOST],
	[Defs.SAIL_CHURCH, Defs.CHAPEL],
	[Defs.PUBLIC_HOUSE],
]


## Whether a building gives one of them to those who work near it, now that it stands. `planned` counts what is being built too.
static func gives(building: Building, part: Part, planned := false) -> bool:
	if building.kind not in GIVEN_BY[part] or not (building.done or planned) or building.dismantling:
		return false
	return building.kind == Defs.LANDING or not building.is_shut()  # Shutting that only stops people carrying from it.


static func gap(from: Rect2i, to: Rect2i) -> float:
	return Kitchens.middle(from).distance_to(Kitchens.middle(to))


## The closest place that gives one of them, however far off, or null. For food it is a cook fire or kitchen, if one is near
## enough, as nobody eats cold food from a store who can walk to a hot meal: see Food.go_to_eat().
static func closest(sim: Colony, rect: Rect2i, part: Part, planned := false) -> Building:
	if part == Part.FOOD:
		var cooks := _closest_of(sim, rect, part, planned, true)
		if cooks != null and gap(rect, cooks.rect()) <= WITHIN:
			return cooks
	return _closest_of(sim, rect, part, planned, false)


static func _closest_of(sim: Colony, rect: Rect2i, part: Part, planned: bool, only_cooks: bool) -> Building:
	var best: Building = null
	for each in sim.buildings:
		if each.rect() == rect or only_cooks and each.kind not in [Defs.COOK_FIRE, Defs.KITCHEN]:
			continue
		if gives(each, part, planned) and (best == null or gap(rect, each.rect()) < gap(rect, best.rect())):
			best = each
	return best


## Those of the four that whoever works there has near.
static func parts(sim: Colony, rect: Rect2i, planned := false) -> Array[Part]:
	var found: Array[Part] = []
	for part: Part in Part.values():
		if sim.buildings.any(func(each: Building) -> bool: return gives(each, part, planned) and gap(rect, each.rect()) <= WITHIN):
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


## Whether nobody who works at a building lacks something, as they have it there. A cabin is only for its own crew.
static func gives_itself(building: Building, part: Part) -> bool:
	return building.kind in GIVEN_BY[part] or part == Part.BED and building.has_cabin()


## Whether a building is a place of work once it stands, and so is rated. Men are posted at a palisade by the player.
static func is_rated(building: Building) -> bool:
	if building.kind == Defs.HOMESTEAD:  # Only a couple works there, and wants for nothing.
		return false
	return (building.def()["job"] != Defs.Job.NONE or building.kind == Defs.HOG_PEN) and building.kind not in [Defs.PALISADE, Defs.LANDING, Defs.OUTPOST]


## The places of work near enough to a building of some kind to have what it gives, if it stands here, and don't give
## it themselves. A church is for the couples of homesteads too.
static func served(sim: Colony, kind: String, rect: Rect2i) -> Array[Building]:
	var given := Part.values().filter(func(part: Part) -> bool: return kind in GIVEN_BY[part])
	return sim.buildings.filter(func(each: Building) -> bool:
		if each.dismantling or each.is_ruin() or each.rect() == rect or gap(rect, each.rect()) > WITHIN:
			return false
		if each.kind == Defs.HOMESTEAD:
			return given.has(Part.FAITH)
		return is_rated(each) and given.any(func(part: Part) -> bool: return not gives_itself(each, part))
	)


## The part that a kind of building is there to give to the places near it, or -1.
static func part_of(kind: String) -> int:
	for part: Part in Part.values():
		if kind in GIVEN_BY[part] and kind not in [Defs.LANDING, Defs.OUTPOST]:
			return part
	return -1
