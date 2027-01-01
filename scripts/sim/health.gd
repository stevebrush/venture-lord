extends RefCounted
## Sickness and death.

const B := preload("res://scripts/sim/balance.gd")
const Building := preload("res://scripts/sim/building.gd")
const Calendar := preload("res://scripts/sim/calendar.gd")
const Camp := preload("res://scripts/sim/camp.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Crews := preload("res://scripts/sim/crews.gd")
const Households := preload("res://scripts/sim/households.gd")
const Needs := preload("res://scripts/sim/needs.gd")
const Nuisance := preload("res://scripts/sim/nuisance.gd")
const PrivateStore := preload("res://scripts/sim/private_store.gd")
const Settler := preload("res://scripts/sim/settler.gd")
const Tasks := preload("res://scripts/sim/tasks.gd")
const Tools := preload("res://scripts/sim/tools.gd")
const W := preload("res://scripts/sim/war_balance.gd")
const Winter := preload("res://scripts/sim/winter.gd")
const Burial := preload("res://scripts/sim/burial.gd")


## What the player reads, where people choose their own work: four causes, each with one thing to do about it.
enum Group { WATER, AIR, COLD, CAUGHT }

const GROUPS := {
	Settler.Cause.WATER: Group.WATER, Settler.Cause.FOOD: Group.WATER, Settler.Cause.MARSH: Group.AIR, Settler.Cause.HOGS: Group.AIR,
	Settler.Cause.BODIES: Group.AIR, Settler.Cause.COLD: Group.COLD, Settler.Cause.CAUGHT: Group.CAUGHT,
}


## Where people choose their own work, whatever the player does: chances in 100,000 each day of a fever that comes from nowhere,
const FEVER := 80
## and of falling sick from the cold in a home with mud walls and a fire in it, by month from January. Twice as much in a hard frost.
const CHILL: Array[int] = [250, 250, 100, 0, 0, 0, 0, 0, 0, 0, 100, 200]
const CHILL_BOARDED := 50  ## Percent of it with clapboard on the walls,
const CHILL_BRICKED := 25  ## and with brick.


static func count_sick(sim: Colony) -> int:
	return sim.once(&"sick", func() -> int: return _count_sick(sim))


static func _count_sick(sim: Colony) -> int:
	var count := 0
	for settler in sim.settlers:
		count += int(settler.sick > 0)
	return count


static func die(sim: Colony, settler: Settler, cause: String) -> void:
	Tasks.give_up(sim, settler)  # Puts down whatever they had.
	Tools.drop(sim, settler)
	sim.settlers.erase(settler)
	Burial.lay_out(sim, settler)
	Crews.tell_of_loss(sim, sim.building_by_id(settler.site))
	var entry := {"name": settler.name, "day": sim.day(), "of": cause}
	if cause == "sickness":
		entry["group"] = GROUPS.get(settler.sick_of, -1)  # A fever that came from nowhere has none.
	sim.dead.append(entry)
	sim.tell({"kind": "death", "name": settler.name, "of": cause})
	mourn(sim, settler)


## One day of getting sick, or over it. Bad water does it, after a while, and so do winter
## nights without a roof or a fire, and sleeping beside someone who has it. Being hungry, low in
## spirits or without a home makes it likelier and deadlier, and good spirits and a house
## that is kept keep it off.
static func update_health(sim: Colony, settler: Settler) -> void:
	_fade(settler, B.TIDAL_LASTS if sim.is_tidal else B.TAINT_LASTS)
	var home := sim.building_by_id(settler.home)
	if home != null and home.is_boggy_home() and not Camp.sleeps_out(sim, settler):
		taint(settler, Settler.Cause.MARSH, B.MARSH_AIR, home.id)
	if home != null and not Camp.sleeps_out(sim, settler) and Nuisance.is_at(sim, home, Nuisance.Kind.HOGS):
		taint(settler, Settler.Cause.HOGS, B.HOG_AIR, Nuisance.source_of(sim, home, Nuisance.Kind.HOGS))
	if home != null and not Needs.in_a_ward(settler):
		var ward := sim.building_by_id(Nuisance.source_of(sim, home, Nuisance.Kind.SICK))
		if ward != null and Needs.patients(sim, ward) > 0:
			taint(settler, Settler.Cause.CAUGHT, B.WARD_AIR, ward.id)
	var is_roofless := home == null or camps_in_the_cold(sim, settler)
	var is_exposed := (is_roofless or home.is_cold) and not Needs.in_a_ward(settler)
	if is_exposed and settler.site >= 0:
		taint(settler, Settler.Cause.COLD, cold(sim), settler.home)
	if settler.site >= 0 and not Burial.tends_graves(sim, settler):
		taint(settler, Settler.Cause.BODIES, B.BODY_TAINT * mini(B.MOST_BODIES, Burial.lying_near(sim, settler.cell(), B.BODY_REACH)))
	var is_hungry := settler.hunger_state() != Settler.Hunger.FED
	if settler.sick > 0:
		settler.drank_foul = 0
		settler.sick = maxi(0, settler.sick - (2 if Needs.is_nursed(sim, settler) else 1))
		if settler.sick > 0:
			return
		var danger := B.SICK_DIES + (B.SICK_DIES_OUTSIDE if is_exposed else 0)
		danger += B.COLD_KILLS if is_exposed and settler.sick_of == Settler.Cause.COLD and cold(sim) > 0 else 0
		danger += B.SICK_DIES_HUNGRY if is_hungry else 0
		danger += B.GLOOM_KILLS * (100 - settler.morale) / 100 - settler.spirits
		if PrivateStore.feeds_the_sick(sim):
			danger = danger * B.STORE_SAVES / 100
		if sim.day() < sim.root_until:
			danger = danger * B.ROOT_SAVES / 100
		if settler.sick_of == Settler.Cause.WOUND:
			danger = danger * W.WOUND_KILLS / 100
		danger = danger * Needs.danger(sim, settler) / 100
		if sim.rng.randi_range(1, 100) <= danger:
			die(sim, settler, "wounds" if settler.sick_of == Settler.Cause.WOUND else "sickness")
		else:
			get_well(sim, settler)
		return
	if settler.site < 0:
		return
	if _sickens_from_water(sim, settler, is_roofless, is_hungry):
		return
	if is_exposed and Winter.is_frost(sim):  # It doesn't wait to build up.
		var bitten := B.FROST_SICKENS * in_spirits(settler) / 100
		bitten = bitten * B.SICK_HUNGRY / 100 if is_hungry else bitten
		if sim.rng.randi_range(1, 100000) <= bitten:
			settler.taint_from[Settler.Cause.COLD] = settler.home
			fall_sick(sim, settler, Settler.Cause.COLD, B.FROST_SICK_DAYS)
			return
	# Clean linen, and somebody to see to things.
	var house := Households.house_of(sim, settler)
	var kept := B.KEPT_SICKENS if house != null and Households.keeper_of(sim, house) != null else 100
	var sick_beside := sick_at_home(sim, settler)
	if sick_beside > 0:
		var catching := sick_beside * B.CATCH_ODDS
		catching = catching * B.SICK_HUNGRY / 100 if is_hungry else catching
		catching = catching * in_spirits(settler) / 100 * kept / 100
		if sim.rng.randi_range(1, 100000) <= catching:
			settler.taint_from[Settler.Cause.CAUGHT] = Camp.sleeps_at(sim, settler)
			fall_sick(sim, settler, Settler.Cause.CAUGHT)
			if sick_beside == 1:  # Once for each time it starts to go round.
				sim.tell({"kind": "going_round", "name": settler.name, "home": sim.building_by_id(Camp.sleeps_at(sim, settler)).title(), "is_out": Camp.sleeps_out(sim, settler)}, settler)
			return
	if sim.picks_work:
		if sim.rng.randi_range(1, 100000) <= FEVER * in_spirits(settler) / 100:
			fall_sick(sim, settler, Settler.Cause.CHANCE)
			return
		if not is_exposed and not Needs.in_a_ward(settler) and sim.rng.randi_range(1, 100000) <= chill(sim, home) * in_spirits(settler) / 100:
			settler.taint_from[Settler.Cause.COLD] = home.id
			fall_sick(sim, settler, Settler.Cause.COLD)
			return
	if settler.tainted <= B.SICKENS_AT:
		return
	if sim.rng.randi_range(1, 100000) <= _for_someone(sim, settler, (settler.tainted - B.SICKENS_AT) * B.SICK_ODDS, is_roofless, is_hungry) * kept / 100:
		fall_sick(sim, settler, _worst_taint(settler))


## Chances that go by how someone is.
static func _for_someone(sim: Colony, settler: Settler, odds: int, is_roofless: bool, is_hungry: bool) -> int:
	odds = odds * B.SICK_OUTSIDE / 100 if is_roofless else odds
	odds = odds * B.SICK_HUNGRY / 100 if is_hungry else odds
	odds = odds * in_spirits(settler) / 100
	return odds * B.NEW_SICKEN / 100 if is_first_summer(sim, settler) else odds


## What someone drinks with a meal. Where people choose their own work, foul water may make them sick by the next morning, and if it
## doesn't, no harm is left. Elsewhere it builds up.
static func drink(sim: Colony, settler: Settler, harm: int, from: int) -> void:
	if not sim.picks_work:
		taint(settler, Settler.Cause.WATER, harm, from)
	elif harm > 0:
		settler.drank_foul += harm
		settler.taint_from[Settler.Cause.WATER] = from


static func _sickens_from_water(sim: Colony, settler: Settler, is_roofless: bool, is_hungry: bool) -> bool:
	if settler.drank_foul == 0:
		return false
	var odds := _for_someone(sim, settler, settler.drank_foul, is_roofless, is_hungry)
	settler.drank_foul = 0
	if sim.rng.randi_range(1, 100000) > odds:
		return false
	fall_sick(sim, settler, Settler.Cause.WATER)
	return true


## Whether it is someone's first summer in the country, and they weren't among the first, whose
## summer was bad enough. Only at Jamestown.
static func is_first_summer(sim: Colony, settler: Settler) -> bool:
	var month: int = Calendar.date(sim.day())["month"]
	return month >= B.FIRST_SUMMER.x and month <= B.FIRST_SUMMER.y and is_new(sim, settler)


## Whether someone has yet to live through a summer here.
static func is_new(sim: Colony, settler: Settler) -> bool:
	return sim.ship.is_real and settler.came > 0 and settler.came + Calendar.days_until(settler.came, Vector2i(B.FIRST_SUMMER.y + 1, 1)) > sim.day()


static func count_new(sim: Colony) -> int:
	return sim.settlers.filter(func(each: Settler) -> bool: return is_new(sim, each)).size()


## Something bad for someone, which may make them sick in time. `from` is the building that does it.
static func taint(settler: Settler, cause: Settler.Cause, amount: int, from := 0) -> void:
	if amount > 0:
		settler.taint_from[cause] = from
	settler.tainted += amount
	settler.taints[cause] += amount


## `kept` is the percentage of it that stays.
static func _fade(settler: Settler, kept: int) -> void:
	settler.tainted = settler.tainted * kept / 100
	for i in settler.taints.size():
		settler.taints[i] = settler.taints[i] * kept / 100


static func _worst_taint(settler: Settler) -> Settler.Cause:
	return settler.taints.find(settler.taints.max()) as Settler.Cause


## Those who are sick, and not only hurt.
static func count_ill(sim: Colony) -> int:
	return count_sick(sim) - causes(sim).get(Settler.Cause.WOUND, 0)


## How many of the sick each Cause has, the commonest first.
static func causes(sim: Colony) -> Dictionary[Settler.Cause, int]:
	var counts: Dictionary[Settler.Cause, int] = {}
	for settler in sim.settlers:
		if settler.sick > 0:
			counts[settler.sick_of] = counts.get(settler.sick_of, 0) + 1
	var order := counts.keys()
	order.sort_custom(func(a: Settler.Cause, b: Settler.Cause) -> bool: return counts[a] > counts[b] or counts[a] == counts[b] and a < b)
	var sorted: Dictionary[Settler.Cause, int] = {}
	for cause: Settler.Cause in order:
		sorted[cause] = counts[cause]
	return sorted


## Where those who are sick now got it: a "place", by its id, or 0 for the tents and the dead lying about, the "group" of
## causes, and the "count", the most first.
static func sources(sim: Colony) -> Array[Dictionary]:
	return sim.once(&"sick from", func() -> Array[Dictionary]: return _sources(sim))


static func _sources(sim: Colony) -> Array[Dictionary]:
	var found: Dictionary[Vector2i, Dictionary] = {}
	for settler in sim.settlers:
		if settler.sick == 0 or not GROUPS.has(settler.sick_of):
			continue
		var place := settler.sick_at if sim.building_by_id(settler.sick_at) != null else 0
		var key := Vector2i(place, settler.sick_of if place == 0 else GROUPS[settler.sick_of])
		if not found.has(key):
			found[key] = {"place": place, "group": GROUPS[settler.sick_of], "of": settler.sick_of, "count": 0}
		found[key]["count"] += 1
	var those: Array[Dictionary] = []
	those.assign(found.values())
	those.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return a["count"] > b["count"] or a["count"] == b["count"] and (a["place"] < b["place"] or a["place"] == b["place"] and a["of"] < b["of"])
	)
	return those


