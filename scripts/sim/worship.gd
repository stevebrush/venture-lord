extends RefCounted
## The chapel, the chaplain, and keeping the Sabbath.
##
## A chapel eases grief, mourning and the misery of sickness a little for whoever is near it,
## more while someone works there to read the prayers, and most if that is a chaplain. Once one stands,
## the colony can keep the Sabbath: nobody works on Sundays but the cooks, fishers and
## hunters, and everyone else gathers at the chapel, and they work all the faster in the week that follows.
## Not keeping it, with a chapel there, is a grumble on the day.

const B := preload("res://scripts/sim/balance.gd")
const Building := preload("res://scripts/sim/building.gd")
const Calendar := preload("res://scripts/sim/calendar.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Settler := preload("res://scripts/sim/settler.gd")
const WorldMap := preload("res://scripts/sim/world_map.gd")

const KEEP_WORKING: Array[Defs.Job] = [Defs.Job.COOK, Defs.Job.FISH, Defs.Job.HUNT, Defs.Job.PATROL, Defs.Job.SMOKE, Defs.Job.SERVE, Defs.Job.GUARD, Defs.Job.WATER]  ## On the Sabbath.


static func chapels(sim: Colony) -> Array[Building]:
	var found: Array[Building] = []
	for building in sim.buildings:
		if building.done and building.kind == Defs.CHAPEL:
			found.append(building)
	return found


## The closest finished chapel, or null.
static func closest_chapel(sim: Colony, cell: Vector2i) -> Building:
	var best: Building = null
	for chapel in chapels(sim):
		if best == null or WorldMap.distance(chapel.rect().get_center(), cell) < WorldMap.distance(best.rect().get_center(), cell):
			best = chapel
	return best


## Whoever is the colony's chaplain, alive, whether or not he is serving.
static func chaplain(sim: Colony) -> Settler:
	for settler in sim.settlers:
		if settler.skill == B.Skill.CHAPLAIN:
			return settler
	return null


## Whether someone works at a chapel, reading the prayers.
static func serves(sim: Colony, settler: Settler) -> bool:
	var site := sim.building_by_id(settler.site)
	return site != null and site.job() == Defs.Job.SERVE


## How much of their grief and sickness still weighs on people near a chapel, as a percentage:
## less if someone well reads the prayers there, and least if that is a chaplain.
static func eases_to(sim: Colony, chapel: Building) -> int:
	var best := B.EMPTY_CHAPEL_EASES
	for settler in sim.settlers:
		if settler.site == chapel.id and settler.sick == 0 and not settler.refuses:
			best = mini(best, B.CHAPLAIN_EASES if settler.skill == B.Skill.CHAPLAIN else B.CHAPEL_EASES)
	return best


## Sends the chaplain to a new chapel, if he has no other work.
static func open(sim: Colony, chapel: Building) -> void:
	var priest := chaplain(sim)
	if priest != null and priest.is_idle() and priest.sick == 0:
		priest.clear_task()
		priest.site = chapel.id


## How much of their grief, mourning and sickness weighs on someone, as a percentage.
static func eased_to(sim: Colony, settler: Settler) -> int:
	if settler.site < 0:
		return 100
	var chapel := closest_chapel(sim, settler.cell())
	if chapel == null or WorldMap.distance(chapel.rect().get_center(), settler.cell()) > B.CHAPEL_REACH:
		return 100
	return eases_to(sim, chapel)


static func is_sabbath(sim: Colony) -> bool:
	return Calendar.weekday(sim.day()) == Calendar.SUNDAY


## Whether today is a day of rest.
static func is_rest_day(sim: Colony) -> bool:
	return sim.keeps_sabbath and is_sabbath(sim) and not chapels(sim).is_empty()


## Whether people stop work at a place today. Cooks never do: everyone has to eat. Nor do
## fishers and hunters, who are out at their posts, living off what they catch.
static func rests_from(sim: Colony, site: Building) -> bool:
	return is_rest_day(sim) and site.job() not in KEEP_WORKING


## Whether people grumble that today is the Sabbath and they are working through it.
static func is_slighted(sim: Colony) -> bool:
	return is_sabbath(sim) and not sim.keeps_sabbath and not chapels(sim).is_empty()


## How much faster than usual people work for having kept the last Sabbath, as a
## percentage. Nothing on the day itself.
static func rested_boost(sim: Colony) -> int:
	var since := sim.day() - sim.rested_on
	if since < 1:
		return 0
	return maxi(0, B.SABBATH_BOOST - (since - 1) * B.SABBATH_FADES)


static func keep_sabbath(sim: Colony, on: bool) -> String:
	if on and chapels(sim).is_empty():
		return "Build a chapel first."
	sim.keeps_sabbath = on
	return ""


## Where people gather on the Sabbath. NOWHERE when there is no chapel, or no reason to go.
static func gathers_at(sim: Colony, settler: Settler) -> Vector2i:
	if not is_rest_day(sim):
		return Colony.NOWHERE
	var chapel := closest_chapel(sim, settler.cell())
	if chapel == null:
		return Colony.NOWHERE
	return chapel.rect().position + chapel.rect().size / 2
