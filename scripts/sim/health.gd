extends RefCounted
## Sickness and death.

const B := preload("res://scripts/sim/balance.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Crews := preload("res://scripts/sim/crews.gd")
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
	var place := sim.building_by_id(settler.site)
	Tasks.give_up(sim, settler)  # Puts down whatever they had.
	Tools.drop(sim, settler)
	sim.settlers.erase(settler)
	Crews.fill_in(sim, place, 1)
	Burial.lay_out(sim, settler)
	sim.dead.append({"name": settler.name, "day": sim.day(), "of": cause})
	sim.tell({"kind": "death", "name": settler.name, "of": cause})
	mourn(sim, settler)


## One day of getting sick, or over it. Bad water does it, after a while, and so does
## sleeping beside someone who has it. Being hungry, low in spirits or without a home
## makes it likelier and deadlier, and good spirits keep it off.
static func update_health(sim: Colony, settler: Settler) -> void:
	settler.tainted = settler.tainted * B.TAINT_LASTS / 100
	var home := sim.building_by_id(settler.home)
	if home != null and home.is_boggy_home():
		settler.tainted += B.MARSH_AIR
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
	var sick_beside := sick_at_home(sim, settler)
	if sick_beside > 0:
		var catching := sick_beside * B.CATCH_ODDS
		catching = catching * B.SICK_HUNGRY / 100 if is_hungry else catching
		catching = catching * in_spirits(settler) / 100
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
	odds = odds * in_spirits(settler) / 100
	if sim.rng.randi_range(1, 100000) <= odds:
		fall_sick(sim, settler)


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


static func fall_sick(sim: Colony, settler: Settler) -> void:
	if count_sick(sim) == 0:
		sim.tell({"kind": "sick", "name": settler.name})
	Tasks.give_up(sim, settler)
	Tools.drop(sim, settler)  # For whoever takes their place.
	settler.was_at = settler.site
	settler.site = 0
	settler.sick = sim.rng.randi_range(B.SICK_DAYS.x, B.SICK_DAYS.y)
	Crews.fill_in(sim, sim.building_by_id(settler.was_at), 1)
	sim.revision += 1


## Goes back to where they worked, if nobody has taken their place.
static func get_well(sim: Colony, settler: Settler) -> void:
	settler.sick = 0
	settler.tainted = settler.tainted * B.TAINT_AFTER / 100
	var place := sim.building_by_id(settler.was_at)
	if place != null and Crews.people_short(sim, place) > 0:
		settler.site = place.id
	settler.was_at = 0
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