## How many of the sick each Group has, the commonest first.
static func groups(sim: Colony) -> Dictionary[Group, int]:
	var counts: Dictionary[Group, int] = {}
	for each in sources(sim):
		counts[each["group"]] = counts.get(each["group"], 0) + int(each["count"])
	var order := counts.keys()
	order.sort_custom(func(a: Group, b: Group) -> bool: return counts[a] > counts[b] or counts[a] == counts[b] and a < b)
	var sorted: Dictionary[Group, int] = {}
	for group: Group in order:
		sorted[group] = counts[group]
	return sorted


## How many deaths people still have on their minds.
static func deaths_lately(sim: Colony) -> int:
	return sim.deaths_lately.filter(func(when: int) -> bool: return sim.day() - when < B.DEATHS_REMEMBERED).size()


## What to put right first: what made most of the sick so. Those who caught it caught it
## from someone, so that only counts if it is all there is.
static func main_cause(sim: Colony) -> Settler.Cause:
	for cause in causes(sim):
		if cause not in [Settler.Cause.CAUGHT, Settler.Cause.WOUND, Settler.Cause.CHANCE]:
			return cause
	return Settler.Cause.CAUGHT


## What a night without a fire or a roof does to someone at this time of year.
static func cold(sim: Colony) -> int:
	var bites: int = B.COLD[int(Calendar.date(sim.day())["month"]) - 1]
	return bites * B.FROST_BITES / 100 if Winter.is_frost(sim) else bites


