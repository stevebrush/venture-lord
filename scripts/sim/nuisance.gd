extends RefCounted
## On trial, in Survival (`sim.picks_work`): what buildings do to others that stand too close. FILTH is only how the map shows what
## seeps into a well: see fittings.gd. There are five others, each with one reason and
## one distance: sickness gets out of a sick house with anyone in it, and into a well by one; hogs sicken those who sleep or eat by them, graves foul a well, smoke spoils sleep, and rats leave the stores
## for the bunkhouses and huts at night. None of them counts for the rating of a place of work.

const B := preload("res://scripts/sim/balance.gd")
const Building := preload("res://scripts/sim/building.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Rats := preload("res://scripts/sim/rats.gd")
const Reach := preload("res://scripts/sim/reach.gd")

enum Kind { NONE, HOGS, GRAVES, SMOKE, RATS, FILTH, SICK }

const FROM := {Defs.HOG_PEN: Kind.HOGS, Defs.GRAVEYARD: Kind.GRAVES, Defs.SMOKEHOUSE: Kind.SMOKE, Defs.TAR_KILN: Kind.SMOKE, Defs.STOREHOUSE: Kind.RATS, Defs.SICK_HOUSE: Kind.SICK}
const HARMS := {
	Kind.HOGS: [Defs.BUNKHOUSE, Defs.HUT, Defs.COOK_FIRE, Defs.KITCHEN], Kind.GRAVES: [Defs.WELL],
	Kind.SMOKE: Defs.SHARED_HOMES, Kind.RATS: Defs.SHARED_HOMES, Kind.SICK: [Defs.BUNKHOUSE, Defs.HUT, Defs.WELL],
}


## What a kind of building does to some others near it, now. Nobody has rats before the ships bring them.
static func of(sim: Colony, kind: String) -> Kind:
	if not sim.picks_work or kind == Defs.STOREHOUSE and not Rats.are_ashore(sim):
		return Kind.NONE
	return FROM.get(kind, Kind.NONE)


static func within(nuisance: Kind) -> float:
	return 0.0 if nuisance == Kind.NONE else B.RATS_ROAM if nuisance == Kind.RATS else B.NUISANCE_WITHIN


## The buildings that one would harm if it stood here, whether or not they are finished.
static func harmed_by(sim: Colony, kind: String, rect: Rect2i) -> Array[Building]:
	var nuisance := of(sim, kind)
	return sim.buildings.filter(func(each: Building) -> bool:
		return (
			nuisance != Kind.NONE and each.kind in HARMS[nuisance] and each.rect() != rect and not each.dismantling and not each.is_ruin()
			and Reach.touches(rect, within(nuisance), each.rect())
		)
	)


## The buildings that harm one of some kind here. `planned` counts what is being built too, and stores that have few rats so far.
static func sources(sim: Colony, kind: String, rect: Rect2i, planned := false) -> Array[Building]:
	return sim.buildings.filter(func(each: Building) -> bool:
		var nuisance := of(sim, each.kind)
		if nuisance == Kind.NONE or kind not in HARMS[nuisance] or each.dismantling or not (each.done or planned) or each.is_ruin():
			return false
		if nuisance == Kind.RATS and not planned and each.rats < B.RATS_BOTHER:
			return false
		return Reach.touches(each.rect(), within(nuisance), rect)
	)


## Which of them a building suffers from now, each once.
static func at(sim: Colony, building: Building, planned := false) -> Array[Kind]:
	var found: Array[Kind] = []
	if not sim.picks_work or building.is_ruin():
		return found
	for source in sources(sim, building.kind, building.rect(), planned):
		if not found.has(FROM[source.kind]):
			found.append(FROM[source.kind])
	return found


## The building that does it, by its id, or 0.
static func source_of(sim: Colony, building: Building, nuisance: Kind) -> int:
	for source in sources(sim, building.kind, building.rect()):
		if FROM[source.kind] == nuisance:
			return source.id
	return 0


static func is_at(sim: Colony, building: Building, nuisance: Kind) -> bool:
	return building != null and at(sim, building).has(nuisance)


## Which of them has fouled a well, or NONE.
static func in_well(sim: Colony, well: Building) -> Kind:
	for each in at(sim, well):
		if each in [Kind.GRAVES, Kind.SICK]:
			return each
	return Kind.NONE
