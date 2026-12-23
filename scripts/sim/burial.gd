extends RefCounted
## The dead, and burying them.
##
## Whoever dies at the colony lies where they fell. Until they are buried they spread
## sickness to those nearby, grieve everyone who can see them and make food nearby go
## off. A graveyard, which can be built once someone has died, has a crew who carry
## the dead to it and dig their graves, and who come to no harm by it. Those who die out exploring are buried where
## they fell by the rest of the party.

const B := preload("res://scripts/sim/balance.gd")
const Body := preload("res://scripts/sim/body.gd")
const Building := preload("res://scripts/sim/building.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Settler := preload("res://scripts/sim/settler.gd")
const WorldMap := preload("res://scripts/sim/world_map.gd")


## Leaves someone who has just died where they fell, unless they were away.
static func lay_out(sim: Colony, settler: Settler) -> void:
	if settler.site < 0:
		return
	var body := Body.new()
	body.id = sim.next_body_id
	sim.next_body_id += 1
	body.name = settler.name
	body.cell = settler.cell()
	body.died = sim.day()
	sim.bodies.append(body)
	sim.revision += 1


## Where a body is now: on someone's shoulder, or on the ground.
static func where(sim: Colony, body: Body) -> Vector2i:
	var carrier := _carrier(sim, body)
	if carrier != null and carrier.carrying == B.Good.BODY:
		return carrier.cell()
	return body.cell


## Whoever has claimed a body and is still about it, or null.
static func _carrier(sim: Colony, body: Body) -> Settler:
	if body.carrier == Body.NOBODY:
		return null
	var settler := sim.settler_by_id(body.carrier)
	if settler == null or settler.task != Settler.Task.BURY:
		return null
	return settler


## Bodies lying on the ground, not being carried, within so many tiles of somewhere.
static func lying_near(sim: Colony, cell: Vector2i, reach: float) -> int:
	var count := 0
	for body in sim.bodies:
		var carrier := _carrier(sim, body)
		if (carrier == null or carrier.carrying != B.Good.BODY) and WorldMap.distance(body.cell, cell) <= reach:
			count += 1
	return count


## Whether someone tends a graveyard. They wear a cloth over their faces, and the dead
## do them no harm.
static func tends_graves(sim: Colony, settler: Settler) -> bool:
	var site := sim.building_by_id(settler.site)
	return site != null and site.kind == Defs.GRAVEYARD


static func unburied(sim: Colony) -> int:
	return sim.bodies.size()


## Room for more graves.
static func has_room(graveyard: Building) -> bool:
	return graveyard.graves < B.GRAVES_IN_YARD


## Someone at a graveyard goes for the closest body nobody else is fetching.
static func find_work(sim: Colony, settler: Settler, site: Building) -> bool:
	if not site.done or not has_room(site):
		return false
	var best: Body = null
	for body in sim.bodies:
		if _carrier(sim, body) != null or not sim.map.reachable(settler.cell(), body.cell):
			continue
		if best == null or WorldMap.distance(body.cell, settler.cell()) < WorldMap.distance(best.cell, settler.cell()):
			best = body
	if best == null:
		return false
	best.carrier = settler.id
	settler.task = Settler.Task.BURY
	settler.to_id = site.id
	settler.path = sim.map.find_path(settler.cell(), best.cell)
	return true


## One tick of it, once they are where they were going: they pick the body up and set
## off for the graveyard, or once they are there, dig.
static func bury(sim: Colony, settler: Settler) -> void:
	var site := sim.building_by_id(settler.to_id)
	var body := _carried_by(sim, settler)
	if site == null or body == null:
		put_down(sim, settler)
		settler.clear_task()
		return
	if settler.carrying != B.Good.BODY:
		settler.carrying = B.Good.BODY
		settler.path = sim.map.find_path(settler.cell(), _grave_for(site))
		sim.revision += 1
		return
	site.making += 1
	if site.making < B.DIG_TICKS:
		return
	site.making = 0
	site.graves += 1
	sim.bodies.erase(body)
	sim.buried += 1
	settler.carrying = B.Good.NONE
	settler.clear_task()
	sim.revision += 1


static func _carried_by(sim: Colony, settler: Settler) -> Body:
	for body in sim.bodies:
		if body.carrier == settler.id:
			return body
	return null


## The spot in a graveyard where the next grave goes.
static func _grave_for(graveyard: Building) -> Vector2i:
	var size := Defs.size_of(graveyard.kind)
	var next := graveyard.graves % (size.x * size.y)
	var from_middle := Vector2(next % size.x, next / size.x) - Vector2(size - Vector2i.ONE) / 2.0
	return Vector2i((graveyard.middle() + graveyard.turned_round(from_middle)).round())


## Lays down whatever body someone has, where they stand, and lets go of any they
## were going for.
static func put_down(sim: Colony, settler: Settler) -> void:
	var body := _carried_by(sim, settler)
	if body == null:
		return
	if settler.carrying == B.Good.BODY:
		body.cell = settler.cell()
		settler.carrying = B.Good.NONE
		sim.revision += 1
	body.carrier = Body.NOBODY


## Once a day: any body left on the shoulder of someone who was told to do something
## else is put down.
static func tidy(sim: Colony) -> void:
	for body in sim.bodies:
		if body.carrier == Body.NOBODY:
			continue
		var settler := sim.settler_by_id(body.carrier)
		if settler == null:
			body.carrier = Body.NOBODY
		elif settler.task != Settler.Task.BURY:
			put_down(sim, settler)
