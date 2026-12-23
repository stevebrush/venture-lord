extends RefCounted
## Sickness and death.

const B := preload("res://scripts/sim/balance.gd")
const Calendar := preload("res://scripts/sim/calendar.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Households := preload("res://scripts/sim/households.gd")
const Settler := preload("res://scripts/sim/settler.gd")
const Tasks := preload("res://scripts/sim/tasks.gd")
const Tools := preload("res://scripts/sim/tools.gd")
const Burial := preload("res://scripts/sim/burial.gd")


static func count_sick(sim: Colony) -> int:
	var count := 0
	for settler in sim.settlers:
		count += int(settler.sick > 0)
	return count


static func die(sim: Colony, settler: Settler, cause: String) -> void:
	Tasks.give_up(sim, settler)  # Puts down whatever they had.
	Tools.drop(sim, settler)
	sim.settlers.erase(settler)
	Burial.lay_out(sim, settler)
	sim.dead.append({"name": settler.name, "day": sim.day(), "of": cause})
	sim.tell({"kind": "death", "name": settler.name, "of": cause})
	mourn(sim, settler)


## One day of getting sick, or over it. Bad water does it, after a while, and so do winter
## nights without a roof and sleeping beside someone who has it. Being hungry, low in spirits or without a home
## makes it likelier and deadlier, and good spirits and a house that is kept keep it off.
static func update_health(sim: Colony, settler: Settler) -> void:
	settler.tainted = settler.tainted * B.TAINT_LASTS / 100
	var home := sim.building_by_id(settler.home)
	if home != null and home.is_boggy_home():
		settler.tainted += B.MARSH_AIR
	if home == null and settler.site >= 0:
		settler.tainted += cold(sim)
	if settler.site >= 0 and not Burial.tends_graves(sim, settler):
		settler.tainted += B.BODY_TAINT * mini(B.MOST_BODIES, Burial.lying_near(sim, settler.cell(), B.BODY_REACH))
	var is_hungry := settler.hunger_state() != Settler.Hunger.FED
	if settler.sick > 0:
		settler.sick -= 1
		if settler.sick > 0:
			return
		var danger := B.SICK_DIES + (B.SICK_DIES_OUTSIDE if settler.home == 0 else 0)
		danger += B.SICK_DIES_HUNGRY if is_hungry else 0
		danger += B.GLOOM_KILLS * (100 - settler.morale) / 100 - settler.spirits
		if sim.rng.randi_range(1, 100) <= danger:
			die(sim, settler, "sickness")
		else:
			get_well(sim, settler)
		return
	if settler.site < 0:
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
			fall_sick(sim, settler)
			if sick_beside == 1:  # Once for each time it starts to go round.
				sim.tell({"kind": "going_round", "name": settler.name, "home": sim.building_by_id(settler.home).title()})
			return
	if settler.tainted <= B.SICKENS_AT:
		return
	var odds := (settler.tainted - B.SICKENS_AT) * B.SICK_ODDS
	odds = odds * B.SICK_OUTSIDE / 100 if settler.home == 0 else odds
	odds = odds * B.SICK_HUNGRY / 100 if is_hungry else odds
	odds = odds * in_spirits(settler) / 100 * kept / 100
	if sim.rng.randi_range(1, 100000) <= odds:
		fall_sick(sim, settler)


## What a night out in the open does to someone at this time of year.
static func cold(sim: Colony) -> int:
	return B.COLD[int(Calendar.date(sim.day())["month"]) - 1]


## How likely someone is to fall sick, as a percentage of the usual, for how they feel.
static func in_spirits(settler: Settler) -> int:
	return maxi(10, 100 + B.GLOOM_SICKENS * (100 - settler.morale) / 100 - B.SPIRITS_GUARD * settler.spirits)


## How many of those someone sleeps beside are sick.
static func sick_at_home(sim: Colony, settler: Settler) -> int:
	if settler.home == 0:
		return 0
	var count := 0
	for other in sim.settlers:
		count += int(other.home == settler.home and other.sick > 0 and other != settler)
	return count


## Those with work stay at it, and get little done. Everyone else lies down.
static func fall_sick(sim: Colony, settler: Settler) -> void:
	if count_sick(sim) == 0:
		sim.tell({"kind": "sick", "name": settler.name})
	if settler.site == 0 or settler.task in [Settler.Task.STEAL, Settler.Task.STOCKS, Settler.Task.DESERT]:
		Tasks.give_up(sim, settler)
	settler.sick = sim.rng.randi_range(B.SICK_DAYS.x, B.SICK_DAYS.y)
	sim.revision += 1


static func get_well(sim: Colony, settler: Settler) -> void:
	settler.sick = 0
	settler.tainted = settler.tainted * B.TAINT_AFTER / 100
	if settler.site == 0:
		settler.clear_task()
	sim.revision += 1


## Friends take a death hard, wherever they are, and everyone else a little.
static func mourn(sim: Colony, lost: Settler) -> void:
	sim.deaths_lately = sim.deaths_lately.filter(func(when: int) -> bool: return sim.day() - when < B.DEATHS_REMEMBERED)
	sim.deaths_lately.append(sim.day())
	for settler in sim.settlers:
		if settler.friends.has(lost.id):
			settler.mourns = lost.name
			settler.grief = B.GRIEVES_FOR
