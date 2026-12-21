extends RefCounted
## Sickness and death.

const B := preload("res://scripts/sim/balance.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Crews := preload("res://scripts/sim/crews.gd")
const Settler := preload("res://scripts/sim/settler.gd")
const Tasks := preload("res://scripts/sim/tasks.gd")
const Tools := preload("res://scripts/sim/tools.gd")


static func count_sick(sim: Colony) -> int:
	var count := 0
	for settler in sim.settlers:
		count += int(settler.sick > 0)
	return count


static func die(sim: Colony, settler: Settler, cause: String) -> void:
	Tasks.give_up(sim, settler)  # Puts down whatever they had.
	Tools.drop(sim, settler)
	sim.settlers.erase(settler)
	sim.dead.append({"name": settler.name, "day": sim.day(), "of": cause})
	sim.tell({"kind": "death", "name": settler.name, "of": cause})
	mourn(sim, settler)


## One day of getting sick, or over it. Bad water does it, after a while, and being
## hungry or without a home makes it likelier and deadlier.
static func update_health(sim: Colony, settler: Settler) -> void:
	settler.tainted = settler.tainted * B.TAINT_LASTS / 100
	var home := sim.building_by_id(settler.home)
	if home != null and home.is_boggy_home():
		settler.tainted += B.MARSH_AIR
	var is_hungry := settler.hunger_state() != Settler.Hunger.FED
	if settler.sick > 0:
		settler.sick -= 1
		if settler.sick > 0:
			return
		var danger := B.SICK_DIES + (B.SICK_DIES_OUTSIDE if settler.home == 0 else 0)
		danger += B.SICK_DIES_HUNGRY if is_hungry else 0
		if sim.rng.randi_range(1, 100) <= danger:
			die(sim, settler, "sickness")
		else:
			get_well(sim, settler)
		return
	if settler.site < 0 or settler.tainted <= B.SICKENS_AT:
		return
	var odds := (settler.tainted - B.SICKENS_AT) * B.SICK_ODDS
	odds = odds * B.SICK_OUTSIDE / 100 if settler.home == 0 else odds
	odds = odds * B.SICK_HUNGRY / 100 if is_hungry else odds
	if sim.rng.randi_range(1, 100000) <= odds:
		fall_sick(sim, settler)


static func fall_sick(sim: Colony, settler: Settler) -> void:
	if count_sick(sim) == 0:
		sim.tell({"kind": "sick", "name": settler.name})
	Tasks.give_up(sim, settler)
	Tools.drop(sim, settler)  # For whoever takes their place.
	settler.was_at = settler.site
	settler.site = 0
	settler.sick = sim.rng.randi_range(B.SICK_DAYS.x, B.SICK_DAYS.y)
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
	var everyone := sim.settlers.duplicate()
	for party in sim.parties:
		everyone.append_array(party.members)
	for settler: Settler in everyone:
		if settler.friends.has(lost.id):
			settler.mourns = lost.name
			settler.grief = B.GRIEVES_FOR