## The chance, in 100,000, that somebody who sleeps in a warm home falls sick from the cold all the same today.
static func chill(sim: Colony, home: Building) -> int:
	var odds := CHILL[int(Calendar.date(sim.day())["month"]) - 1] * (2 if Winter.is_frost(sim) else 1)
	return odds * (CHILL_BRICKED if home.bricked else CHILL_BOARDED if home.boarded else 100) / 100


## Whether someone with a bed sleeps in a tent by their work, too far from it, at a time of
## year when that is as bad as having none.
static func camps_in_the_cold(sim: Colony, settler: Settler) -> bool:
	return settler.home != 0 and cold(sim) > 0 and Camp.sleeps_out(sim, settler)


## How likely someone is to fall sick, as a percentage of the usual, for how they feel.
static func in_spirits(settler: Settler) -> int:
	return maxi(10, 100 + B.GLOOM_SICKENS * (100 - settler.morale) / 100 - B.SPIRITS_GUARD * settler.spirits)


## How many of those someone sleeps beside are sick. Those who sleep by their work have only
## each other there, and nobody catches it among the tents in the middle of things.
static func sick_at_home(sim: Colony, settler: Settler) -> int:
	var place := Camp.sleeps_at(sim, settler)
	if place == 0:
		return 0
	var count := 0
	for other in sim.settlers:
		if other.sick > 0 and other != settler and not Needs.in_a_ward(other) and (other.home == place or other.site == place):
			count += int(Camp.sleeps_at(sim, other) == place)
	return count


