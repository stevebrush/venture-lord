extends RefCounted
## On trial, in Survival (`sim.picks_work`): buildings break down, without warning, like the rides in RollerCoaster Tycoon.
## Its reliability drops a little every day (`Building.wear` is what it has lost), and the lower it is the likelier it breaks
## down. An inspection puts it back, but never above what it can be at its age (`stays()`). One that has broken down is
## shut, with everyone sent home, until carpenters from a workshop have fixed it, which always takes the same.
## They go round inspecting the rest as often as the player says for each building.
## One left broken for too long is a ruin, and only the player can have it built again.
##
## None of it is so at Jamestown, nor in a camp (`breaks_down()`): nothing wears out there and there are no carpenters. What raiders burn is
## shut until the player has it rebuilt, by whoever will build.

const Tally := preload("res://scripts/sim/tally.gd")
const Homesteads := preload("res://scripts/sim/homesteads.gd")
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
const Hauling := preload("res://scripts/sim/hauling.gd")
const Kitchens := preload("res://scripts/sim/kitchens.gd")
const Ranks := preload("res://scripts/sim/ranks.gd")
const Settler := preload("res://scripts/sim/settler.gd")
const Shifts := preload("res://scripts/sim/shifts.gd")
const Staff := preload("res://scripts/sim/staff.gd")
const Tasks := preload("res://scripts/sim/tasks.gd")

const FULL := 1000  ## Nothing left of its reliability.
const PART := 10  ## How much is fixed, or built anew, at a time.
const WORTH_GOING := B.TICKS_PER_DAY / 4  ## Ticks of a shift that have to be left when they get to an inspection.
const A_DAYS_WALK := 12.0  ## Cells. Carpenters weigh how late a building is against how long it takes to get there.
## What each kind loses in a day. Whatever isn't here doesn't break down.
const WEARS := {
	Defs.FISHING_STAGE: 8, Defs.SAIL_CHURCH: 10, Defs.MEETING_HOUSE: 6, Defs.HOG_PEN: 7, Defs.NINE_PINS: 7, Defs.PUBLIC_HOUSE: 5,
	Defs.COOK_FIRE: 5, Defs.STOREHOUSE: 5, Defs.BUNKHOUSE: 5, Defs.HUT: 6, Defs.HOUSE: 5, Defs.SMOKEHOUSE: 5, Defs.COOPERAGE: 5, Defs.WATER_HOUSE: 5,
	Defs.HUNTING_CAMP: 5, Defs.WATCHTOWER: 5, Defs.SICK_HOUSE: 5, Defs.CLAPBOARD_YARD: 5, Defs.TAR_KILN: 5, Defs.WATCH_HOUSE: 5,
	Defs.KITCHEN: 4, Defs.CHAPEL: 4, Defs.PALISADE: 4,
	Defs.BULWARK: 0,  # Whoever looks after the wall sees to those. They only close if raiders burn them.
}
const RISK := 8000  ## Out of 100000: the chance in a day that one with no reliability left breaks down. It goes by the square of what is lost.
const SOUND := 50  ## With no more lost than this it can't.
const NEW_FOR := 30  ## Nor in so many days after it was built, or the camp became a settlement.
const OFTEN: Array[int] = [10, 20, 40, NEVER]  ## Days between inspections that the player can choose from.
const NEVER := 0
const LATE := 5  ## Days past its time, before the workshop says that it is behind.
const LATELY := 100  ## Days that the down-time is counted over.
const MUCH_DOWN := 25  ## Percent of them, from which it is better built anew.
const LOOKS_WORN := 250  ## Word gets round that things are wearing out.
## Old buildings can't be made as good as new: this much is lost for good after so many days, evenly, and no more after that.
const MOST_STAYS := 350
const OLD_AFTER := 3 * 365
const INSPECTS := B.TICKS_PER_DAY  ## Work, for one person, to look a new building over.
const NEVER_FALL: Array[String] = [Defs.PALISADE, Defs.BULWARK]
const WHILE_BROKEN := 50  ## Percent: how well a wall or a home does what it is for, as neither is ever shut.
const RUIN_AFTER := 60  ## Days that one stands broken before it falls in.
const LUMBER := 15  ## Percent of what it was built of, to fix it, whatever its state or age.
const WHOLE_COSTS := 80  ## The same to build it anew, whatever its age.
const WHOLE_WORK := 2  ## Times the work of mending all of it when new.
const TOO_OLD := 100  ## Once this much is lost for good, the player can have it built anew.
const HANDS := 1  ## Inspecting one building,
const URGENT_HANDS := 4  ## or fixing it, or building it anew.


