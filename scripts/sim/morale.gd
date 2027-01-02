extends RefCounted
## How people feel, and how fast that makes them work. complaints() says what is
## wrong, if anything.

const Homesteads := preload("res://scripts/sim/homesteads.gd")
const Shifts := preload("res://scripts/sim/shifts.gd")
const Repairs := preload("res://scripts/sim/repairs.gd")
const B := preload("res://scripts/sim/balance.gd")
const Building := preload("res://scripts/sim/building.gd")
const Cards := preload("res://scripts/sim/cards.gd")
const Calendar := preload("res://scripts/sim/calendar.gd")
const Camp := preload("res://scripts/sim/camp.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Health := preload("res://scripts/sim/health.gd")
const Meals := preload("res://scripts/sim/meals.gd")
const Needs := preload("res://scripts/sim/needs.gd")
const PrivateStore := preload("res://scripts/sim/private_store.gd")
const Sailors := preload("res://scripts/sim/sailors.gd")
const Settler := preload("res://scripts/sim/settler.gd")
const Weddings := preload("res://scripts/sim/weddings.gd")
const Worship := preload("res://scripts/sim/worship.gd")
const Burial := preload("res://scripts/sim/burial.gd")
const Food := preload("res://scripts/sim/food.gd")
const Crime := preload("res://scripts/sim/crime.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Households := preload("res://scripts/sim/households.gd")
const Rats := preload("res://scripts/sim/rats.gd")
const Ranks := preload("res://scripts/sim/ranks.gd")


## What a chapel nearby makes easier to bear.
const EASED_AT_CHAPEL: Array[B.Complaint] = [B.Complaint.GRIEF, B.Complaint.DEATHS, B.Complaint.SICK, B.Complaint.SICKLY, B.Complaint.UNBURIED]

## What those on a homestead still mind.
const ON_THEIR_OWN: Array[B.Complaint] = [B.Complaint.SICK, B.Complaint.GRIEF, B.Complaint.MARSH_AIR, B.Complaint.HUNGRY, B.Complaint.STARVING]

## By Needs.Need: what they say when they have none of it, and when they have plenty.
const WANTING: Array[B.Complaint] = [B.Complaint.WEARY, B.Complaint.NO_PRAYERS]
const GLAD_OF: Array[B.Pleasure] = [B.Pleasure.REFRESHED, B.Pleasure.FAITH]


## Everything someone has to complain about, as a Complaint and the points it costs
## them. Each is something the player can put right.
static func complaints(sim: Colony, settler: Settler) -> Dictionary[B.Complaint, int]:
	var found: Dictionary[B.Complaint, int] = {}
	var eased := Worship.eased_to(sim, settler)
	var add := func(complaint: B.Complaint, points: int) -> void:
		var minds: Dictionary = B.MINDS[settler.demeanor]
		points = points * int(minds.get(complaint, 100)) / 100
		if complaint in EASED_AT_CHAPEL:
			points = points * eased / 100
		if points < 0:
			found[complaint] = points
	match settler.hunger_state():
		Settler.Hunger.HUNGRY:
			add.call(B.Complaint.HUNGRY, B.COMPLAINTS[B.Complaint.HUNGRY])
		Settler.Hunger.STARVING:
			add.call(B.Complaint.STARVING, B.COMPLAINTS[B.Complaint.STARVING])
	if Food.ration_for(sim, settler) != sim.ration:
		add.call(B.Complaint.NO_WORK_NO_FOOD, B.COMPLAINTS[B.Complaint.NO_WORK_NO_FOOD])
	if sim.ration == B.Ration.SHORT and not Households.eats_at_home(sim, settler):
		add.call(B.Complaint.SHORT_RATIONS, B.COMPLAINTS[B.Complaint.SHORT_RATIONS])
	if settler.last_meal == Settler.Meal.COLD and settler.since_meal < B.MEAL_REMEMBERED:
		add.call(B.Complaint.COLD_FOOD, B.COMPLAINTS[B.Complaint.COLD_FOOD])
	if settler.drank >= (B.MEALS_TASTE_FOUL if sim.picks_work else B.TASTES_FOUL) and settler.since_meal < B.MEAL_REMEMBERED:
		add.call(B.Complaint.FOUL_WATER, B.COMPLAINTS[B.Complaint.FOUL_WATER])
	if settler.ate >= B.TASTES_BAD and settler.since_meal < B.MEAL_REMEMBERED:
		add.call(B.Complaint.BAD_FOOD, B.COMPLAINTS[B.Complaint.BAD_FOOD])
	if settler.sick > 0:
		add.call(B.Complaint.SICK, B.COMPLAINTS[B.Complaint.SICK])
	var home := sim.building_by_id(settler.home)
	var is_there := not Camp.sleeps_out(sim, settler)
	if home != null and is_there and home.is_boggy_home():
		add.call(B.Complaint.MARSH_AIR, B.COMPLAINTS[B.Complaint.MARSH_AIR])
	if home != null and is_there and home.kind in Defs.SHARED_HOMES and Rats.bother(sim, home):
		add.call(B.Complaint.RATS, B.RATS_WEIGH if sim.picks_work else B.COMPLAINTS[B.Complaint.RATS])
	if home != null and home.is_cold:
		add.call(B.Complaint.NO_HEARTH, B.COMPLAINTS[B.Complaint.NO_HEARTH])
	if settler.home == 0:
		add.call(B.Complaint.OUTSIDE, B.OUTSIDE[int(Calendar.date(sim.day())["month"]) - 1])
		if sim.day() - sim.last_rain < B.WET_FOR:
			add.call(B.Complaint.RAIN, B.COMPLAINTS[B.Complaint.RAIN])
	var site := sim.building_by_id(settler.site)
	if not sim.picks_work and site != null and settler.dislikes(site.work_kind()):
		var hated := B.Complaint.HATED_JOB
		if settler.hates != site.work_kind():
			hated = B.Complaint.HARD_LABOR
		add.call(hated, B.COMPLAINTS[hated])
	if settler.grief > 0:
		add.call(B.Complaint.GRIEF, B.COMPLAINTS[B.Complaint.GRIEF] * settler.grief / B.GRIEVES_FOR)
	var deaths := Health.deaths_lately(sim)
	if deaths > B.FEW_DEATHS:
		var weighs := maxi(B.DEATHS_WEIGH_MOST, B.DEATHS_WEIGH * dead_share(sim)) if sim.picks_work else maxi(B.MOST_DEATHS, deaths * B.COMPLAINTS[B.Complaint.DEATHS])
		add.call(B.Complaint.DEATHS, weighs)
	var sickly := Health.count_sick(sim) * 100 / maxi(1, sim.settlers.size())
	if settler.sick == 0 and sickly > B.FEW_SICK:
		add.call(B.Complaint.SICKLY, maxi(B.SICKLY_WEIGHS_MOST, B.SICKLY_WEIGHS * sickly / 100) if sim.picks_work else B.COMPLAINTS[B.Complaint.SICKLY] * sickly / 100)
	if not sim.bodies.is_empty() and settler.site >= 0 and not Burial.tends_graves(sim, settler) and Burial.lying_near(sim, settler.cell(), B.BODY_SEEN) > 0:
		add.call(B.Complaint.UNBURIED, B.COMPLAINTS[B.Complaint.UNBURIED])
	if sim.day() < settler.punished_until:
		add.call(B.Complaint.WHIPPED, B.COMPLAINTS[B.Complaint.WHIPPED])
	if Worship.is_slighted(sim, settler):
		add.call(B.Complaint.NO_SABBATH, B.COMPLAINTS[B.Complaint.NO_SABBATH])
	if sim.ship.forbids_trade and Sailors.are_here(sim):
		add.call(B.Complaint.NO_TRADE, B.COMPLAINTS[B.Complaint.NO_TRADE])
	if PrivateStore.is_resented(sim):
		add.call(B.Complaint.PRIVATE_STORE, B.COMPLAINTS[B.Complaint.PRIVATE_STORE])
	if sim.picks_work and settler.site >= 0:
		for need: int in WANTING.size():
			if settler.needs[need] < Needs.BARE:
				add.call(WANTING[need], B.COMPLAINTS[WANTING[need]])
		if Ranks.rank(sim) >= Ranks.Rank.TOWN and not Homesteads.is_planter(sim, settler) and sim.settler_by_id(settler.spouse) != null:
			add.call(B.Complaint.NO_HOME, B.COMPLAINTS[B.Complaint.NO_HOME])
		if misses_chapel(sim) and Worship.has_lesser(sim):  # Those with nowhere at all to pray long for it anyway.
			add.call(B.Complaint.NO_CHAPEL, B.COMPLAINTS[B.Complaint.NO_CHAPEL])
		if Crime.weighs(sim, settler) > 0:
			add.call(B.Complaint.ROBBED, B.COMPLAINTS[B.Complaint.ROBBED] * Crime.weighs(sim, settler))
		if Weddings.grumbles(sim, settler):
			add.call(B.Complaint.UNWED, B.COMPLAINTS[B.Complaint.UNWED])
		if home != null and home.broken:
			add.call(B.Complaint.LEAKS, B.COMPLAINTS[B.Complaint.LEAKS])
	if Homesteads.is_settled(sim, settler):  # What goes on in the town is nothing to them.
		for complaint: B.Complaint in found.keys():
			if complaint not in ON_THEIR_OWN:
				found.erase(complaint)
	return found


## The good things someone has to say just now. They show that what the player did
## has worked, and for someone content they add up to good spirits.
static func pleasures(sim: Colony, settler: Settler) -> Array[B.Pleasure]:
	var found: Array[B.Pleasure] = []
	if settler.ate_hot() and settler.since_meal < B.MEAL_ENJOYED:
		found.append({
			Settler.Meal.BAKED: B.Pleasure.BREAD, Settler.Meal.GOOD: B.Pleasure.GOOD_MEAL, Settler.Meal.HEARTY: B.Pleasure.HEARTY_MEAL,
		}.get(settler.last_meal, B.Pleasure.HOT_MEAL))
	if Households.house_of(sim, settler) != null or Homesteads.is_settled(sim, settler):
		found.append(B.Pleasure.OWN_HOME)
	elif settler.home != 0 and not sim.building_by_id(settler.home).is_cold:
		# When it is new, or when they would be miserable without it.
		var month: int = Calendar.date(sim.day())["month"]
		var is_bad_out := sim.weather.raining or -B.OUTSIDE[month - 1] >= B.SPEAKS_UP
		if is_bad_out or sim.day() - settler.moved_in < B.ROOF_IS_NEW:
			found.append(B.Pleasure.ROOF)
	var site := sim.building_by_id(settler.site)
	if site != null and settler.is_good_at(site.work_kind()):
		found.append(B.Pleasure.GOOD_AT_IT)
	elif not sim.picks_work and site != null and site.work_kind() != Defs.Work.NONE and settler.prefers() == site.work_kind():
		found.append(B.Pleasure.LIKES_IT)
	if sim.day() - sim.last_harvest < B.NEWS_REMEMBERED:
		found.append(B.Pleasure.HARVEST)
	if sim.day() - sim.last_safe_return < B.NEWS_REMEMBERED:
		found.append(B.Pleasure.EXPLORERS)
	if Worship.eased_to(sim, settler) < 100 and (settler.grief > 0 or settler.sick > 0):
		found.append(B.Pleasure.PRAYERS)
	if PrivateStore.is_cheered(sim):
		found.append(B.Pleasure.SHARED)
	if sim.picks_work and settler.site >= 0:
		for need: int in GLAD_OF.size():
			if settler.needs[need] >= Needs.GLAD:
				found.append(GLAD_OF[need])
		if Needs.is_cheered(sim, settler):
			found.append(B.Pleasure.TREAT)
		if settler.sick > 0 and Needs.is_nursed(sim, settler):
			found.append(B.Pleasure.NURSED)
	if Worship.rests(sim, settler):
		found.append(B.Pleasure.SABBATH)
	elif Worship.rested_boost(sim, settler) > 0 and settler.site >= 0:
		found.append(B.Pleasure.RESTED)
	return found


## What someone's morale is heading for.
static func morale_ahead(sim: Colony, settler: Settler) -> int:
	var total := 100
	var found := complaints(sim, settler)
	for complaint in found:
		total += found[complaint] if complaint != B.Complaint.NO_CHAPEL else 0  # That is only the reason for the most there is.
	if PrivateStore.is_cheered(sim):
		total += B.STORE_CHEERS
	if Homesteads.is_settled(sim, settler):
		return clampi(total + B.HOME_LIFTS, 0, 100)
	if sim.picks_work and Households.house_of(sim, settler) != null:
		total += B.HOME_LIFTS
	if Needs.is_cheered(sim, settler):
		total += settler.cheer
	var most := 100
	if sim.picks_work and is_stricken(sim):
		most = B.STRICKEN_MOST
	elif misses_chapel(sim):
		most = B.NO_CHAPEL_MOST
	return clampi(total, 0, most)


## How many of every 100 have died lately.
static func dead_share(sim: Colony) -> int:
	var deaths := Health.deaths_lately(sim)
	return deaths * 100 / maxi(1, sim.settlers.size() + deaths)


## Whether so many are sick, or have died, that nobody could be content.
static func is_stricken(sim: Colony) -> bool:
	return dead_share(sim) > B.STRICKEN or Health.count_sick(sim) * 100 / maxi(1, sim.settlers.size()) > B.STRICKEN


## Whether people have been here long enough, in what is more than a camp, to want a proper church, and there is none that they can use.
static func misses_chapel(sim: Colony) -> bool:
	if not sim.picks_work or sim.day() < B.CHAPEL_FROM or Ranks.rank(sim) < Ranks.Rank.SETTLEMENT:
		return false
	return not sim.buildings.any(func(each: Building) -> bool: return each.kind == Defs.CHAPEL and each.done and not each.is_shut())


static func average_morale(sim: Colony) -> int:
	var total := 0
	for settler in sim.settlers:
		total += settler.morale
	return total / maxi(1, sim.settlers.size())


## How fast someone works, as a percentage.
## Those away exploring didn't rest at the chapel.
static func pace(sim: Colony, settler: Settler) -> int:
	if sim.needs_off:
		return sim.work_speed
	var rested := Worship.rested_boost(sim, settler) if settler.site >= 0 else 0
	var pace := settler.pace() * (100 + rested) / 100 * sim.work_speed / 100
	return pace * Repairs.works(sim.building_by_id(settler.site)) / 100 * (Shifts.PACE if Shifts.is_on(sim) else 100) / 100 if sim.picks_work and settler.site > 0 else pace


## One day's change of heart. Those at the end of their tether down tools.
static func update_morale(sim: Colony, settler: Settler) -> void:
	var is_fed_well := settler.ate_hot() and settler.since_meal < B.MEAL_REMEMBERED
	settler.grief = maxi(0, settler.grief - (2 if is_fed_well else 1))
	var regains := B.REGAINS_A_DAY + (B.MEAL_CHEERS if is_fed_well else 0)
	if is_fed_well and settler.last_meal in Meals.SERVED:
		regains += Meals.CHEERS[Meals.SERVED.find(settler.last_meal)]
	if sim.day() - maxi(sim.last_harvest, sim.last_safe_return) < B.NEWS_REMEMBERED:
		regains += B.NEWS_CHEERS
	if Worship.rests(sim, settler):
		regains += B.SABBATH_CHEERS
	var change := morale_ahead(sim, settler) - settler.morale
	settler.morale += clampi(change, -B.LOSES_A_DAY, regains)
	if settler.morale < B.REFUSES_AT:
		settler.refuses = true
		if settler.has_work():
			Burial.put_down(sim, settler)
			settler.clear_task()
	elif settler.morale >= B.WORKS_AGAIN_AT:
		settler.refuses = false
	settler.spirits = good_spirits(sim, settler)


## What someone's good spirits come to, from what they are glad of, if they are content.
static func good_spirits(sim: Colony, settler: Settler) -> int:
	if settler.morale < B.SPIRITS_FROM:
		return 0
	var total := 0
	for pleasure in pleasures(sim, settler):
		total += int(B.GLAD.get(pleasure, 0))
	return mini(total, B.SPIRITS_MOST)


static func average_spirits(sim: Colony) -> int:
	var total := 0
	for settler in sim.settlers:
		total += settler.spirits
	return total / maxi(1, sim.settlers.size())