## Those with work stay at it, and get little done. Everyone else lies down. It is news
## when nobody else has it from the same cause.
static func fall_sick(sim: Colony, settler: Settler, cause: Settler.Cause, lasts := B.SICK_DAYS) -> void:
	if cause not in [Settler.Cause.CAUGHT, Settler.Cause.WOUND, Settler.Cause.CHANCE] and not causes(sim).has(cause):
		sim.tell({"kind": "sick", "name": settler.name, "of": cause}, settler)
	settler.sick_of = cause
	settler.sick_at = settler.taint_from[cause] if cause < settler.taint_from.size() else 0
	if settler.site == 0 or settler.task in [Settler.Task.STEAL, Settler.Task.STOCKS, Settler.Task.DESERT]:
		Tasks.give_up(sim, settler)
	settler.sick = sim.rng.randi_range(lasts.x, lasts.y)
	sim.fell_sick += 1
	sim.revision += 1


static func get_well(sim: Colony, settler: Settler) -> void:
	settler.sick = 0
	_fade(settler, B.TAINT_AFTER)
	if settler.site == 0:
		Tasks.give_up(sim, settler)  # They may still have been carrying something when they were sent home.
	sim.revision += 1


## Friends take a death hard, wherever they are, and everyone else a little.
static func mourn(sim: Colony, lost: Settler) -> void:
	sim.deaths_lately = sim.deaths_lately.filter(func(when: int) -> bool: return sim.day() - when < B.DEATHS_REMEMBERED)
	sim.deaths_lately.append(sim.day())
	for settler in sim.settlers:
		if settler.friends.has(lost.id):
			settler.mourns = lost.name
			settler.grief = B.GRIEVES_FOR
