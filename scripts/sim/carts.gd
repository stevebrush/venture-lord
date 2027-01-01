extends RefCounted
## Handcarts, on trial in Survival (`sim.picks_work`). Once a wheelwright has come (see cards.gd) and a carpenter's workshop stands, the people of a lumber camp or a tar kiln can build
## some for lumber. They belong to the camp: whoever works there has one, stays at a tree until there is a cartful, and brings
## it all in at once. They go with the camp when it is taken down, for half the lumber that is in them.
##
## The same workshop, and a joiner, are what it takes to put clapboard on the walls of a bunkhouse there. See clapboard.gd.

const B := preload("res://scripts/sim/balance.gd")
const Building := preload("res://scripts/sim/building.gd")
const Cards := preload("res://scripts/sim/cards.gd")
const Choosing := preload("res://scripts/sim/choosing.gd")
const Claims := preload("res://scripts/sim/claims.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Construction := preload("res://scripts/sim/construction.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Repairs := preload("res://scripts/sim/repairs.gd")
const Settler := preload("res://scripts/sim/settler.gd")
const WorldMap := preload("res://scripts/sim/world_map.gd")

const FOR: Array[String] = [Defs.LUMBER_CAMP, Defs.TAR_KILN]
const COST := 15  ## Loads of lumber, for as many as work at a camp.
const TICKS := 8 * B.TICKS_PER_DAY  ## Work, for one person.
const HOLDS := 5  ## Loads of lumber. A tree gives 9, so they go to it twice. Or stumps.


## Whether there is a workshop, where one can be built at all. At Jamestown a wheelwright or a joiner does without.
static func has_shop(sim: Colony) -> bool:
	return sim.picks_work and (not Repairs.can_break_down(sim) or sim.buildings.any(func(each: Building) -> bool: return each.kind == Defs.WORKSHOP and each.done))


## Whether a camp could have some, and has none yet.
static func may_build(sim: Colony, camp: Building) -> bool:
	return camp.kind in FOR and camp.done and not camp.carted and not camp.fitting and has_shop(sim) and Cards.has(sim, Cards.Card.WHEELWRIGHT)


## Why a camp can't have any now, or "" if it can.
static func problem(sim: Colony, camp: Building) -> String:
	if camp == null or not may_build(sim, camp) or camp.carting:
		return "No carts can be built there."
	return Construction.in_hand_problem(sim, COST)


## Takes the lumber and has the people of a camp build them, or gives it up and takes that back.
static func set_building(sim: Colony, id: int, on: bool) -> String:
	var camp := sim.building_by_id(id)
	if not on:
		if camp == null or not camp.carting:
			return "Nobody is building carts there."
		give_up(sim, camp)
		sim.revision += 1
		return ""
	var why := problem(sim, camp)
	if why != "":
		return why
	Construction.take_lumber(sim, COST)
	camp.carting = true
	camp.closed = false
	camp.making = 0
	sim.revision += 1
	Choosing.look_round(sim)
	return ""


static func give_up(sim: Colony, camp: Building) -> void:
	if camp.carting:
		camp.add(B.Good.TIMBER, COST)
		_finish(sim, camp)


## A tick of building them.
static func build(sim: Colony, settler: Settler, camp: Building) -> void:
	camp.making += settler.build_rate()
	if camp.making >= TICKS:
		camp.carted = true
		_finish(sim, camp)


static func _finish(sim: Colony, camp: Building) -> void:
	camp.carting = false
	camp.making = 0
	for settler in sim.settlers:
		if settler.task == Settler.Task.BUILD and settler.to_id == camp.id:
			settler.clear_task()
	sim.revision += 1


## Whether someone has a cart.
static func has_one(sim: Colony, settler: Settler) -> bool:
	var camp := sim.building_by_id(settler.site) if settler.site > 0 else null
	return camp != null and camp.carted and camp.done


## Cells where a tree of a camp's still stands, with less than a cartful cut. It can lie there until there is more.
static func not_yet_full(sim: Colony, claims: Claims, camp: Building) -> Dictionary[Vector2i, bool]:
	var found: Dictionary[Vector2i, bool] = {}
	if camp.carted and sim.picks_work:
		for key: Vector3i in sim.piles:
			var cell := Vector2i(key.x, key.y)
			if key.z == B.Good.TIMBER and sim.map.trees.has(cell) and sim.piles[key] - claims.piles.get(key, 0) < HOLDS and WorldMap.distance(camp.cell, cell) <= B.CAMP_REACH:
				found[cell] = true
	elif camp.carted:
		for cell in sim.map.marked:
			var key := Vector3i(cell.x, cell.y, B.Good.TIMBER)
			if sim.map.marked[cell] == camp.id and sim.map.trees.has(cell) and sim.piles.get(key, 0) - claims.piles.get(key, 0) < HOLDS:
				found[cell] = true
	return found
