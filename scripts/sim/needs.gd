extends RefCounted
## On trial, in Survival (`sim.picks_work`): what people want besides food. Rest and faith wear away
## day by day. Between shifts they go wherever what runs low can be had: their
## bed, or somewhere to pray. A public house or a nine-pin court is a treat, which nobody misses where there is none: whoever has
## been to one is in better heart for a week. Whoever is sick goes to a sick tent or a sick house, if there is
## a bed in one, and stays until they are well.

const Tally := preload("res://scripts/sim/tally.gd")
const Homesteads := preload("res://scripts/sim/homesteads.gd")
const Calendar := preload("res://scripts/sim/calendar.gd")
const Nuisance := preload("res://scripts/sim/nuisance.gd")
const NinePins := preload("res://scripts/sim/nine_pins.gd")
const PublicHouse := preload("res://scripts/sim/public_house.gd")
const Repairs := preload("res://scripts/sim/repairs.gd")
const B := preload("res://scripts/sim/balance.gd")
const Building := preload("res://scripts/sim/building.gd")
const Camp := preload("res://scripts/sim/camp.gd")
const Claims := preload("res://scripts/sim/claims.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Exploring := preload("res://scripts/sim/exploring.gd")
const Food := preload("res://scripts/sim/food.gd")
const Hauling := preload("res://scripts/sim/hauling.gd")
const Households := preload("res://scripts/sim/households.gd")
const Militia := preload("res://scripts/sim/militia.gd")
const JobRating := preload("res://scripts/sim/job_rating.gd")
const Reach := preload("res://scripts/sim/reach.gd")
const Settler := preload("res://scripts/sim/settler.gd")
const Staff := preload("res://scripts/sim/staff.gd")
const Tasks := preload("res://scripts/sim/tasks.gd")
const WorldMap := preload("res://scripts/sim/world_map.gd")
const Worship := preload("res://scripts/sim/worship.gd")
const War := preload("res://scripts/sim/war.gd")

enum Need { REST, FAITH, CARE, FUN }  ## CARE is only for the sick, and FUN is a treat. Neither is counted.

const FULL := 100
const LOW := 40  ## Below this they are short of it.
const IDLE_LOW := 50  ## Below this they go and do something about it, once their shift is over.
const WORTH_GOING := 25  ## Nobody goes for less than this.
const BARE := 15  ## Below this they complain.
const GLAD := 70  ## From here on they are glad of it.
const WEARS := [7, 4]  ## A day, by Need.
const IDLE_RESTS := 30  ## What a day with no work gives back.
const HOME_RESTS := 70  ## Percent: how fast those with a house of their own get tired.
const LASTS := {Need.REST: 30, Need.FAITH: 16, Need.FUN: 24}  ## Ticks of it.
const CHEERS_FOR := 7  ## Days that a treat does, as ale does,
const AGAIN := 2  ## and how many of them are left when people go for another.
const WITHIN := 30.0  ## Cells that anyone goes for it.
const NEAR := 14.0  ## Cells that they go on to something else they are short of, while they are about it.
const REST_IN := {"": 60, Defs.HUT: 80, Defs.BUNKHOUSE: 80, Defs.HOUSE: 100, Defs.HOMESTEAD: 100}  ## "" is a tent.
const REST_IN_A_CABIN := 80
const SEATS := {Defs.PUBLIC_HOUSE: 16, Defs.SAIL_CHURCH: 12, Defs.MEETING_HOUSE: 18, Defs.CHAPEL: 24, Defs.SICK_TENT: 6, Defs.SICK_HOUSE: 10}

const WARM := Vector2i(4, 10)  ## Months that half of those at a public house sit outside, if it is dry.

const BED_DIES := 70  ## The danger to someone in a sick house, as a percentage,
const NURSED_DIES := 45  ## and with somebody there to nurse them. They get well twice as fast too.

## What nobody leaves for it.
const KEEP_AT := [
	Settler.Task.EAT, Settler.Task.HAUL, Settler.Task.VISIT, Settler.Task.HUNT, Settler.Task.DESERT, Settler.Task.STEAL,
	Settler.Task.STOCKS, Settler.Task.DRILL, Settler.Task.MARCH, Settler.Task.FIGHT, Settler.Task.SHELTER, Settler.Task.BURY,
]


# --- Day by day ----------------------------------------------------------------


static func new_day(sim: Colony, settler: Settler) -> void:
	if not sim.picks_work or settler.site < 0 or Homesteads.is_planter(sim, settler) or Staff.is_hired(sim, settler):
		return
	for need: int in WEARS.size():
		settler.needs[need] = maxi(0, settler.needs[need] - _wears(sim, settler, need))
	if settler.site == 0 or settler.sick > 0:
		settler.needs[Need.REST] = mini(FULL, settler.needs[Need.REST] + IDLE_RESTS)
	if Worship.is_rest_day(sim):
		settler.needs[Need.FAITH] = FULL


static func _wears(sim: Colony, settler: Settler, need: int) -> int:
	var wears: int = WEARS[need]
	if need == Need.REST and Households.house_of(sim, settler) != null:
		return wears * HOME_RESTS / 100
	return wears


## Whether a treat still does someone good.
static func is_cheered(sim: Colony, settler: Settler) -> bool:
	return sim.day() < settler.cheered_until


static func wants_a_treat(sim: Colony, settler: Settler) -> bool:
	return settler.cheered_until - sim.day() <= AGAIN


## How far someone comes for a treat.
static func treat_within(kind: String) -> float:
	return NinePins.REACH if kind == Defs.NINE_PINS else B.PUBLIC_HOUSE_WITHIN


## The homes near enough to a public house or a nine-pin court there that those who sleep in them go to it.
static func treats(sim: Colony, kind: String, rect: Rect2i) -> Array[Building]:
	return sim.buildings.filter(func(each: Building) -> bool:
		return each.kind in Defs.SHARED_HOMES and not each.dismantling and not each.is_ruin() and Reach.touches(rect, treat_within(kind), each.rect(), sim.map)
	)


## Sends someone off to see to whatever they are shortest of, if they can be spared and there is anywhere to go.
static func see_to(sim: Colony, settler: Settler) -> bool:
	if not sim.picks_work or sim.needs_off or settler.site < 0 or settler.carrying != B.Good.NONE or settler.task in KEEP_AT:
		return false
	if War.keeps_everyone(sim) or Militia.must_stay(sim, settler):
		return false
	if settler.sick > 0:
		var ward := _closest(sim, settler, Defs.WARDS, INF)  # They go however far it is.
		return ward != null and _go(sim, settler, Need.CARE, ward)
	var court := NinePins.calls(sim, settler)
	if court != null:
		return _go(sim, settler, Need.FUN, court)
	if settler.site > 0:  # It waits until their shift is over.
		return false
	return _go_out(sim, settler, IDLE_LOW, WITHIN)


## Goes for whatever they have least of, if it is below `low` and to be had this close, and else for a treat.
static func _go_out(sim: Colony, settler: Settler, low: int, within: float) -> bool:
	var order := [Need.REST, Need.FAITH].filter(func(need: int) -> bool: return settler.needs[need] < low)
	order.sort_custom(func(a: int, b: int) -> bool: return settler.needs[a] < settler.needs[b] or settler.needs[a] == settler.needs[b] and a < b)
	for need: int in order:
		if need == Need.REST:
			if _go_to_bed(sim, settler, INF if within == WITHIN else within):  # However far, if that is what they set out for.
				return true
			continue
		var place := _closest(sim, settler, Defs.CHURCHES, within)
		if place != null and settler.needs[need] + WORTH_GOING <= gives(sim, place) and _go(sim, settler, need, place):
			return true
	return wants_a_treat(sim, settler) and _go_for_a_treat(sim, settler)


static func _go_for_a_treat(sim: Colony, settler: Settler) -> bool:
	for kind: String in [Defs.PUBLIC_HOUSE, Defs.NINE_PINS]:
		var place := _closest(sim, settler, [kind], treat_within(kind))
		if place != null and gives(sim, place) > 0:
			return _go(sim, settler, Need.FUN, place)
	return false


## The closest place of some kind with room in it, or null.
static func _closest(sim: Colony, settler: Settler, kinds: Array, within := WITHIN) -> Building:
	var best: Building = null
	var best_gap := within
	for place in sim.buildings:
		if not place.done or place.is_shut() or place.upgrading or place.kind not in kinds:
			continue
		var gap := Reach.for_someone(sim, settler, place)
		if gap <= best_gap and visitors(sim, place).size() < (NinePins.seats(sim) if NinePins.is_one(place) else int(SEATS[place.kind])):
			best = place
			best_gap = gap
	return best


static func _go(sim: Colony, settler: Settler, need: int, place: Building) -> bool:
	settler.clear_task()
	settler.task = Settler.Task.VISIT
	settler.seeks = need
	settler.to_id = place.id
	return Tasks.set_off(sim, settler)


static func _go_to_bed(sim: Colony, settler: Settler, within: float) -> bool:
	var bed := Camp.bed(sim, settler)
	if bed == Colony.NOWHERE or WorldMap.distance(settler.cell(), bed) > within:
		return false
	settler.clear_task()
	settler.task = Settler.Task.VISIT
	settler.seeks = Need.REST
	settler.target = bed
	return Tasks.set_off(sim, settler)


## Where someone goes in: beside a building, or to a place under the sail.
static func goal(sim: Colony, settler: Settler) -> Vector2i:
	var place := sim.building_by_id(settler.to_id)
	if settler.seeks == Need.REST:
		return settler.target
	if place == null:
		return Colony.NOWHERE
	var here := settler.cell()
	if NinePins.is_one(place):
		return NinePins.spot(place, settler)
	var spots := WorldMap.cells_in(place.rect()) if place.is_open() else sim.map.cells_beside(place.rect())
	spots = spots.filter(func(cell: Vector2i) -> bool: return sim.map.is_walkable(cell) and sim.map.reachable(here, cell))
	return spots[settler.id % spots.size()] if not spots.is_empty() else Colony.NOWHERE


## One tick of being there.
static func stay(sim: Colony, settler: Settler) -> void:
	var place := sim.building_by_id(settler.to_id)
	if settler.seeks != Need.REST and (place == null or not place.done or place.is_shut() or place.upgrading):
		settler.clear_task()
		return
	if settler.seeks == Need.CARE:
		if settler.staying == 0:
			Tally.add(place, Tally.What.PATIENTS)
			Tally.welcome(place, settler.id)
		settler.staying = 1
		if settler.sick == 0:
			settler.clear_task()
		return
	if settler.staying == 0:
		settler.staying = NinePins.MATCH_LASTS if NinePins.is_one(place) and NinePins.is_match(sim) else int(LASTS[settler.seeks])
		settler.finds = _finds(sim, settler, place)
		if settler.seeks != Need.REST:
			Tally.add(place, Tally.What.VISITS)
			Tally.welcome(place, settler.id)
	settler.staying -= 1
	if settler.staying == 0:
		if settler.seeks == Need.FUN:
			if settler.finds > 0:  # They may have shut its door meanwhile.
				settler.cheer = maxi(settler.finds, settler.cheer if is_cheered(sim, settler) else 0)
				settler.cheered_until = sim.day() + CHEERS_FOR
		else:
			settler.needs[settler.seeks] = maxi(settler.needs[settler.seeks], settler.finds)
		settler.clear_task()
		if settler.site == 0 and not Food.wants_meal(sim, settler):
			_go_out(sim, settler, IDLE_LOW, NEAR)


static func _finds(sim: Colony, settler: Settler, place: Building) -> int:
	if settler.seeks == Need.REST:
		var home := sim.building_by_id(settler.home)
		var is_out := home == null or home.is_cold
		return REST_IN[""] if is_out else int(REST_IN.get(home.kind, REST_IN_A_CABIN)) * Repairs.works(home) / 100 * (B.SMOKED_REST if Nuisance.is_at(sim, home, Nuisance.Kind.SMOKE) else 100) / 100
	var found := gives(sim, place)
	if PublicHouse.is_one(place):
		PublicHouse.drink(sim, settler, place)
	return found


## How much of what they came for people find at a place, as it is now, or how much morale a treat there is worth.
static func gives(sim: Colony, place: Building) -> int:
	if PublicHouse.is_one(place):
		return PublicHouse.gives(sim, place) * Repairs.works(place) / 100
	if NinePins.is_one(place):
		return NinePins.gives(sim, place)
	var found := 60
	if Worship.read_by_chaplain(sim, place):
		found = 100
	elif Worship.is_read(sim, place):
		found = 85
	return (found - (10 if place.kind in Defs.LESSER_CHURCHES else 0)) * Repairs.works(place) / 100


# --- Places --------------------------------------------------------------------


## Whoever is at a place, or on the way to it.
static func visitors(sim: Colony, place: Building) -> Array[Settler]:
	return sim.settlers.filter(func(each: Settler) -> bool:
		return each.task == Settler.Task.VISIT and each.to_id == place.id and each.seeks != Need.REST
	)


## Whether someone is out of sight, behind a door or in a tent.
static func is_indoors(sim: Colony, settler: Settler) -> bool:
	if settler.task != Settler.Task.VISIT or settler.staying == 0:
		return false
	var place := sim.building_by_id(settler.to_id)
	if place != null and PublicHouse.is_one(place) and settler.id % 2 == 0 and not sim.weather.raining:
		var month := int(Calendar.date(sim.day())["month"])
		if month >= WARM.x and month <= WARM.y:
			return false  # On the benches.
	return settler.seeks == Need.REST or place != null and not place.is_open()


## Whether someone is at work inside a building, behind its door.
static func works_inside(sim: Colony, settler: Settler) -> bool:
	if not sim.picks_work or settler.site <= 0 or settler.carrying != B.Good.NONE or not settler.path.is_empty() or settler.meal > 0 or settler.refuses:
		return false
	var place := sim.building_by_id(settler.site)
	if place == null or place.kind not in Defs.INDOORS and not Staff.is_place(sim, place) or not place.done or place.is_shut() or place.dismantling:
		return false
	return settler.task in [Settler.Task.NONE, Settler.Task.WANDER, Settler.Task.COOK, Settler.Task.BREW] and place.rect().grow(1).has_point(settler.cell())


## Whether anyone well works somewhere.
static func is_kept(sim: Colony, place: Building) -> bool:
	return sim.has_hands(place.id)


## How many lie sick in a sick tent or a sick house now.
static func patients(sim: Colony, ward: Building) -> int:
	return sim.once([&"patients", ward.id], func() -> int: return sim.settlers.filter(func(each: Settler) -> bool: return in_a_ward(each) and each.to_id == ward.id).size())


static func in_a_ward(settler: Settler) -> bool:
	return settler.task == Settler.Task.VISIT and settler.seeks == Need.CARE and settler.staying > 0


## Whether someone is in a sick house with a nurse.
static func is_nursed(sim: Colony, settler: Settler) -> bool:
	return in_a_ward(settler) and is_kept(sim, sim.building_by_id(settler.to_id))


## How many of the sick have no bed in a sick house, nor are on their way to one, and so may give it to those they live with.
static func sick_at_home(sim: Colony) -> int:
	return sim.settlers.filter(func(each: Settler) -> bool: return each.sick > 0 and each.site >= 0 and not (each.task == Settler.Task.VISIT and each.seeks == Need.CARE)).size()


## How many of the sick have nowhere to go because every sick tent and sick house is full, or 0 if one has room or there are none.
static func without_a_bed(sim: Colony) -> int:
	var wards := open_wards(sim)
	return 0 if wards.is_empty() or wards.any(func(each: Building) -> bool: return visitors(sim, each).size() < SEATS[each.kind]) else sick_at_home(sim)


static func open_wards(sim: Colony) -> Array[Building]:
	return sim.buildings.filter(func(each: Building) -> bool: return each.kind in Defs.WARDS and each.done and not each.is_shut() and not each.upgrading)


## How many days the sick take to walk to a sick tent or sick house from the middle of where everyone sleeps, or -1 if nobody can.
static func walk_to_ward(sim: Colony, rect: Rect2i) -> float:
	var beds: Dictionary[Vector2i, int] = {}
	for home in sim.buildings:
		var count := sim.residents_of(home.id).size()
		if count > 0:
			var beside := sim.map.cells_beside(home.rect())
			if not beside.is_empty():
				beds[beside[0]] = count
	var pitched := Camp.tents(sim)
	for cell in pitched:
		beds[cell] = beds.get(cell, 0) + pitched[cell].size()
	var ends := sim.map.cells_beside(rect)
	if beds.is_empty() or ends.is_empty():
		return -1.0
	var middle := Vector2.ZERO
	var count := 0
	for cell in beds:
		middle += Vector2(cell * beds[cell])
		count += beds[cell]
	middle /= maxf(1.0, count)
	var from: Vector2i = beds.keys()[0]
	for cell in beds:
		if Vector2(cell).distance_squared_to(middle) < Vector2(from).distance_squared_to(middle):
			from = cell
	var way := sim.map.find_path(from, ends[0])
	return -1.0 if way.is_empty() and from != ends[0] else Exploring.days_along(sim, way) * 100.0 / B.SICK_WALKS


## How much of the usual danger there is to someone who is sick, as a percentage. A tent only keeps them from the rest.
static func danger(sim: Colony, settler: Settler) -> int:
	if not in_a_ward(settler):
		return 100
	var ward := sim.building_by_id(settler.to_id)
	if ward.kind == Defs.SICK_TENT:
		return 100
	var left := mini(100, (NURSED_DIES if is_nursed(sim, settler) else BED_DIES) * 100 / Repairs.works(ward))
	return 100 - (100 - left) * B.MARSH_WARD / 100 if ward.is_bad_on_marsh(true) else left


# --- For the player --------------------------------------------------------------


## How many people are short of each need, by Need.
static func short_of(sim: Colony) -> Array[int]:
	var counts: Array[int] = [0, 0]
	for settler in sim.settlers:
		for need in counts.size():
			counts[need] += int(settler.site >= 0 and settler.needs[need] < LOW)
	return counts