## Whether buildings ever break down by themselves in this game, and there can be carpenters for it.
static func can_break_down(sim: Colony) -> bool:
	return sim.picks_work and not sim.ship.is_real


## Whether they do yet. A camp can have no workshop, so nothing wears out there, and what raiders burn is the player's to have rebuilt.
static func breaks_down(sim: Colony) -> bool:
	return can_break_down(sim) and (sim.unlock_all or Ranks.rank(sim) >= Ranks.Rank.SETTLEMENT)


## Days since a building could first break down: since it was built, or since the camp became a settlement, so that there is time for a workshop.
static func _at_risk_for(sim: Colony, building: Building) -> int:
	return sim.day() - maxi(building.built_on, sim.ranked_on[0] if not sim.ranked_on.is_empty() else 0)


static func wears(building: Building) -> bool:
	return building.done and not building.dismantling and WEARS.has(building.kind)


## Every morning.
static func new_day(sim: Colony) -> void:
	if not sim.picks_work or sim.needs_off:
		return
	for building in sim.buildings:
		if building.is_ruin():
			begin_again(sim, building)
		elif building.broken and building.wear < FULL and can_break_down(sim) and not breaks_down(sim):  # From a game saved when a camp's did.
			building.wear = 0
			_open_again(sim, building)
		elif wears(building) and breaks_down(sim):
			building.wear = clampi(building.wear + int(WEARS[building.kind]), stays(sim, building), FULL)
			while not building.down_days.is_empty() and building.down_days[0] <= sim.day() - LATELY:
				building.down_days.remove_at(0)
			if building.broken:
				_count_down(sim, building)
				if sim.day() >= building.broke_on + RUIN_AFTER and building.kind not in NEVER_FALL and building.renewed == 0 and not building.renewing:
					fall_in(sim, building)
			elif _at_risk_for(sim, building) >= NEW_FOR and not _is_busy(building) and sim.rng.randi_range(1, 100000) <= risk(building):
				break_down(sim, building)


## The chance that it breaks down today, out of 100000.
static func risk(building: Building) -> int:
	return 0 if building.wear <= SOUND else RISK * building.wear / FULL * building.wear / FULL


## Whether people are at work on it already.
static func _is_busy(building: Building) -> bool:
	return building.boarding or building.carting or building.staking or building.upgrading or building.fitting or building.training or building.renewing


## Its reliability, as a percentage.
static func reliability(building: Building) -> int:
	return 100 - building.wear * 100 / FULL


## The most that an inspection can put it back to, as a percentage. It falls with age.
static func best(sim: Colony, building: Building) -> int:
	return 100 - stays(sim, building) * 100 / FULL


## Days since it was built, or built anew.
static func age(sim: Colony, building: Building) -> int:
	return maxi(0, sim.day() - building.built_on)


## How much of the last days it stood broken, as a percentage.
static func down_time(sim: Colony, building: Building) -> int:
	return mini(100, building.down_days.size() * 100 / clampi(age(sim, building), 1, LATELY))


static func _count_down(sim: Colony, building: Building) -> void:
	if building.down_days.is_empty() or building.down_days[-1] != sim.day():
		building.down_days.append(sim.day())


## As if it had just been finished.
static func as_new(sim: Colony, building: Building) -> void:
	building.wear = 0
	building.built_on = sim.day()
	building.inspected_on = sim.day()
	building.down_days.clear()
	building.breakdowns = 0
	building.used_up = 0


# --- Inspections ---------------------------------------------------------------


static func since_inspected(sim: Colony, building: Building) -> int:
	return sim.day() - maxi(building.inspected_on, building.built_on)


## Days since it should have been inspected, less than 0 if it is still to come.
static func overdue(sim: Colony, building: Building) -> int:
	return since_inspected(sim, building) - building.inspect_every if building.inspect_every != NEVER and int(WEARS.get(building.kind, 0)) > 0 else -FULL


## How many inspections the carpenters don't get round to.
static func behind(sim: Colony, shop: Building = null) -> int:
	return _of(sim, shop).filter(func(each: Building) -> bool: return not each.broken and overdue(sim, each) >= LATE).size()


