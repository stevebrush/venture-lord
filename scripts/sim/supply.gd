extends RefCounted
## Ships coming in from England, and what they land.

const B := preload("res://scripts/sim/balance.gd")
const Boats := preload("res://scripts/sim/boats.gd")
const Calendar := preload("res://scripts/sim/calendar.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Households := preload("res://scripts/sim/households.gd")
const Newcomers := preload("res://scripts/sim/newcomers.gd")
const Orders := preload("res://scripts/sim/orders.gd")
const Research := preload("res://scripts/sim/research.gd")
const Ship := preload("res://scripts/sim/ship.gd")
const Rats := preload("res://scripts/sim/rats.gd")
const Standing := preload("res://scripts/sim/standing.gd")


## Ships come in, lie at the landing place for a while and sail for home.
static func update_ship(sim: Colony) -> void:
	if sim.ship.at == Ship.At.SEA:
		if sim.tick_count % B.TICKS_PER_DAY == 0 and Calendar.date(sim.day())["day"] == 1:
			var soon := sim.ship.expected(sim.day())
			if soon.x - sim.day() < B.SHIP_NEWS and sim.ship.due > sim.day():
				sim.tell({"kind": "ship_due", "from": soon.x, "to": soon.y})
		# With nobody left to find, it doesn't matter when.
		if sim.day() >= sim.ship.due and not sim.is_lost():
			sim.ship.at = Ship.At.SIGHTED
			sim.ship.ticks_left = B.TICKS_PER_DAY
			sim.tell({"kind": "sail"})
		return
	sim.ship.ticks_left -= 1
	if sim.ship.ticks_left > 0:
		return
	match sim.ship.at:
		Ship.At.SIGHTED:
			sim.ship.at = Ship.At.HERE
			sim.ship.ticks_left = B.SHIP_STAYS * B.TICKS_PER_DAY
			_unload(sim)
		Ship.At.HERE:
			sim.ship.at = Ship.At.LEAVING
			sim.ship.ticks_left = B.TICKS_PER_DAY
			sim.tell({"kind": "ship_left"})
		Ship.At.LEAVING:
			if sim.ship.landings.is_empty():  # The one that brought them. The next is planned.
				sim.ship.at = Ship.At.SEA
			else:
				sim.ship.plan(sim.rng.seed, sim.day())


## The lumber London asked for goes aboard, from the landing place first.
static func _take_freight(sim: Colony) -> void:
	var left := B.ORDER_FREIGHT
	for store in sim.buildings:
		var taken := mini(left, store.amount(B.Good.TIMBER)) if store.keeps(B.Good.TIMBER) else 0
		store.add(B.Good.TIMBER, -taken)
		left -= taken


## What the next ship will bring, if this many of its orders have been carried out.
static func cargo_for(met: int) -> Dictionary:
	var cargo := {}
	for what: String in B.CARGO:
		cargo[what] = B.CARGO[what][clampi(met, 0, B.CARGO[what].size() - 1)]
	return cargo


## Puts everything ashore at the landing place, and judges how things stand. Its cargo was
## decided by how the last ship found them, and what London has thought since.
static func _unload(sim: Colony) -> void:
	var met: Array[int] = []
	var missed: Array[int] = []
	for order in Orders.current(sim):
		(met if Orders.is_met(sim, order) else missed).append(order)
	var cargo: Dictionary = B.FIRST_CARGO
	if not sim.ship.landings.is_empty():
		cargo = cargo_for(int(sim.ship.landings.back()["met"].size()) + Standing.cargo_change(sim))
	var food: int = cargo["food"] * sim.ship.food_sent / 100
	Standing.judge(sim)
	if met.has(Orders.Order.FREIGHT):
		_take_freight(sim)
	sim.buildings[0].add(B.Good.FOOD, food)
	sim.buildings[0].add(B.Good.AXE, cargo["axes"])
	sim.buildings[0].add(B.Good.HOOKS, cargo["hooks"])
	sim.buildings[0].add(B.Good.MUSKET, cargo["muskets"])
	sim.copper += int(cargo["copper"])
	var wives := 0
	if sim.ship.landings.size() + 1 >= B.FAMILIES_FROM:
		wives = ceili(cargo["people"] / float(B.WIVES_SENT))
	var is_first := wives > 0 and not Households.have_come(sim)
	Newcomers.bring_settlers(sim, cargo["people"], wives)
	if is_first:
		sim.tell({"kind": "families"})
	Boats.replace(sim)
	Rats.come_ashore(sim)
	sim.ship.landings.append({
		"day": sim.day(), "met": met, "missed": missed, "food": food, "axes": cargo["axes"],
		"hooks": cargo["hooks"], "muskets": cargo["muskets"],
		"copper": cargo["copper"], "people": cargo["people"], "wives": wives,
	})
	Research.reward(sim, missed.size())
	sim.revision += 1
