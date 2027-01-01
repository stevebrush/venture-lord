extends RefCounted
## On trial, where people choose their own work: buildings that are made into a better one where they stand, with a button in
## their window. A cook fire becomes a kitchen, a sick tent a sick house, and a meeting house a chapel, each once somebody off a
## ship knows how. What it takes (see prices.gd) is taken at once, people come and build it, and the place is no use to anyone until it is done.

const Prices := preload("res://scripts/sim/prices.gd")
const B := preload("res://scripts/sim/balance.gd")
const Building := preload("res://scripts/sim/building.gd")
const Cards := preload("res://scripts/sim/cards.gd")
const Choosing := preload("res://scripts/sim/choosing.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Crews := preload("res://scripts/sim/crews.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Kitchens := preload("res://scripts/sim/kitchens.gd")
const Orders := preload("res://scripts/sim/orders.gd")
const Ranks := preload("res://scripts/sim/ranks.gd")
const Repairs := preload("res://scripts/sim/repairs.gd")
const Settler := preload("res://scripts/sim/settler.gd")
const Worship := preload("res://scripts/sim/worship.gd")

## Who has to have come, by the kind of building that it is now, what it takes, and the work for one person.
const NEEDS := {
	Defs.COOK_FIRE: {"card": Cards.Card.BAKER, "price": {"lumber": 30, "copper": 10}, "work": 60 * B.TICKS_PER_DAY},
	Defs.SICK_TENT: {"card": Cards.Card.SURGEON, "price": {"lumber": 20, "food": 10, "copper": 5}, "work": 50 * B.TICKS_PER_DAY},
	Defs.MEETING_HOUSE: {"card": Cards.Card.CHAPLAIN, "price": {"lumber": 30, "food": 15}, "work": 100 * B.TICKS_PER_DAY},
}


static func price(building: Building) -> Dictionary:
	return NEEDS[building.kind]["price"]


static func work(building: Building) -> int:
	return NEEDS[building.kind]["work"]


## How far along it is, as a part of 1.
static func progress(building: Building) -> float:
	return building.making / float(work(building))


## Whether anyone knows how. Jamestown has had its chaplain from the start, so a chapel also waits for the camp to be a
## settlement, or for London to order one.
static func is_known(sim: Colony, kind: String) -> bool:
	if not Cards.has(sim, NEEDS[kind]["card"]):
		return false
	return kind != Defs.MEETING_HOUSE or sim.unlock_all or Ranks.rank(sim) >= Ranks.Rank.SETTLEMENT or Orders.current(sim).has(Orders.Order.SABBATH)


## Whether this is something that could be made into a better one, now that somebody knows how.
static func may_begin(sim: Colony, building: Building) -> bool:
	return sim.picks_work and NEEDS.has(building.kind) and is_known(sim, building.kind) and building.done and not building.broken and not building.dismantling and not building.is_ruin()


## Why it can't be now, or "" if it can.
static func problem(sim: Colony, building: Building) -> String:
	if building == null or not may_begin(sim, building) or building.upgrading:
		return "That can't be made into anything better."
	if building.kind == Defs.COOK_FIRE and not Kitchens.is_by_a_well(sim, building.rect()):
		return "It needs a well within %d feet." % (B.WELL_SERVES * B.FEET)
	return Prices.problem(sim, price(building))


## Takes the lumber and has people come and build it, or gives it up and takes that back.
static func set_upgrading(sim: Colony, id: int, on: bool) -> String:
	var building := sim.building_by_id(id)
	if not on:
		if building == null or not building.upgrading:
			return "Nobody is building anything there."
		give_up(sim, building)
		Crews.release(sim, building)
		sim.revision += 1
		return ""
	var why := problem(sim, building)
	if why != "":
		return why
	var meals := Kitchens.barrels_back(sim, building)
	if meals > 0:
		building.add(Kitchens.good_back(building), meals)
	building.cooked = 0
	Prices.take(sim, price(building))
	Crews.release(sim, building)
	building.upgrading = true
	building.making = 0
	building.closed = false
	building.places = 0
	sim.revision += 1
	Choosing.look_round(sim)
	return ""


static func give_up(sim: Colony, building: Building) -> void:
	if building.upgrading:
		Prices.give_back(sim, price(building))
		building.upgrading = false
		building.making = 0


## A tick of building it.
static func build(sim: Colony, settler: Settler, building: Building) -> void:
	building.making += settler.build_rate()
	if building.making < work(building):
		return
	var becomes: String = Defs.BECOMES[building.kind]
	building.upgrading = false
	building.making = 0
	building.number = 1
	for other in sim.buildings:
		if other.kind == becomes:
			building.number = maxi(building.number, other.number + 1)
	building.kind = becomes
	Repairs.as_new(sim, building)
	building.work = int(building.def()["work"])
	building.delivered = int(building.def()["timber"])
	Crews.release(sim, building)
	if becomes == Defs.CHAPEL:
		Worship.open(sim, building)
	sim.tell({"kind": "upgraded", "name": building.title(), "into": becomes}, building)
	sim.revision += 1
