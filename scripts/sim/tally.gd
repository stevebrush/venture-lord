extends RefCounted
## What each building has made, used and lost, and how full of people it has been: this month, last month and in all.
## It only counts for the player to read, and nothing else goes by it.

const Building := preload("res://scripts/sim/building.gd")
const Calendar := preload("res://scripts/sim/calendar.gd")
const Choosing := preload("res://scripts/sim/choosing.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Needs := preload("res://scripts/sim/needs.gd")
const NinePins := preload("res://scripts/sim/nine_pins.gd")

## FULL is the sum of how full it was each time somebody looked, in percent, and LOOKS how many times that was.
enum What {
	LUMBER, TREES, CATCH, MEALS, SMOKED, HARVEST, TAR, PORK, DRINKS, VISITS, PATIENTS, FIXED, INSPECTED, BURIED, CAUGHT,
	FOOD, WHEAT, WOOD, STUMPS, REPAIRS, SPOILED, GNAWED, STOLEN, FULL, LOOKS,
}
enum When { THIS_MONTH, LAST_MONTH, EVER }

const LOOKS_EVERY := 20  ## Ticks.
const GUESTS := 20  ## How many of those who came last are remembered.
const NOBODY := Vector2i.ZERO


static func add(building: Building, what: What, count := 1) -> void:
	if building == null:
		return
	if not building.tally.has(what):
		building.tally[what] = [0, 0, 0] as Array[int]
	building.tally[what][When.THIS_MONTH] += count
	building.tally[what][When.EVER] += count


static func of(building: Building, what: What, when: When) -> int:
	return building.tally[what][when] if building.tally.has(what) else 0


## How full it was, in percent, or -1 if nobody could have been there.
static func fullness(building: Building, when: When) -> int:
	var looks := of(building, What.LOOKS, when)
	return of(building, What.FULL, when) / looks if looks > 0 else -1


## Someone ate, drank or prayed there.
static func welcome(building: Building, id: int) -> void:
	building.guests.erase(id)
	building.guests.append(id)
	if building.guests.size() > GUESTS:
		building.guests.pop_front()


static func new_day(sim: Colony) -> void:
	if int(Calendar.date(sim.day())["day"]) != 1:
		return
	for building in sim.buildings:
		for what in building.tally:
			building.tally[what][When.LAST_MONTH] = building.tally[what][When.THIS_MONTH]
			building.tally[what][When.THIS_MONTH] = 0


static func update(sim: Colony) -> void:
	if not sim.picks_work or sim.tick_count % LOOKS_EVERY != 0:
		return
	for building in sim.buildings:
		var there := taken(sim, building)
		if there.y > 0:
			add(building, What.FULL, mini(100, there.x * 100 / there.y))
			add(building, What.LOOKS)


## How many people are in it, and how many could be: in its beds or seats, or else at work. NOBODY if it has no use for any now.
static func taken(sim: Colony, building: Building) -> Vector2i:
	if not building.done or building.is_shut() or building.dismantling or building.kind == Defs.LANDING:
		return NOBODY
	if building.kind in Defs.SHARED_HOMES:
		return Vector2i(sim.residents_of(building.id).size(), building.homes())
	if NinePins.is_one(building):
		return Vector2i(inside(sim, building), NinePins.seats(sim)) if NinePins.in_season(sim) else NOBODY
	if Needs.SEATS.has(building.kind):
		return Vector2i(inside(sim, building), Needs.SEATS[building.kind])
	if not building.takes_workers() or not Choosing.is_needed(sim, building):
		return NOBODY
	return Vector2i(sim.workers_at(building.id).size(), Choosing.limit(sim, building))


static func inside(sim: Colony, building: Building) -> int:
	return Needs.visitors(sim, building).filter(func(each: Object) -> bool: return each.staying > 0).size()