static func set_every(sim: Colony, id: int, days: int) -> String:
	var building := sim.building_by_id(id)
	if days not in OFTEN:
		return "They can't come as often as that."
	if building == null or not wears(building):
		return "There's nothing there to look over."
	building.inspect_every = days
	sim.revision += 1
	return ""


## Everyone goes home until it has been fixed. What is kept there stays. A home is only drafty, and a wall easy to climb.
static func break_down(sim: Colony, building: Building) -> void:
	if building.broken or not wears(building) or _is_busy(building):
		return
	_shut_down(sim, building)
	sim.tell({"kind": "broke", "name": building.title(), "is_home": building.def().has("homes") and int(building.def()["homes"]) > 0, "is_wall": building.kind == Defs.PALISADE, "seen_to": is_seen_to(sim)}, building)


## Raiders have burned it. It stands, but all of it has to be put right. With a bulwark shut, anyone can climb the wall beside it.
static func burn(sim: Colony, building: Building) -> void:
	if building.kind == Defs.HOMESTEAD and building.done:
		Homesteads.burn(sim, building)
		return
	if not wears(building):
		return
	building.wear = FULL
	if not building.broken:
		_shut_down(sim, building)
	sim.revision += 1


static func _shut_down(sim: Colony, building: Building) -> void:
	building.broken = true
	building.broke_on = sim.day()
	building.breakdowns += 1
	_count_down(sim, building)
	building.renewed = 0
	building.patching = 0
	if building.is_shut():
		var meals := Kitchens.barrels_back(sim, building)
		if meals > 0:
			building.add(Kitchens.good_back(building), meals)
		building.cooked = 0
		building.opened = 0
		Crews.release(sim, building)
	for settler in sim.settlers:  # Whoever was looking it over sees to this instead.
		if settler.task == Settler.Task.MEND and settler.to_id == building.id:
			settler.clear_task()
	_call_carpenters(sim, building)
	sim.revision += 1


## The closest who are only inspecting something leave it, and what they did there is kept. They choose anew, and what is broken
## comes first, or if there is no lumber to fix it they go back. Whoever is fixing something, or was sent by the player, goes on.
static func _call_carpenters(sim: Colony, building: Building) -> void:
	var inspecting := sim.settlers.filter(func(each: Settler) -> bool:
		var at := sim.building_by_id(each.to_id) if each.task == Settler.Task.MEND else null
		return at != null and not at.broken and not at.mend_first
	)
	inspecting.sort_custom(func(a: Settler, b: Settler) -> bool:
		var from_a := Vector2(a.cell()).distance_to(building.middle())
		var from_b := Vector2(b.cell()).distance_to(building.middle())
		return from_a < from_b or from_a == from_b and a.id < b.id
	)
	for settler: Settler in inspecting.slice(0, URGENT_HANDS):
		settler.clear_task()


static func _open_again(sim: Colony, building: Building) -> void:
	if not building.broken:
		return
	building.broken = false
	building.is_cold = false
	sim.tell({"kind": "opened", "name": building.title(), "was_shut": building.kind not in Building.NEVER_SHUT}, building)
	sim.revision += 1


## It is a ruin now, as nobody came to fix it.
static func fall_in(sim: Colony, building: Building) -> void:
	sim.tell({"kind": "ruin", "name": building.title()}, building)
	to_ruin(sim, building)


static func to_ruin(sim: Colony, building: Building) -> void:
	_give_back(sim, building)
	building.wear = FULL
	building.broken = false
	building.renewing = false
	building.renewed = 0
	Dismantling.fall_to_ruin(sim, building)


# --- What it does ---------------------------------------------------------------


## How well a building does what it is for, as a percentage.
static func works(building: Building) -> int:
	return WHILE_BROKEN if building != null and building.broken else 100


# --- What it costs --------------------------------------------------------------


static func _timber(building: Building) -> int:
	return maxi(10, building.up.size() / 2 if building.kind == Defs.PALISADE else int(building.def()["timber"]))


## Loads it takes to fix it whenever it breaks down.
static func lumber_to_mend(building: Building) -> int:
	return maxi(1, roundi(_timber(building) * LUMBER / 100.0))


## Days that it takes to fix, with as many carpenters as go to one building.
static func days_to_mend(building: Building) -> int:
	return ceili(_fix_ticks(building) / float(URGENT_HANDS * B.TICKS_PER_DAY))


## Loads that fixing it has taken since it was built.
static func lumber_used(building: Building) -> int:
	return roundi(building.used_up / 100.0)


