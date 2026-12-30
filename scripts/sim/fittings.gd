extends RefCounted
## What can be done to a building that stands, for lumber and some days' work, once somebody has come who knows how
## (see cards.gd): a storehouse gets tight casks and cats, so that half as much spoils and rats get half as much,
## a well is lined with stone, and a bulwark gets the one cannon there is. That can be
## moved to another for no lumber, but can't be fired from when the work begins until it is done. A fishing stage, a hunter's
## camp or a lumber camp gets a cabin, where its crew sleep and nobody else.
##
## How long a well lasts is here too, where people choose their own work. It is sweet when it is dug. Without
## a lining it turns foul in the heat of every summer, and is only poor then with one, or in a green hollow, and sweet with both.
## Out on its own it lasts a year, or two in a hollow, and twice as long with a lining. But the filth of a town seeps into it, as it did at
## Jamestown, where the first was foul within two years: every home, cook and pen close by makes it go bad sooner, and stone keeps most of that out.
## Nothing brings one back that has gone bad: another has to be dug.

const B := preload("res://scripts/sim/balance.gd")
const Building := preload("res://scripts/sim/building.gd")
const Cards := preload("res://scripts/sim/cards.gd")
const Choosing := preload("res://scripts/sim/choosing.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Construction := preload("res://scripts/sim/construction.gd")
const Crews := preload("res://scripts/sim/crews.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Nuisance := preload("res://scripts/sim/nuisance.gd")
const Reach := preload("res://scripts/sim/reach.gd")
const Settler := preload("res://scripts/sim/settler.gd")

const CABIN := 10  ## Loads of lumber,
const CABIN_TICKS := 8 * B.TICKS_PER_DAY  ## and work.
const TAKES := {
	Defs.STOREHOUSE: Cards.Card.STOREKEEPER, Defs.WELL: Cards.Card.MASON, Defs.BULWARK: Cards.Card.GUNNER,
	Defs.FISHING_STAGE: Cards.Card.THATCHER, Defs.HUNTING_CAMP: Cards.Card.THATCHER, Defs.LUMBER_CAMP: Cards.Card.THATCHER,
}
const COST := {Defs.STOREHOUSE: 15, Defs.WELL: 20, Defs.BULWARK: 10, Defs.FISHING_STAGE: CABIN, Defs.HUNTING_CAMP: CABIN, Defs.LUMBER_CAMP: CABIN}  ## Loads of lumber: for hoops and shelves, or a frame to build the wall round.
const TICKS := {
	Defs.STOREHOUSE: 12 * B.TICKS_PER_DAY, Defs.WELL: 16 * B.TICKS_PER_DAY, Defs.BULWARK: 8 * B.TICKS_PER_DAY,
	Defs.FISHING_STAGE: CABIN_TICKS, Defs.HUNTING_CAMP: CABIN_TICKS, Defs.LUMBER_CAMP: CABIN_TICKS,
}  ## Work, for one person.

const LASTS := 365  ## Days.
const LINED_LASTS := 730
const HOLLOW_LASTS := 2  ## Times as long, in a green hollow.
const FILTHY: Array[String] = [Defs.BUNKHOUSE, Defs.HUT, Defs.COOK_FIRE, Defs.KITCHEN, Defs.HOG_PEN, Defs.PUBLIC_HOUSE]
const SEEPS := 8.0  ## Cells that their filth does.
const FOR_A_DAY := 2  ## Of these near a well, for it to age a day more every day,
const FOR_A_DAY_LINED := 6  ## or with a lining.
const WARNED := 30  ## Days before a well goes bad that people hear of it.


## Whether this could be done to a building, and hasn't been.
static func may_fit(sim: Colony, building: Building) -> bool:
	return (
		sim.picks_work and TAKES.has(building.kind) and building.done and not building.fitted and not building.broken
		and not building.dismantling and not building.emptying and not building.carting and Cards.has(sim, TAKES[building.kind])
		and not (building.kind == Defs.WELL and has_gone_bad(sim, building))
		and not (building.kind == Defs.BULWARK and sim.buildings.any(func(each: Building) -> bool: return each.kind == Defs.BULWARK and each.fitting and each != building))  # There is only one.
	)


## The bulwark that has the cannon, or null.
static func cannon_at(sim: Colony) -> Building:
	for each in sim.buildings:
		if each.kind == Defs.BULWARK and each.fitted:
			return each
	return null


## Whether it is on its way from one bulwark to another, or being mounted.
static func is_cannon_moving(sim: Colony) -> bool:
	return sim.buildings.any(func(each: Building) -> bool: return each.kind == Defs.BULWARK and each.fitting)


## Loads of lumber that it takes. The cannon brings its carriage along.
static func cost(sim: Colony, building: Building) -> int:
	return 0 if building.kind == Defs.BULWARK and cannon_at(sim) != null else COST[building.kind]


static func problem(sim: Colony, building: Building) -> String:
	if building == null or not may_fit(sim, building) or building.fitting:
		return "That can't be done there."
	return Construction.in_hand_problem(sim, cost(sim, building))


## Takes the lumber and has people come and do it, or gives it up and takes that back. The place is in use meanwhile.
static func set_fitting(sim: Colony, id: int, on: bool) -> String:
	var building := sim.building_by_id(id)
	if not on:
		if building == null or not building.fitting:
			return "Nobody is doing that there."
		give_up(sim, building)
		Crews.release(sim, building)
		sim.revision += 1
		return ""
	var why := problem(sim, building)
	if why != "":
		return why
	Construction.take_lumber(sim, cost(sim, building))
	building.fitting = true
	building.making = 0
	building.closed = false
	sim.revision += 1
	Choosing.look_round(sim)
	return ""


static func give_up(sim: Colony, building: Building) -> void:
	if building.fitting:
		sim.buildings[0].add(B.Good.TIMBER, cost(sim, building))  # Back at the landing place.
		building.fitting = false
		building.making = 0


## A tick of the work.
static func fit(sim: Colony, settler: Settler, building: Building) -> void:
	building.making += settler.build_rate()
	if building.making < TICKS[building.kind]:
		return
	building.making = 0
	building.fitting = false
	if building.kind == Defs.BULWARK and cannon_at(sim) != null:
		cannon_at(sim).fitted = false
	building.fitted = true
	if building.kind == Defs.WELL:
		building.dug = sim.day()
	for other in sim.settlers:
		if other.task == Settler.Task.BUILD and other.to_id == building.id:
			other.clear_task()
	Crews.release(sim, building)
	Choosing.look_round(sim)
	sim.revision += 1


# --- How long a well lasts -------------------------------------------------------


## Days that it lasts from when it was dug, or lined.
static func lasts(well: Building) -> int:
	return (LINED_LASTS if well.fitted else LASTS) * (HOLLOW_LASTS if well.sweet else 1)


## What stands close enough to foul a well, or one that would be dug here.
static func fouled_by(sim: Colony, rect: Rect2i) -> Array[Building]:
	return sim.buildings.filter(func(each: Building) -> bool:
		return each.kind in FILTHY and each.done and not each.dismantling and not each.is_ruin() and Reach.touches(rect, SEEPS, each.rect())
	)


## Days that a well ages in one, with what stands round it.
static func ages(sim: Colony, well: Building) -> int:
	return 1 + fouled_by(sim, well.rect()).size() / (FOR_A_DAY_LINED if well.fitted else FOR_A_DAY)


## The same if nothing stood near it, and 0 once it is foul for good.
static func _left(sim: Colony, well: Building) -> int:
	return maxi(0, well.dug + lasts(well) - sim.day()) if well.done else lasts(well)


## Days until a well is foul for good, with the town as it is, and 0 once it is.
static func days_left(sim: Colony, well: Building) -> int:
	return ceili(_left(sim, well) / float(ages(sim, well)))


static func has_gone_bad(sim: Colony, well: Building) -> bool:
	return _left(sim, well) == 0


## How good its water is in a month, from 0 for January.
static func well_water(sim: Colony, well: Building, month: int) -> B.Water:
	if has_gone_bad(sim, well) or Nuisance.in_well(sim, well) != Nuisance.Kind.NONE:
		return B.Water.FOUL
	if well.sweet and well.fitted:
		return B.Water.SWEET
	if (well.fitted or well.sweet) and B.WELL_WATER[month] > B.Water.POOR:
		return B.Water.POOR
	return B.WELL_WATER[month]


## Says so when a well won't last much longer, and when it hasn't.
static func new_day(sim: Colony) -> void:
	if not sim.picks_work:
		return
	for building in sim.buildings:
		if building.kind != Defs.WELL or not building.done:
			continue
		var before := building.dug + lasts(building) - sim.day() + 1  # As it was yesterday.
		building.dug -= ages(sim, building) - 1  # What stands round it ages it by more than the one day.
		var left := _left(sim, building)
		var warned := WARNED * ages(sim, building)
		if before > 0 and left == 0 or left > 0 and left <= warned and before > warned:
			sim.tell({"kind": "well_bad", "name": building.title(), "is_bad": left == 0}, building)
