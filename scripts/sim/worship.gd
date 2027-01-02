extends RefCounted
## The chapel, the chaplain, and keeping the Sabbath.
##
## A chapel eases grief, mourning and the misery of sickness a little for whoever is near it,
## more while someone works there to read the prayers, and most if that is a chaplain. Once one stands,
## the colony can keep the Sabbath: nobody works on Sundays but the cooks, fishers and
## hunters, and everyone else gathers at the chapel, and they work all the faster in the week that follows.
## Not keeping it, with a chapel there, is a grumble on the day.
##
## Until there is one, an old sail hung between trees does about half as much for a few logs, as it did
## for Robert Hunt in the summer of 1607. The Sabbath can be kept under it too. It comes down when anything
## better is up. Where people choose their own work the Sabbath is no rule: it is kept once a chapel has bells to call them (see
## fittings.gd), and there is none before that. Where people choose their own work, that is a meeting house, which does no more, and which is
## made into a chapel (`Defs.CHAPEL`) where it stands. See upgrades.gd. There, each chapel's bells are only heard at the places within its
## reach: whoever works at one rests on Sundays, works faster all week and steals less.

const B := preload("res://scripts/sim/balance.gd")
const Building := preload("res://scripts/sim/building.gd")
const Calendar := preload("res://scripts/sim/calendar.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Dismantling := preload("res://scripts/sim/dismantling.gd")
const Reach := preload("res://scripts/sim/reach.gd")
const Settler := preload("res://scripts/sim/settler.gd")
const WorldMap := preload("res://scripts/sim/world_map.gd")

const KEEP_WORKING: Array[Defs.Job] = [Defs.Job.COOK, Defs.Job.FISH, Defs.Job.HUNT, Defs.Job.PATROL, Defs.Job.SMOKE, Defs.Job.SERVE, Defs.Job.GUARD, Defs.Job.WATER, Defs.Job.NURSE, Defs.Job.HERD]  ## On the Sabbath.


static func chapels(sim: Colony) -> Array[Building]:
	var found: Array[Building] = []
	for building in sim.buildings:
		if building.done and not building.broken and building.kind == Defs.CHAPEL:
			found.append(building)
	return found


## Those, and what comes before them: anywhere that prayers are read.
static func churches(sim: Colony) -> Array[Building]:
	var found := chapels(sim)
	for building in sim.buildings:
		if building.done and not building.broken and not building.upgrading and building.kind in Defs.LESSER_CHURCHES:
			found.append(building)
	return found


## How far from it people come to pray.
static func reach(chapel: Building) -> float:
	return B.SAIL_REACH if chapel.kind in Defs.LESSER_CHURCHES else B.CHAPEL_REACH


## The closest finished chapel, or the sail, or null.
static func closest_chapel(sim: Colony, cell: Vector2i) -> Building:
	var best: Building = null
	for chapel in churches(sim):
		if best == null or WorldMap.distance(chapel.rect().get_center(), cell) < WorldMap.distance(best.rect().get_center(), cell):
			best = chapel
	return best


## Whether there is somewhere to pray that is no proper church.
static func has_lesser(sim: Colony) -> bool:
	return sim.buildings.any(func(each: Building) -> bool: return each.kind in Defs.LESSER_CHURCHES and each.done)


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
	return sim.once([&"eases", chapel.id], func() -> int: return _eases_to(sim, chapel))


static func _eases_to(sim: Colony, chapel: Building) -> int:
	var is_sail := chapel.kind in Defs.LESSER_CHURCHES
	if read_by_chaplain(sim, chapel):
		return B.CHAPLAIN_SAIL_EASES if is_sail else B.CHAPLAIN_EASES
	if not _readers(sim, chapel).is_empty():
		return B.SAIL_EASES if is_sail else B.CHAPEL_EASES
	return B.EMPTY_SAIL_EASES if is_sail else B.EMPTY_CHAPEL_EASES


static func read_by_chaplain(sim: Colony, chapel: Building) -> bool:
	return _readers(sim, chapel).any(func(each: Settler) -> bool: return each.skill == B.Skill.CHAPLAIN)


## Whether anyone well reads them there.
static func is_read(sim: Colony, chapel: Building) -> bool:
	return not _readers(sim, chapel).is_empty()


static func _readers(sim: Colony, chapel: Building) -> Array[Settler]:
	var found: Array[Settler] = []
	for id in sim.workers_at(chapel.id):
		var settler := sim.settler_by_id(id)
		if settler.sick == 0 and not settler.refuses:
			found.append(settler)
	return found


## Sends the chaplain to a new church, if he has no other work or serves a poorer one. The old sail comes down.
static func open(sim: Colony, chapel: Building) -> void:
	if chapel.kind != Defs.SAIL_CHURCH:
		for old: Building in sim.buildings.duplicate():
			if old.kind == Defs.SAIL_CHURCH and old.done:
				Dismantling.start(sim, old.id)
	var priest := chaplain(sim)
	if priest == null or priest.sick > 0:
		return
	var now := sim.building_by_id(priest.site)
	if priest.is_idle() or now != null and Defs.CHURCHES.find(now.kind) > Defs.CHURCHES.find(chapel.kind):
		priest.clear_task()
		priest.site = chapel.id


## How much of their grief, mourning and sickness weighs on someone, as a percentage.
static func eased_to(sim: Colony, settler: Settler) -> int:
	if settler.site < 0:
		return 100
	var best := 100
	for chapel in churches(sim):
		if WorldMap.distance(chapel.rect().get_center(), settler.cell()) <= reach(chapel):
			best = mini(best, eases_to(sim, chapel))
	return best


## Whether the colony keeps the Sabbath: with bells on a chapel that stands, where people choose their own work, and else if the player rules so.
static func keeps(sim: Colony) -> bool:
	if not sim.picks_work:
		return sim.keeps_sabbath and not churches(sim).is_empty()
	return sim.once(&"keeps the Sabbath", func() -> bool: return chapels(sim).any(func(each: Building) -> bool: return each.fitted))


## The closest chapel whose bells are heard at a place, or null.
static func bells_for(sim: Colony, place: Building) -> Building:
	return sim.once([&"bells for", place.id], func() -> Building: return _closest_near(sim, place, true))


static func _closest_near(sim: Colony, place: Building, is_rung: bool) -> Building:
	var best: Building = null
	var least := B.CHAPEL_WITHIN
	for chapel in chapels(sim):
		var gap := Reach.gap(chapel.rect(), place.rect(), sim.map)
		if gap <= least and (chapel.fitted or not is_rung):
			best = chapel
			least = gap
	return best


## Whether someone keeps the Sabbath. Elsewhere than where people choose their own work, everyone does or nobody.
static func is_kept_by(sim: Colony, settler: Settler) -> bool:
	if not sim.picks_work:
		return keeps(sim)
	var place := sim.building_by_id(settler.site)
	return place != null and bells_for(sim, place) != null


## Whether today is a day of rest for someone.
static func rests(sim: Colony, settler: Settler) -> bool:
	return is_rest_day(sim) and is_kept_by(sim, settler)


static func is_sabbath(sim: Colony) -> bool:
	return Calendar.weekday(sim.day()) == Calendar.SUNDAY


## Whether today is a day of rest for anybody.
static func is_rest_day(sim: Colony) -> bool:
	return is_sabbath(sim) and keeps(sim)


## Whether people stop work at a place today. Cooks never do: everyone has to eat. Nor do
## fishers and hunters, who are out at their posts, living off what they catch.
static func rests_from(sim: Colony, site: Building) -> bool:
	return is_rest_day(sim) and site.job() not in KEEP_WORKING and (not sim.picks_work or bells_for(sim, site) != null)


## Whether someone grumbles that today is the Sabbath and they are working through it: there is a chapel near, but it has no bells.
static func is_slighted(sim: Colony, settler: Settler) -> bool:
	if not is_sabbath(sim) or is_kept_by(sim, settler):
		return false
	var place := sim.building_by_id(settler.site)
	return not chapels(sim).is_empty() if not sim.picks_work else place != null and _closest_near(sim, place, false) != null


## How much faster than usual people work for having kept the last Sabbath, as a
## percentage. Nothing on the day itself.
static func rested_boost(sim: Colony, settler: Settler) -> int:
	if not is_kept_by(sim, settler):
		return 0
	var since := sim.day() - sim.rested_on
	if since < 1:
		return 0
	return maxi(0, B.SABBATH_BOOST - (since - 1) * B.SABBATH_FADES)


static func keep_sabbath(sim: Colony, on: bool) -> String:
	if sim.picks_work:
		return "It takes bells on a chapel."
	if on and churches(sim).is_empty():
		return "There is nowhere to pray."
	sim.keeps_sabbath = on
	return ""


## Where people gather on the Sabbath. NOWHERE when there is no chapel, or no reason to go.
static func gathers_at(sim: Colony, settler: Settler) -> Vector2i:
	if not rests(sim, settler):
		return Colony.NOWHERE
	var chapel := bells_for(sim, sim.building_by_id(settler.site)) if sim.picks_work else closest_chapel(sim, settler.cell())
	if chapel == null:
		return Colony.NOWHERE
	return chapel.rect().position + chapel.rect().size / 2