## Whether it is old enough to be worth building anew, or stands broken too much of the time.
static func may_renew(sim: Colony, building: Building) -> bool:
	return building.renewing or building.broken or stays(sim, building) >= TOO_OLD or down_time(sim, building) >= MUCH_DOWN


static func lumber_to_renew(building: Building) -> int:
	return ceili(_timber(building) * WHOLE_COSTS / 100.0)


## Work, for one person, to fix one.
static func _fix_ticks(building: Building) -> int:
	return B.TICKS_PER_DAY * 2 + B.TICKS_PER_DAY * _timber(building) / 20


## Hundredths of a load, and ticks of work, for each PART of fixing it. Building it anew only takes work, as its lumber was
## taken when that began.
static func _part_lumber(building: Building) -> int:
	return ceili(lumber_to_mend(building) * 100 * PART / float(FULL))


static func _part_work(building: Building) -> int:
	if building.renewing:
		return maxi(1, B.TICKS_PER_DAY * (3 + _timber(building) / 8) * WHOLE_WORK * PART / FULL)
	return maxi(1, _fix_ticks(building) * PART / FULL)


# --- Who mends it --------------------------------------------------------------


## All that carpenters look after. They go anywhere in the town.
static func looked_after(sim: Colony) -> Array[Building]:
	return sim.buildings.filter(wears)


## The same for one workshop, where there are several.
static func _of(sim: Colony, shop: Building) -> Array[Building]:
	return Staff.served(sim, shop) if shop != null and Staff.is_place(sim, shop) else looked_after(sim)


static func behind_of(sim: Colony, shop: Building) -> int:
	return _of(sim, shop).size()


## Whether there are any carpenters to come to a building.
static func is_seen_to(sim: Colony) -> bool:
	return sim.buildings.any(func(shop: Building) -> bool: return shop.job() == Defs.Job.MEND and not sim.workers_at(shop.id).is_empty())


## What is waiting for them, and how many days the longest of it has been: (count, days). What is only just due doesn't count.
static func waiting(sim: Colony, shop: Building = null) -> Vector2i:
	var found := Vector2i.ZERO
	for building in _of(sim, shop):
		var late := sim.day() - building.broke_on if building.broken else overdue(sim, building)
		if building.broken or late >= LATE:
			found = Vector2i(found.x + 1, maxi(found.y, late))
	return found


## How much of its reliability is lost for good, at its age.
static func stays(sim: Colony, building: Building) -> int:
	return 0 if int(WEARS.get(building.kind, 0)) == 0 else mini(MOST_STAYS, age(sim, building) * MOST_STAYS / OLD_AFTER)


## Whether carpenters would come to it now. What is being built anew is for whoever will build.
static func needs_work(sim: Colony, building: Building) -> bool:
	return not building.renewing and (building.broken or building.mend_first or overdue(sim, building) >= 0)


## The buildings that the player has to do something about, or nobody will: ruins, and what has broken down out of reach.
static func neglected(sim: Colony) -> Array[Building]:
	if not sim.picks_work:
		return []
	return sim.buildings.filter(func(each: Building) -> bool: return each.is_ruin() and not each.renewing or each.broken and not each.renewing and not is_seen_to(sim))


static func lacks_wood(sim: Colony, shop: Building) -> bool:
	return shop.job() == Defs.Job.MEND and Construction.lumber_to_spare(sim) <= 0 and looked_after(sim).any(func(each: Building) -> bool:
		return each.broken and not each.renewing and each.to_fix < _part_lumber(each) and _coming(sim, each) == 0
	)


## Whether someone is carrying lumber to fix a building with, and not firewood for a home.
static func is_carrying_to(sim: Colony, settler: Settler, building: Building) -> bool:
	if building == null or settler.task != Settler.Task.HAUL or settler.good != B.Good.TIMBER or settler.to_id != building.id:
		return false
	var shop := sim.building_by_id(settler.site)
	return shop != null and shop.job() == Defs.Job.MEND


## Loads that carpenters are on their way with, or gone to fetch.
static func _coming(sim: Colony, building: Building) -> int:
	var loads := 0
	for settler in sim.settlers:
		loads += settler.load if is_carrying_to(sim, settler, building) else 0
	return loads


## Loads that somebody still has to fetch before it can be finished.
static func _still_wanted(sim: Colony, building: Building) -> int:
	return ceili(((FULL - building.renewed) / PART * _part_lumber(building) - building.to_fix) / 100.0) - _coming(sim, building)


