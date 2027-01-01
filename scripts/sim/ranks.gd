extends RefCounted
## On trial, in Survival (`sim.picks_work`): what the colony is, from a camp to a chartered town, in place of London's
## orders and the governor's three years. Once everything on the list for the next rank is so at the same time, the
## colony has it for good. A chartered town wins the game.

const Approach := preload("res://scripts/sim/approach.gd")
const Building := preload("res://scripts/sim/building.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Construction := preload("res://scripts/sim/construction.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Food := preload("res://scripts/sim/food.gd")
const Housing := preload("res://scripts/sim/housing.gd")
const Settler := preload("res://scripts/sim/settler.gd")
const Story := preload("res://scripts/sim/story.gd")
const PublicHouse := preload("res://scripts/sim/public_house.gd")
const Standing := preload("res://scripts/sim/standing.gd")

enum Rank { CAMP, SETTLEMENT, TOWN, CHARTERED }
enum Goal { STOREHOUSE, BEDS, PRAYER, FOOD, PEOPLE, CHAPEL, PUBLIC_HOUSE, HOMESTEADS, NOBODY_STARVED, WALLED, CARGOES }

## What each rank takes, and how much of it: never anything that only opens with it (see build_tree.gd). So a settlement takes no food, as its
## fields and hunters are what feeds it. FOOD is in barrels. 0 for BEDS is one for everyone, and for WALLED all that should be.
const NEEDS := {
	Rank.SETTLEMENT: {Goal.STOREHOUSE: 1, Goal.BEDS: 0, Goal.PRAYER: 1},
	Rank.TOWN: {Goal.PEOPLE: 150, Goal.CHAPEL: 1, Goal.FOOD: 500},
	Rank.CHARTERED: {Goal.PEOPLE: 220, Goal.PUBLIC_HOUSE: 1, Goal.HOMESTEADS: 5, Goal.NOBODY_STARVED: 365, Goal.CARGOES: 3, Goal.WALLED: 0},
}
## What the palisade of a chartered town has to protect. Farms and camps belong outside it.
const TO_PROTECT: Array[String] = [Defs.STOREHOUSE, Defs.BUNKHOUSE, Defs.HUT, Defs.CHAPEL]
## Percent of what a ship usually brings, for a town and for a chartered one.
const SENT_TO_A_TOWN := {"people": 200, "copper": 200, "food": 150}


static func rank(sim: Colony) -> Rank:
	return mini(sim.ranked_on.size(), Rank.CHARTERED) as Rank


## The highest there is. Jamestown has London's orders and the governor's term to live up to, and no charter.
static func last(sim: Colony) -> Rank:
	return Rank.TOWN if sim.ship.is_real else Rank.CHARTERED


## The list for the next rank. Empty once there is none.
static func goals(sim: Colony) -> Array[Goal]:
	var found: Array[Goal] = []
	if sim.picks_work and rank(sim) < last(sim) and not Story.is_opening(sim):
		found.assign(NEEDS[rank(sim) + 1].keys())
		if not PublicHouse.are_there(sim):
			found.erase(Goal.PUBLIC_HOUSE)
		if not sim.war.is_on:  # There is nothing to keep out.
			found.erase(Goal.WALLED)
	return found


static func is_met(sim: Colony, goal: Goal) -> bool:
	var count := progress(sim, goal)
	return count.x >= count.y


## How far along it is, out of how much it takes for the next rank.
static func progress(sim: Colony, goal: Goal) -> Vector2i:
	var wanted: int = NEEDS[rank(sim) + 1].get(goal, 1)
	match goal:
		Goal.STOREHOUSE:
			return Vector2i(_count(sim, Defs.STOREHOUSE), wanted)
		Goal.BEDS:
			return Vector2i(Housing.housed(sim), maxi(1, sim.settlers.size()))
		Goal.PRAYER:
			return Vector2i(mini(1, _count(sim, Defs.SAIL_CHURCH) + _count(sim, Defs.MEETING_HOUSE) + _count(sim, Defs.CHAPEL)), wanted)
		Goal.FOOD:
			return Vector2i(sim.total_food(), wanted)
		Goal.PEOPLE:
			return Vector2i(sim.settlers.size(), wanted)
		Goal.CHAPEL:
			return Vector2i(_count(sim, Defs.CHAPEL), wanted)
		Goal.PUBLIC_HOUSE:
			return Vector2i(_count(sim, Defs.PUBLIC_HOUSE), wanted)
		Goal.HOMESTEADS:
			return Vector2i(sim.buildings.filter(func(each: Building) -> bool:
				return each.kind == Defs.HOMESTEAD and each.done and sim.settlers.any(func(who: Settler) -> bool: return who.home == each.id)
			).size(), wanted)
		Goal.NOBODY_STARVED:
			return Vector2i(sim.day() - last_starved(sim), wanted)
		Goal.CARGOES:
			return Vector2i(sim.cargoes, wanted)
		Goal.WALLED:
			var all := _to_protect(sim)
			return Vector2i(all.size() - unprotected(sim).size(), maxi(1, all.size()))
	return Vector2i(0, 1)


## The last day that anyone starved, or the first of all.
static func last_starved(sim: Colony) -> int:
	var last := 0
	for who in sim.dead:
		if who["of"] == "hunger":
			last = maxi(last, int(who["day"]))
	return last


## Those that raiders could walk to, or climb to where no bulwark has men at it. It is the wall that counts, and not
## whether anyone is left who would come.
static func unprotected(sim: Colony) -> Array[Building]:
	var land := Approach.lay(sim)
	var held: Dictionary[int, bool] = {}  ## For each part of the land.
	return _to_protect(sim).filter(func(each: Building) -> bool:
		var place := Approach.place_by(sim, each)
		if not land.is_behind(place):
			return true
		var part := land.part_at(place)
		if not held.has(part):
			held[part] = Approach.way_over(sim, land.beyond, part) == Approach.Way.HELD
		return not held[part]
	)


static func _to_protect(sim: Colony) -> Array[Building]:
	return sim.buildings.filter(func(each: Building) -> bool: return each.kind in TO_PROTECT and each.done and not each.dismantling and not each.is_ruin())


## One that is shut to be mended still counts. A ruin doesn't.
static func _count(sim: Colony, kind: String) -> int:
	return sim.buildings.filter(func(each: Building) -> bool: return each.kind == kind and each.done and not each.dismantling and not each.is_ruin()).size()


static func new_day(sim: Colony) -> void:
	var those := goals(sim)
	if those.is_empty() or sim.is_lost():
		return
	var met := those.filter(func(goal: Goal) -> bool: return is_met(sim, goal))
	for goal: Goal in met:  # Each pleases London once, however often it comes and goes.
		if not sim.ticked.has(goal):
			sim.ticked.append(goal)
			sim.ticked_lately += 1
	if met.size() == those.size():
		promote(sim)


static func promote(sim: Colony) -> void:
	if rank(sim) >= last(sim):
		return
	sim.ranked_on.append(sim.day())
	sim.ticked.clear()
	sim.ticked_lately += 1
	if rank(sim) == Rank.CHARTERED and sim.ending == Standing.Ending.PLAYING:
		sim.ending = Standing.Ending.CHARTERED
	sim.tell({"kind": "ranked", "rank": rank(sim)})
	Construction.note_opened(sim)
	sim.revision += 1


## Percent of the usual that a ship brings of something.
static func sends(sim: Colony, what: String) -> int:
	return int(SENT_TO_A_TOWN.get(what, 100)) if sim.picks_work and rank(sim) >= Rank.TOWN else 100
