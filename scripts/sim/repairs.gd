extends RefCounted
## On trial, in Survival (`sim.picks_work`): buildings wear out, and work worse the more they do. The carpenters
## of a workshop mend those within its reach, the worst first or whatever the player wants done before the rest.
## One that is badly worn is shut, with everyone sent home, and does nothing for anyone until they have mended it.
## The lumber goes by how far it was let go, and the time by its age as well: each repair makes the next one slower, and
## it needs that sooner, until it is better built anew. One that wears right out is a ruin: it does nothing for anyone, and only the player can have it built again.

const Approach := preload("res://scripts/sim/approach.gd")
const B := preload("res://scripts/sim/balance.gd")
const Building := preload("res://scripts/sim/building.gd")
const Claims := preload("res://scripts/sim/claims.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Construction := preload("res://scripts/sim/construction.gd")
const Choosing := preload("res://scripts/sim/choosing.gd")
const Crews := preload("res://scripts/sim/crews.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Dismantling := preload("res://scripts/sim/dismantling.gd")
const Kitchens := preload("res://scripts/sim/kitchens.gd")
const Settler := preload("res://scripts/sim/settler.gd")
const Tasks := preload("res://scripts/sim/tasks.gd")
const Winter := preload("res://scripts/sim/winter.gd")

const FULL := 1000  ## Worn right out.
const PART := 10  ## How much is mended at a time.
const REACH := 15.0  ## Cells from a workshop that its carpenters go.
## What each kind loses in a day of dry weather. Whatever isn't here doesn't wear out.
const WEARS := {
	Defs.FISHING_STAGE: 8, Defs.SAIL_CHURCH: 10, Defs.HOG_PEN: 7, Defs.PUBLIC_HOUSE: 5,
	Defs.COOK_FIRE: 5, Defs.STOREHOUSE: 5, Defs.BUNKHOUSE: 5, Defs.HOUSE: 5, Defs.SMOKEHOUSE: 5, Defs.COOPERAGE: 5, Defs.WATER_HOUSE: 5,
	Defs.HUNTING_CAMP: 5, Defs.WATCHTOWER: 5, Defs.INFIRMARY: 5, Defs.WORKSHOP: 5, Defs.CLAPBOARD_YARD: 5, Defs.WATCH_HOUSE: 5,
	Defs.KITCHEN: 4, Defs.CHAPEL: 4, Defs.PALISADE: 4,
}
const WET := 150  ## Percent of that in rain, or with snow lying on the roofs.
const MENDS_FROM := 150  ## Nobody gets the ladder out for less.
const FELT := 250  ## From here on it works worse,
const AT_WORST := 40  ## down to this percentage.
const LEAKS := 500  ## From here on people complain of it at home, and a sign goes up if nobody will mend it.
const SHUTS := 700  ## From here on it is shut,
const OPENS := FELT  ## until it is mended down to this.
## A workshop's own carpenters mend it, and a wall can't be shut: both only work worse, until they are ruins.
const NEVER_SHUT: Array[String] = [Defs.WORKSHOP, Defs.PALISADE]
const SIGNS := 4  ## At once, the worst, besides ruins and what soon will be.
const WARNED := 14  ## Days before a building is shut, or falls in, that the player hears of it.
const LEAKY_STORE := 150  ## Percent more that spoils in a store worn right out,
const DRAFTY := 80  ## and that a home like that burns.
const LUMBER := 60  ## Percent of what it was built of, to mend it right through, however old it is.
const WHOLE_COSTS := 80  ## The same to build it anew, whatever its age.
const WHOLE_WORK := 2  ## Times the work of mending all of it when new.
const AGES := 20  ## How much mending adds a percent to the time that more of it takes,
const OLDEST := 600  ## up to this.
const FRAIL := 40  ## The same for how fast it wears,
const FRAILEST := 200  ## up to this.
const TOO_OLD := 150  ## From here on the player can have it built anew.
const HANDS := 2  ## At one building,
const URGENT_HANDS := 4  ## or at one that the player wants done first.
const KEEPS_BY := 6  ## Loads of lumber, below which they fetch more.


static func wears(building: Building) -> bool:
	return building.done and not building.dismantling and WEARS.has(building.kind)


## Every morning.
static func new_day(sim: Colony) -> void:
	if not sim.picks_work or sim.needs_off:
		return
	var pace := WET if sim.weather.raining or Winter.is_deep(sim) else 100
	for building in sim.buildings:
		if building.is_ruin():
			begin_again(sim, building)
		elif wears(building):
			var was_near := is_failing(building)
			wear_to(sim, building, building.wear + _wear_today(sim, building, pace))
			if is_failing(building) and not was_near:
				sim.tell({"kind": "failing", "name": building.title(), "shuts": building.kind not in NEVER_SHUT})


## How much faster it wears than when it was new, as a percentage.
static func frailty(building: Building) -> int:
	return mini(FRAILEST, 100 + building.mended / FRAIL)


## Worked out in hundredths, with what is left over spread over the days.
static func _wear_today(sim: Colony, building: Building, pace: int) -> int:
	var loses: int = WEARS[building.kind] * pace * frailty(building) / 100
	return (sim.day() + 1) * loses / 100 - sim.day() * loses / 100


static func wear_to(sim: Colony, building: Building, wear: int) -> void:
	var was_spent := is_spent(building)
	building.wear = mini(FULL, wear)
	if building.wear >= SHUTS and building.wear < FULL:
		_shut(sim, building)
	if building.wear < FULL or was_spent:
		return
	building.renewing = building.renewing and building.kind == Defs.PALISADE
	sim.tell({"kind": "ruin", "name": building.title()})
	if building.kind != Defs.PALISADE:  # It still stands in the way, but anyone can step over it.
		Dismantling.fall_to_ruin(sim, building)


## Everyone goes home, and nobody lives there, until it has been mended. What is kept there stays.
static func _shut(sim: Colony, building: Building) -> void:
	if building.broken or building.kind in NEVER_SHUT or building.boarding or building.carting or building.upgrading:
		return
	building.broken = true
	var meals := Kitchens.barrels_back(sim, building)
	if meals > 0:
		building.add(Kitchens.good_back(building), meals)
	building.cooked = 0
	building.opened = 0
	building.is_cold = false
	Crews.release(sim, building)
	for settler in sim.settlers:
		if settler.home == building.id:
			settler.home = 0
	sim.tell({"kind": "shut", "name": building.title()})
	sim.revision += 1


static func _open_again(sim: Colony, building: Building) -> void:
	if not building.broken:
		return
	building.broken = false
	sim.tell({"kind": "opened", "name": building.title()})
	sim.revision += 1


## Whether it will be shut in about two weeks, or be a ruin if it is one of those that never are, if nobody mends it.
static func is_failing(building: Building) -> bool:
	var end := FULL if building.kind in NEVER_SHUT else SHUTS
	return wears(building) and building.wear < end and building.wear >= end - WARNED * int(WEARS[building.kind]) * frailty(building) * 11 / 1000  # With some rain.


## Whether it is worn right out, and past mending.
static func is_spent(building: Building) -> bool:
	return building.is_ruin() or wears(building) and building.wear >= FULL


# --- What it does ---------------------------------------------------------------


## How well a building does what it is for, as a percentage.
static func works(building: Building) -> int:
	if building == null or building.wear <= FELT or not building.done:
		return 100
	if building.wear >= FULL:
		return 0
	return 100 - (100 - AT_WORST) * (building.wear - FELT) / (FULL - FELT)


## The same for something it does worse, up to `most` percent more of it.
static func adds(building: Building, most: int) -> int:
	return 100 + most * maxi(0, building.wear - FELT) / (FULL - FELT)


# --- What it costs --------------------------------------------------------------


## How much longer it takes to mend than when it was new, as a percentage.
static func age(building: Building) -> int:
	return mini(OLDEST, 100 + building.mended / AGES)


static func _timber(building: Building) -> int:
	return maxi(10, building.up.size() / 2 if building.kind == Defs.PALISADE else int(building.def()["timber"]))


## Loads it would take to mend it now, or to build it anew.
static func lumber_to_mend(building: Building) -> int:
	return ceili(_timber(building) * LUMBER / 100.0 * building.wear / FULL)


## Days that it would take to mend it now, with as many carpenters as go to one building, and to do the same if it were new.
static func days_to_mend(building: Building) -> Vector2i:
	var hands := URGENT_HANDS if building.mend_first or building.broken else HANDS
	var ticks := float(building.wear) / PART * _ticks(building) / hands
	return Vector2i(ceili(ticks * age(building) / 100.0 / B.TICKS_PER_DAY), ceili(ticks / B.TICKS_PER_DAY))


static func lumber_to_renew(building: Building) -> int:
	return ceili(_timber(building) * WHOLE_COSTS / 100.0)


## Hundredths of a load, and ticks of work, for each PART.
static func _part_lumber(building: Building) -> int:
	if building.renewing:
		return ceili(_timber(building) * WHOLE_COSTS * PART / float(FULL))
	return ceili(_timber(building) * LUMBER * PART / float(FULL))


static func _ticks(building: Building) -> int:
	return B.TICKS_PER_DAY * (3 + _timber(building) / 8) * PART / FULL


static func _part_work(building: Building) -> int:
	var ticks := _ticks(building)
	return maxi(1, ticks * WHOLE_WORK if building.renewing else ticks * age(building) / 100)


# --- Who mends it --------------------------------------------------------------


## Whether a workshop that covers `rect` reaches a building.
static func reaches(rect: Rect2i, building: Building) -> bool:
	var from := Kitchens.middle(rect)
	if building.kind == Defs.PALISADE:
		return building.up.keys().any(func(cell: Vector2i) -> bool: return Vector2(cell).distance_to(from) <= REACH)
	return building.middle().distance_to(from) <= REACH


static func in_reach(sim: Colony, rect: Rect2i) -> Array[Building]:
	return sim.buildings.filter(func(each: Building) -> bool: return wears(each) and reaches(rect, each))


## Whether anyone at a workshop is fit to mend anything.
static func is_kept(sim: Colony, shop: Building) -> bool:
	return shop.job() == Defs.Job.MEND and sim.settlers.any(func(each: Settler) -> bool: return each.site == shop.id and each.sick == 0 and not each.refuses)


## Whether some workshop with people in it reaches a building.
static func is_seen_to(sim: Colony, building: Building) -> bool:
	return sim.buildings.any(func(shop: Building) -> bool: return is_kept(sim, shop) and reaches(shop.rect(), building))


static func needs_work(building: Building) -> bool:
	return building.renewing or not is_spent(building) and building.wear >= (PART if building.mend_first else MENDS_FROM)


## The buildings that most need the player to do something about them, the worst first.
static func neglected(sim: Colony) -> Array[Building]:
	var found: Array[Building] = []
	if not sim.picks_work:
		return found
	for building in sim.buildings:
		if building.is_ruin() or wears(building) and building.wear >= LEAKS and (building.wear >= SHUTS or not is_seen_to(sim, building)):
			found.append(building)
	found.sort_custom(func(a: Building, b: Building) -> bool:
		var near := [_is_urgent(a), _is_urgent(b)]
		return near[0] and not near[1] or near[0] == near[1] and (a.wear > b.wear or a.wear == b.wear and a.id < b.id)
	)
	return found.slice(0, maxi(SIGNS, found.filter(_is_urgent).size()))


static func _is_urgent(building: Building) -> bool:
	return building.broken or is_spent(building) or is_failing(building)


static func lacks_wood(sim: Colony, shop: Building) -> bool:
	return (
		shop.job() == Defs.Job.MEND and shop.amount(B.Good.TIMBER) == 0 and sim.on_the_way(shop, B.Good.TIMBER) == 0
		and Construction.lumber_to_spare(sim) <= 0 and not sim.workers_at(shop.id).is_empty()
	)


## How bad the worst that a workshop reaches is.
static func worst(sim: Colony, shop: Building) -> int:
	return in_reach(sim, shop.rect()).filter(needs_work).reduce(func(most: int, each: Building) -> int: return maxi(most, each.wear), 0)


static func find_work(sim: Colony, settler: Settler, claims: Claims, shop: Building) -> bool:
	var target := _next(sim, shop)
	var wood := shop.amount(B.Good.TIMBER) + int(claims.inbound.get(Vector2i(shop.id, B.Good.TIMBER), 0))
	if wood < KEEPS_BY and Kitchens.fetch_wood(sim, settler, claims, shop):
		return true
	if target == null or shop.amount(B.Good.TIMBER) == 0 and shop.sawn < _part_lumber(target):
		return false
	return Tasks.start_at(sim, settler, Settler.Task.MEND, target.id)


static func _next(sim: Colony, shop: Building) -> Building:
	var best: Building = null
	var hands: Dictionary[int, int] = {}
	for each in sim.settlers:
		if each.task == Settler.Task.MEND:
			hands[each.to_id] = hands.get(each.to_id, 0) + 1
	for building in in_reach(sim, shop.rect()):
		if needs_work(building) and hands.get(building.id, 0) < (URGENT_HANDS if building.mend_first or building.broken else HANDS) and (best == null or _rank(building) > _rank(best)):
			best = building
	return best


static func _rank(building: Building) -> int:
	return building.wear + (3 * FULL if building.mend_first else 0) + (2 * FULL if building.broken else 0) + (FULL if building.renewing else 0)


## Where to stand to mend a palisade: by some part of it near the workshop, and another after a while.
static func wall_cell(sim: Colony, settler: Settler, made: Building) -> Vector2i:
	var shop := sim.building_by_id(settler.site)
	var from := Kitchens.middle(shop.rect()) if shop != null else Vector2(settler.cell())
	var parts := made.up.keys().filter(func(cell: Vector2i) -> bool: return Vector2(cell).distance_to(from) <= REACH)
	for i in parts.size():
		var part: Vector2i = parts[(settler.id * 7 + made.wear / 50 + i) % parts.size()]
		var best := Colony.NOWHERE
		for step in Approach.ROUND:
			var spot := part + step
			if sim.map.is_walkable(spot) and sim.map.reachable(settler.cell(), spot) and not made.up.has(spot):
				if best == Colony.NOWHERE or Vector2(spot).distance_to(from) < Vector2(best).distance_to(from):
					best = spot
		if best != Colony.NOWHERE:
			return best
	return Colony.NOWHERE


## One tick of it. The lumber comes out of the workshop, a hundredth of a load at a time.
static func mend(sim: Colony, settler: Settler) -> void:
	var shop := sim.building_by_id(settler.site)
	var building := sim.building_by_id(settler.to_id)
	if shop == null or shop.job() != Defs.Job.MEND or building == null or not wears(building) or not building.renewing and (building.wear == 0 or is_spent(building)):
		settler.clear_task()
		return
	building.patching += settler.build_rate()
	if building.patching < _part_work(building):
		return
	var takes := _part_lumber(building)
	while shop.sawn < takes:
		if shop.amount(B.Good.TIMBER) == 0:
			building.patching = _part_work(building)  # It is only waiting for the lumber.
			settler.clear_task()
			return
		shop.add(B.Good.TIMBER, -1)
		shop.sawn += 100
	building.patching = 0
	shop.sawn -= takes
	if building.renewing:
		building.renewed += PART
		if building.renewed >= FULL:
			building.wear = 0
			building.mended = 0
			_finish(sim, settler, building)
		return
	var gone := mini(PART, building.wear)
	building.wear -= gone
	building.mended += gone
	if building.wear <= OPENS:
		_open_again(sim, building)
	if building.wear == 0:
		_finish(sim, settler, building)


static func _finish(sim: Colony, settler: Settler, building: Building) -> void:
	_open_again(sim, building)
	building.renewing = false
	building.renewed = 0
	building.mend_first = false
	sim.revision += 1
	settler.clear_task()


# --- What the player decides ---------------------------------------------------


static func mend_first(sim: Colony, id: int, on: bool) -> String:
	var building := sim.building_by_id(id)
	if building == null or not wears(building):
		return "There's nothing there to mend."
	building.mend_first = on
	sim.revision += 1
	return ""


## Has an old building built anew, bit by bit, while people go on using it. Stopping leaves it as it was.
static func renew(sim: Colony, id: int, on: bool) -> String:
	var building := sim.building_by_id(id)
	if building != null and building.is_ruin():
		return _rebuild(sim, building, on)
	if building == null or not wears(building):
		return "There's nothing there to rebuild."
	if on and age(building) < TOO_OLD and not is_spent(building):
		return "It isn't old enough to be worth it."
	building.renewing = on
	building.renewed = 0
	sim.revision += 1
	return ""


## Has a ruin built again, once people have carried off whatever is still inside.
static func _rebuild(sim: Colony, building: Building, on: bool) -> String:
	var problem := Construction.lumber_problem(sim, building.kind) if on else ""
	if problem != "":
		return problem
	building.renewing = on
	begin_again(sim, building)
	sim.revision += 1
	return ""


## Starts on it as if nothing had been built there yet, for all that it cost the first time.
static func begin_again(sim: Colony, building: Building) -> void:
	if not building.renewing or building.holds_anything() or Construction.lumber_problem(sim, building.kind) != "":
		return
	building.renewing = false
	building.ruined = false
	building.delivered = 0
	building.work = 0
	building.wear = 0
	building.mended = 0
	building.patching = 0
	Crews.release(sim, building)
	if not building.is_open():
		sim.map.unblock(building.rect())
	sim.banks.clear()
	sim.revision += 1
	Choosing.look_round(sim)