## A carpenter has brought some. If it isn't wanted any more, it is left lying there.
static func bring(sim: Colony, settler: Settler, building: Building) -> void:
	if not building.broken or building.renewing:
		Tasks.give_up(sim, settler)
		return
	building.to_fix += settler.load * 100
	Tally.add(sim.building_by_id(settler.site), Tally.What.REPAIRS, settler.load)
	settler.carrying = B.Good.NONE
	settler.clear_task()


## What was brought and not used goes to the landing place.
static func _give_back(sim: Colony, building: Building) -> void:
	sim.buildings[0].add(B.Good.TIMBER, building.to_fix / 100)
	building.to_fix = 0


## They take the lumber straight from where it lies to what they fix, all of it before they begin, as builders do.
static func find_work(sim: Colony, settler: Settler, claims: Claims) -> bool:
	var stays_for := settler.fixing if settler.shift <= 0 and Shifts.is_on(sim) else 0
	settler.fixing = 0
	var is_short := false
	for target in _in_order(sim, settler):
		if stays_for != 0 and target.id != stays_for:
			continue
		if not target.broken and not target.mend_first and not Staff.has_time(sim, settler, target, WORTH_GOING):
			is_short = true
			continue
		if target.broken:
			var wanted := mini(_still_wanted(sim, target), Construction.lumber_to_spare(sim))
			if wanted > 0 and Hauling.fetch_timber(sim, settler, claims, target, mini(wanted, B.LOAD[B.Good.TIMBER])):
				settler.fixing = target.id
				return true
			if target.to_fix < _part_lumber(target):
				continue
		if Tasks.start_at(sim, settler, Settler.Task.MEND, target.id):
			settler.fixing = target.id if target.broken or target.mend_first else 0
			return true
	if is_short and settler.shift < B.TICKS_PER_DAY:  # There is nothing left that they would get to.
		settler.shift = 0
	return false


## Whether a carpenter goes on after their shift, as what has broken down, or the player sent them to, can't wait for the next.
static func is_fixing(sim: Colony, settler: Settler) -> bool:
	var what := sim.building_by_id(settler.fixing) if settler.fixing > 0 else null
	return what != null and (what.broken or what.mend_first) and not what.renewing


## All that needs one more person, what matters most first. Only inspecting takes no lumber.
static func _in_order(sim: Colony, settler: Settler) -> Array[Building]:
	var found: Array[Building] = []
	var ranks: Dictionary[int, float] = {}
	var hands: Dictionary[int, int] = {}
	for each in sim.settlers:
		if each.task == Settler.Task.MEND or each.task == Settler.Task.HAUL and is_carrying_to(sim, each, sim.building_by_id(each.to_id)):
			hands[each.to_id] = hands.get(each.to_id, 0) + 1
	var shop := sim.building_by_id(settler.site)
	var own := Staff.served(sim, shop) if Staff.is_place(sim, shop) else looked_after(sim)
	for building in looked_after(sim):
		if not building.broken and building not in own:
			continue
		if not needs_work(sim, building) or hands.get(building.id, 0) >= (URGENT_HANDS if building.broken else HANDS):
			continue
		found.append(building)
		ranks[building.id] = _rank(sim, building) - Vector2(settler.cell()).distance_to(building.middle()) / A_DAYS_WALK
	found.sort_custom(func(a: Building, b: Building) -> bool: return ranks[a.id] > ranks[b.id] or ranks[a.id] == ranks[b.id] and a.id < b.id)
	return found


## What is most overdue comes first, but for what is broken, and what the player wants before anything.
static func _rank(sim: Colony, building: Building) -> int:
	return clampi(overdue(sim, building), 0, FULL - 1) + (3 * FULL if building.mend_first else 0) + (2 * FULL if building.broken else 0)


## Where to stand to mend a palisade: by some part of it, and another after a while.
static func wall_cell(sim: Colony, settler: Settler, made: Building) -> Vector2i:
	var shop := sim.building_by_id(settler.site)
	var from := Kitchens.middle(shop.rect()) if shop != null else Vector2(settler.cell())
	var parts := made.up.keys()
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


