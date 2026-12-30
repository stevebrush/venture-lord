extends RefCounted
## On trial, in Survival (`sim.picks_work`): an alley of beaten earth with nine pins, and benches to watch from. Somebody sets
## the pins up. It gives about half as much company as a public house, to those closer by, and only in dry weather
## from April to October. On Saturday afternoons there is a match: whoever is near leaves their work to watch, and it does them as
## much good as ale. English settlers did play: in 1611 Dale found them bowling in the streets of Jamestown.
## For the rating of places of work it counts as a public house, all year, but not as far: see job_rating.gd.

const Building := preload("res://scripts/sim/building.gd")
const Calendar := preload("res://scripts/sim/calendar.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const B := preload("res://scripts/sim/balance.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Homesteads := preload("res://scripts/sim/homesteads.gd")
const Needs := preload("res://scripts/sim/needs.gd")
const Settler := preload("res://scripts/sim/settler.gd")
const Tasks := preload("res://scripts/sim/tasks.gd")
const WorldMap := preload("res://scripts/sim/world_map.gd")
const Staff := preload("res://scripts/sim/staff.gd")
const Worship := preload("res://scripts/sim/worship.gd")

const REACH := B.PINS_WITHIN  ## Cells that anyone comes from.
const GIVES := 45  ## Company,
const MATCH_GIVES := 90  ## and at a match.
const SEATS := 8
const MATCH_SEATS := 40
const MATCH_LASTS := 50  ## Ticks that people watch one for.
const SATURDAY := 6
const FROM := B.TICKS_PER_DAY / 2  ## Into that day.
const BOWLER := Vector2(-2, 0)  ## Where they stand, from its middle before it is turned.
const KEEPER := Vector2(2, 1)
## Where the rest watch from: the benches, and then the open side.
const WATCHERS: Array[Vector2] = [Vector2(-1, -1), Vector2(0, -1), Vector2(1, -1), Vector2(-2, -1), Vector2(2, -1), Vector2(0, 1), Vector2(-1, 1), Vector2(1, 1)]


static func is_one(building: Building) -> bool:
	return building != null and building.kind == Defs.NINE_PINS


static func in_season(sim: Colony) -> bool:
	var month := int(Calendar.date(sim.day())["month"])
	return month >= Needs.WARM.x and month <= Needs.WARM.y


## Whether anybody plays today. Nobody does in the rain, nor while the Sabbath is kept.
static func can_play(sim: Colony) -> bool:
	return in_season(sim) and not sim.weather.raining and not Worship.is_rest_day(sim)


static func is_match(sim: Colony) -> bool:
	return can_play(sim) and Calendar.weekday(sim.day()) == SATURDAY and sim.tick_count % B.TICKS_PER_DAY >= FROM


## How much company there is to be had there now.
static func gives(sim: Colony, court: Building) -> int:
	if not can_play(sim) or not Needs.is_kept(sim, court):
		return 0
	return MATCH_GIVES if is_match(sim) else GIVES


static func seats(sim: Colony) -> int:
	return MATCH_SEATS if is_match(sim) else SEATS


## The match that someone would go to now, or null. Those who are needed where they are stay there.
static func calls(sim: Colony, settler: Settler) -> Building:
	if not is_match(sim) or settler.needs[Needs.Need.COMPANY] + Needs.WORTH_GOING > MATCH_GIVES:
		return null
	var site := sim.building_by_id(settler.site)
	if site != null and (is_one(site) or Homesteads.is_one(site) or Staff.is_place(sim, site) or site.job() in Worship.KEEP_WORKING):
		return null
	for court in sim.buildings:
		if (
			is_one(court) and court.done and not court.is_shut() and WorldMap.distance(settler.cell(), court.cell) <= REACH
			and gives(sim, court) > 0 and Needs.visitors(sim, court).size() < MATCH_SEATS
		):
			return court
	return null


static func cell_of(court: Building, place: Vector2) -> Vector2i:
	return Vector2i((court.middle() + court.turned_round(place)).round())


## Where someone goes to stand or sit.
static func spot(court: Building, settler: Settler) -> Vector2i:
	return cell_of(court, WATCHERS[settler.id % WATCHERS.size()])


## Whoever sets up the pins stands by them.
static func find_work(sim: Colony, settler: Settler, court: Building) -> bool:
	var place := cell_of(court, KEEPER)
	settler.clear_task()
	if settler.cell() != place and sim.map.is_walkable(place) and sim.map.reachable(settler.cell(), place):
		settler.task = Settler.Task.WANDER
		settler.path = sim.map.find_path(settler.cell(), place)
	else:
		settler.wait = B.RETRY_TICKS
	return true
