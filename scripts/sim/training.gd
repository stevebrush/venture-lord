extends RefCounted
## Training the men at a bulwark, on trial where people choose their own work. It is added to a bulwark for lumber and food: targets to shoot at.
## It belongs to the bulwark and to nobody: whoever serves there loads faster, shoots straighter and is hit less, for as long as they do.
## It is the only thing that makes one man at a bulwark better than another. It took Saturdays away from the wall, by a rule at the
## desk, until January 2027. At Jamestown it was John Smith who had them drill, on a field by the fort.

const Prices := preload("res://scripts/sim/prices.gd")
const B := preload("res://scripts/sim/balance.gd")
const Building := preload("res://scripts/sim/building.gd")
const Choosing := preload("res://scripts/sim/choosing.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Crews := preload("res://scripts/sim/crews.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Settler := preload("res://scripts/sim/settler.gd")
const W := preload("res://scripts/sim/war_balance.gd")

const PRICE := {"lumber": 5, "food": 10}
const TICKS := 6 * B.TICKS_PER_DAY  ## Work, for one person.


static func may_begin(sim: Colony, bulwark: Building) -> bool:
	return (
		sim.picks_work and bulwark.kind == Defs.BULWARK and bulwark.done and not bulwark.trained and not bulwark.broken
		and not bulwark.dismantling and not bulwark.fitting
	)


static func problem(sim: Colony, bulwark: Building) -> String:
	if bulwark == null or not may_begin(sim, bulwark) or bulwark.training:
		return "Nobody can be trained there."
	return Prices.problem(sim, PRICE)


## Takes the lumber and has people come and do it, or gives it up and takes that back.
static func set_training(sim: Colony, id: int, on: bool) -> String:
	var bulwark := sim.building_by_id(id)
	if not on:
		if bulwark == null or not bulwark.training:
			return "Nobody is doing that there."
		give_up(sim, bulwark)
		return ""
	var why := problem(sim, bulwark)
	if why != "":
		return why
	Prices.take(sim, PRICE)
	bulwark.training = true
	bulwark.making = 0
	bulwark.closed = false
	sim.revision += 1
	Choosing.look_round(sim)
	return ""


static func give_up(sim: Colony, bulwark: Building) -> void:
	if bulwark.training:
		Prices.give_back(sim, PRICE)
		_finish(sim, bulwark)


## A tick of putting up the targets.
static func build(sim: Colony, settler: Settler, bulwark: Building) -> void:
	bulwark.making += settler.build_rate()
	if bulwark.making >= TICKS:
		bulwark.trained = true
		_finish(sim, bulwark)


static func _finish(sim: Colony, bulwark: Building) -> void:
	bulwark.training = false
	bulwark.making = 0
	for settler in sim.settlers:
		if settler.task == Settler.Task.BUILD and settler.to_id == bulwark.id:
			settler.clear_task()
	Crews.release(sim, bulwark)
	Choosing.look_round(sim)
	sim.revision += 1


## Whether someone serves at a bulwark where men are trained, or set out from one.
static func has(sim: Colony, settler: Settler) -> bool:
	if settler.site < 0:
		return sim.parties.any(func(party: RefCounted) -> bool: return party.trained.has(settler.id))
	var site := sim.building_by_id(settler.site)
	return site != null and site.trained and site.job() == Defs.Job.GUARD


## How well someone fights, out of 100. Whoever only picks up a gun when the alarm is raised knows nothing of it.
static func skill_of(sim: Colony, settler: Settler) -> int:
	if settler == null:
		return 0
	if has(sim, settler):
		return 100
	var site := sim.building_by_id(settler.site)
	return W.UNTRAINED if site != null and site.job() == Defs.Job.GUARD else 0