## One tick of it: fixing one or looking it over. What was brought for it is used up a hundredth of a load
## at a time.
static func mend(sim: Colony, settler: Settler) -> void:
	var shop := sim.building_by_id(settler.site)
	var building := sim.building_by_id(settler.to_id)
	if shop == null or shop.job() != Defs.Job.MEND or building == null or not wears(building) or not needs_work(sim, building):
		settler.clear_task()
		return
	building.patching += settler.build_rate()
	if not building.broken:
		if building.patching >= INSPECTS:
			_look_after(sim, building)
			Tally.add(shop, Tally.What.INSPECTED)
			_finish(sim, settler, building)
		return
	if building.patching < _part_work(building):
		return
	var takes := _part_lumber(building)
	if building.to_fix < takes:
		building.patching = _part_work(building)  # It is only waiting for the lumber.
		settler.clear_task()
		return
	building.patching = 0
	building.to_fix -= takes
	building.used_up += takes
	building.renewed += PART
	if building.renewed < FULL:
		return
	_look_after(sim, building)
	Tally.add(shop, Tally.What.FIXED)
	_finish(sim, settler, building)


## One tick of building it anew, by anyone.
static func rebuild(sim: Colony, settler: Settler, building: Building) -> void:
	building.patching += settler.build_rate()
	if building.patching < _part_work(building):
		return
	building.patching = 0
	building.renewed += PART
	if building.renewed < FULL:
		return
	as_new(sim, building)
	building.renewing = false
	building.renewed = 0
	building.mend_first = false
	_open_again(sim, building)
	_send_builders_off(sim, building)
	Choosing.look_round(sim)


static func _send_builders_off(sim: Colony, building: Building) -> void:
	for other in sim.settlers:
		if other.task == Settler.Task.BUILD and other.to_id == building.id:
			other.clear_task()
	Crews.release(sim, building)
	sim.revision += 1


## Leaves it as it was, with its lumber back at the landing place.
static func give_up(sim: Colony, building: Building) -> void:
	if building.renewing and not building.ruined:
		sim.buildings[0].add(B.Good.TIMBER, lumber_to_renew(building))
		building.renewing = false
		building.renewed = 0
		building.patching = 0
		_send_builders_off(sim, building)


## It is as good as it can be at its age.
static func _look_after(sim: Colony, building: Building) -> void:
	building.wear = mini(building.wear, stays(sim, building))
	building.inspected_on = sim.day()


static func _finish(sim: Colony, settler: Settler, building: Building) -> void:
	_open_again(sim, building)
	building.renewing = false
	building.renewed = 0
	building.patching = 0
	building.mend_first = false
	sim.revision += 1
	for other in sim.settlers:
		if other == settler or other.task == Settler.Task.MEND and other.to_id == building.id:
			other.clear_task()


# --- What the player decides ---------------------------------------------------


static func mend_first(sim: Colony, id: int, on: bool) -> String:
	var building := sim.building_by_id(id)
	if building == null or not wears(building):
		return "There's nothing there to look over."
	building.mend_first = on
	sim.revision += 1
	return ""


## Has an old or a broken building built anew by whoever will build, with no carpenters. The lumber is taken at once. Homes and
## stores stay in use. Stopping leaves it as it was.
static func renew(sim: Colony, id: int, on: bool) -> String:
	var building := sim.building_by_id(id)
	if building != null and building.is_ruin():
		return _rebuild(sim, building, on)
	if building == null or not wears(building):
		return "There's nothing there to rebuild."
	if not on:
		give_up(sim, building)
		return ""
	if building.renewing:
		return ""
	if not may_renew(sim, building):
		return "It isn't old enough to be worth it."
	var problem := Construction.in_hand_problem(sim, lumber_to_renew(building))
	if problem != "":
		return problem
	_give_back(sim, building)
	Construction.take_lumber(sim, lumber_to_renew(building))
	Crews.release(sim, building)
	building.renewing = true
	building.renewed = 0
	building.patching = 0
	building.closed = false
	for settler in sim.settlers:  # The carpenters leave it to the others.
		if settler.task == Settler.Task.MEND and settler.to_id == building.id:
			settler.clear_task()
	sim.revision += 1
	Choosing.look_round(sim)
	return ""


## Has a ruin built again, once people have carried off whatever is still inside. What burned of a palisade is put up again as its lumber
## comes in, like any wall.
static func _rebuild(sim: Colony, building: Building, on: bool) -> String:
	if building.kind == Defs.PALISADE:
		building.ruined = false
		sim.revision += 1
		Choosing.look_round(sim)
		return ""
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
	as_new(sim, building)
	building.patching = 0
	Crews.release(sim, building)
	if not building.is_open():
		sim.map.unblock(building.rect())
	sim.banks.clear()
	sim.revision += 1
	Choosing.look_round(sim)
