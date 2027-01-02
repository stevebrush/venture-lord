extends RefCounted
## What can be done to a building that stands, for a price (see prices.gd) and some days' work, once somebody has come who knows how
## (see cards.gd): a storehouse gets tight casks and cats, so that half as much spoils and rats get half as much,
## a well is lined with stone, and a bulwark gets the one cannon there is. That can be
## moved to another for no lumber, but can't be fired from when the work begins until it is done. A fishing stage, a hunter's
## camp or a lumber camp gets a cabin, where its crew sleep and nobody else. A chapel gets bells, which take nobody, and then the colony keeps
## the Sabbath (see worship.gd).
## A field can have three things: corn hills in the neighbors' way, once they have taught it, and a scarecrow and
## a dog, which the English know of.
##
## How long a well lasts is here too, where people choose their own work. It is sweet when it is dug. Without
## a lining it turns foul in the heat of every summer, and is only poor then with one, or in a green hollow, and sweet with both.
## Out on its own it lasts a year, or two in a hollow, and twice as long with a lining. What stands near it makes no difference to that:
## only hogs and the sick foul one, for as long as they are too close (nuisance.gd).
## Nothing brings one back that has gone bad: another has to be dug.

const Prices := preload("res://scripts/sim/prices.gd")
const B := preload("res://scripts/sim/balance.gd")
const Building := preload("res://scripts/sim/building.gd")
const Cards := preload("res://scripts/sim/cards.gd")
const Choosing := preload("res://scripts/sim/choosing.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Crop := preload("res://scripts/sim/crop.gd")
const Crews := preload("res://scripts/sim/crews.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Gifts := preload("res://scripts/sim/gifts.gd")
const Nuisance := preload("res://scripts/sim/nuisance.gd")
const Settler := preload("res://scripts/sim/settler.gd")

enum Of { FIRST, SCARECROW, DOG }  ## Which of them, for a field. FIRST is the only one that other buildings can have, and a field's corn hills.

const A_SCARECROW := "scarecrow"
const A_DOG := "dog"
const CABIN := 10  ## Loads of lumber,
const CABIN_TICKS := 8 * B.TICKS_PER_DAY  ## and work.
const NOBODY := -1  ## Anyone can do it.
const TAKES := {
	Defs.STOREHOUSE: Cards.Card.STOREKEEPER, Defs.WELL: Cards.Card.MASON, Defs.BULWARK: Cards.Card.GUNNER,
	Defs.FISHING_STAGE: Cards.Card.THATCHER, Defs.HUNTING_CAMP: Cards.Card.THATCHER, Defs.LUMBER_CAMP: Cards.Card.THATCHER, Defs.CHAPEL: NOBODY, Defs.FARM: NOBODY,
}
const PRICE := {
	Defs.STOREHOUSE: {"lumber": 15}, Defs.WELL: {"lumber": 10, "food": 10}, Defs.BULWARK: {"lumber": 10, "copper": 10}, Defs.CHAPEL: {"lumber": 5, "copper": 15},
	Defs.FARM: {"food": 10, "copper": 5}, A_SCARECROW: {"lumber": 3}, A_DOG: {"food": 10},
	Defs.FISHING_STAGE: {"lumber": CABIN}, Defs.HUNTING_CAMP: {"lumber": CABIN}, Defs.LUMBER_CAMP: {"lumber": CABIN},
}
const TICKS := {
	Defs.STOREHOUSE: 12 * B.TICKS_PER_DAY, Defs.WELL: 16 * B.TICKS_PER_DAY, Defs.BULWARK: 8 * B.TICKS_PER_DAY,
	Defs.FARM: 16 * B.TICKS_PER_DAY, A_SCARECROW: 2 * B.TICKS_PER_DAY, A_DOG: 4 * B.TICKS_PER_DAY,
	Defs.FISHING_STAGE: CABIN_TICKS, Defs.HUNTING_CAMP: CABIN_TICKS, Defs.LUMBER_CAMP: CABIN_TICKS, Defs.CHAPEL: 10 * B.TICKS_PER_DAY,
}  ## Work, for one person.

const LASTS := 365  ## Days.
const LINED_LASTS := 730
const HOLLOW_LASTS := 2  ## Times as long, in a green hollow.
const WARNED := 30  ## Days before a well goes bad that people hear of it.


## What it is called here: a kind of building, a scarecrow or a dog.
static func key(building: Building, of: int = building.fit_of) -> String:
	return A_SCARECROW if of == Of.SCARECROW else A_DOG if of == Of.DOG else building.kind


static func ticks(building: Building) -> int:
	return TICKS[key(building)]


static func _has(building: Building, of: int) -> bool:
	return building.crop.has_scarecrow if of == Of.SCARECROW else building.crop.has_dog if of == Of.DOG else building.fitted


## Whether this could be done to a building, and hasn't been.
static func may_fit(sim: Colony, building: Building, of := Of.FIRST) -> bool:
	return (
		sim.picks_work and TAKES.has(building.kind) and (of == Of.FIRST or building.is_farm()) and building.done and not _has(building, of) and (not building.is_farm() or of != Of.FIRST or Gifts.knows(sim, Gifts.Gift.BEANS)) and not building.broken
		and not building.dismantling and not building.emptying and not building.carting and not building.staking and not building.training and (TAKES[building.kind] == NOBODY or Cards.has(sim, TAKES[building.kind]) or building.kind == Defs.BULWARK and sim.guns > 0)
		and not (building.kind == Defs.WELL and has_gone_bad(sim, building))
		and not (building.kind == Defs.BULWARK and sim.buildings.any(func(each: Building) -> bool: return each.kind == Defs.BULWARK and each.fitting and each != building))  # One at a time.
	)


## How many cannon there are. Captain Newport may have left some at Jamestown, and a gunner brings one.
static func cannon(sim: Colony) -> int:
	return sim.guns + int(Cards.has(sim, Cards.Card.GUNNER))


## Whether one lies there that no bulwark has yet, so that nobody has to go without theirs.
static func has_cannon_to_spare(sim: Colony) -> bool:
	return sim.buildings.reduce(func(total: int, each: Building) -> int: return total + int(each.kind == Defs.BULWARK and each.fitted), 0) < cannon(sim)


## The bulwark that has the cannon, or the first that has one, or null.
static func cannon_at(sim: Colony) -> Building:
	for each in sim.buildings:
		if each.kind == Defs.BULWARK and each.fitted:
			return each
	return null


## Whether it is on its way from one bulwark to another, or being mounted.
static func is_cannon_moving(sim: Colony, from: Building = null) -> bool:
	if from != null and (has_cannon_to_spare(sim) or from != cannon_at(sim)):  # It is another that is moved, or a new one.
		return false
	return sim.buildings.any(func(each: Building) -> bool: return each.kind == Defs.BULWARK and each.fitting)


## What it takes. A cannon that is only moved brings its carriage along.
static func price(sim: Colony, building: Building, of: int = building.fit_of) -> Dictionary:
	return {} if building.kind == Defs.BULWARK and not has_cannon_to_spare(sim) else PRICE[key(building, of)]


static func problem(sim: Colony, building: Building, of := Of.FIRST) -> String:
	if building == null or not may_fit(sim, building, of):
		return "That can't be done there."
	if building.fitting:
		return "One thing at a time."
	if building.is_farm() and of == Of.FIRST and building.crop.state != Crop.State.NONE:
		return "Not until the harvest is in."
	return Prices.problem(sim, price(sim, building, of))


## Takes the lumber and has people come and do it, or gives it up and takes that back. The place is in use meanwhile.
static func set_fitting(sim: Colony, id: int, on: bool, of := Of.FIRST) -> String:
	var building := sim.building_by_id(id)
	if not on:
		if building == null or not building.fitting:
			return "Nobody is doing that there."
		give_up(sim, building)
		Crews.release(sim, building)
		sim.revision += 1
		return ""
	var why := problem(sim, building, of)
	if why != "":
		return why
	building.fit_of = of
	Prices.take(sim, price(sim, building))
	building.fitting = true
	building.making = 0
	building.closed = false
	sim.revision += 1
	Choosing.look_round(sim)
	return ""


static func give_up(sim: Colony, building: Building) -> void:
	if building.fitting:
		Prices.give_back(sim, price(sim, building))
		building.fitting = false
		building.making = 0


## A tick of the work.
static func fit(sim: Colony, settler: Settler, building: Building) -> void:
	building.making += settler.build_rate()
	if building.making < ticks(building):
		return
	building.making = 0
	building.fitting = false
	if building.kind == Defs.BULWARK and not has_cannon_to_spare(sim):
		cannon_at(sim).fitted = false
	if building.fit_of == Of.SCARECROW:
		building.crop.has_scarecrow = true
	elif building.fit_of == Of.DOG:
		building.crop.has_dog = true
	else:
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


## Days until a well is foul for good, and 0 once it is.
static func days_left(sim: Colony, well: Building) -> int:
	return maxi(0, well.dug + lasts(well) - sim.day()) if well.done else lasts(well)


static func has_gone_bad(sim: Colony, well: Building) -> bool:
	return days_left(sim, well) == 0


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
		var left := days_left(sim, building)
		if before > 0 and left == 0 or left > 0 and left <= WARNED and before > WARNED:
			sim.tell({"kind": "well_bad", "name": building.title(), "is_bad": left == 0}, building)
