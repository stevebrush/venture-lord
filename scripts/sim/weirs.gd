extends RefCounted
## Fish weirs, on trial where people choose their own work. Once the neighbors have taught the colony how (Gifts.Gift.WEIRS), one can be
## added to any seine landing for lumber: fences of reeds in the water, which the fish swim into and can't leave. Two people then
## catch what six did with a net. It stays with the landing, and is lost with it.

const B := preload("res://scripts/sim/balance.gd")
const Building := preload("res://scripts/sim/building.gd")
const Choosing := preload("res://scripts/sim/choosing.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Construction := preload("res://scripts/sim/construction.gd")
const Crews := preload("res://scripts/sim/crews.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Gifts := preload("res://scripts/sim/gifts.gd")
const Settler := preload("res://scripts/sim/settler.gd")

const COST := 10  ## Loads of lumber, for stakes.
const TICKS := 8 * B.TICKS_PER_DAY  ## Work, for one person.


static func may_build(sim: Colony, dock: Building) -> bool:
	return (
		sim.picks_work and dock.kind == Defs.FISHING_STAGE and dock.done and not dock.has_weir and not dock.broken and not dock.dismantling
		and not dock.fitting and Gifts.knows(sim, Gifts.Gift.WEIRS)
	)


## Why one can't have a weir now, or "" if it can.
static func problem(sim: Colony, dock: Building) -> String:
	if dock == null or not may_build(sim, dock) or dock.staking:
		return "No weir can be built there."
	return Construction.in_hand_problem(sim, COST)


## Takes the lumber and has people come and build it, or gives it up and takes that back.
static func set_building(sim: Colony, id: int, on: bool) -> String:
	var dock := sim.building_by_id(id)
	if not on:
		if dock == null or not dock.staking:
			return "Nobody is building a weir there."
		give_up(sim, dock)
		return ""
	var why := problem(sim, dock)
	if why != "":
		return why
	Construction.take_lumber(sim, COST)
	dock.staking = true
	dock.closed = false
	dock.spent = false  # It can be built in winter too.
	dock.making = 0
	sim.revision += 1
	Choosing.look_round(sim)
	return ""


static func give_up(sim: Colony, dock: Building) -> void:
	if dock.staking:
		sim.buildings[0].add(B.Good.TIMBER, COST)  # Back at the landing place.
		_finish(sim, dock)


## A tick of building it.
static func build(sim: Colony, settler: Settler, dock: Building) -> void:
	dock.making += settler.build_rate()
	if dock.making >= TICKS:
		dock.has_weir = true
		dock.places = 0
		_finish(sim, dock)


static func _finish(sim: Colony, dock: Building) -> void:
	dock.staking = false
	dock.making = 0
	for settler in sim.settlers:
		if settler.task == Settler.Task.BUILD and settler.to_id == dock.id:
			settler.clear_task()
	Crews.release(sim, dock)
	sim.revision += 1
