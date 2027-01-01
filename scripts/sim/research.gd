extends RefCounted
## The engineer, who works out how the finer buildings can be made in this country: what
## stone, clay and lumber there is for them, and who can be taught to do it.
##
## Two things bring a building up. The colony suffers for want of it, and an adviser stops
## the game to suggest it (see BUILDS in warnings.gd). Or London orders something that takes
## it, and the same ship brings the means (see TAKES in orders.gd). From then on the player can
## ask the engineer to work it out. He takes one at a time, and does nothing unasked. How
## many days each needs is in building_defs.gd, as "study".
##
## Where people choose their own work there is no engineer: see cards.gd.

const B := preload("res://scripts/sim/balance.gd")
const Cards := preload("res://scripts/sim/cards.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const BuildTree := preload("res://scripts/sim/build_tree.gd")
const Construction := preload("res://scripts/sim/construction.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Orders := preload("res://scripts/sim/orders.gd")
const Warnings := preload("res://scripts/sim/warnings.gd")

## All that there is for him to work out.
const KINDS: Array[String] = [Defs.WELL, Defs.WATCH_HOUSE, Defs.SMOKEHOUSE, Defs.CHAPEL, Defs.KITCHEN, Defs.HOUSE, Defs.COOPERAGE]
## Those that take no engineer at Jamestown. A guard stood there from the start, and the
## neighbors smoked their fish over racks for anyone to see.
const UNAIDED: Array[String] = [Defs.WATCH_HOUSE, Defs.SMOKEHOUSE]


## Whether this can be built as far as he is concerned.
static func is_known(sim: Colony, kind: String) -> bool:
	if sim.picks_work:  # There is no engineer. See cards.gd.
		return BuildTree.waits_for(sim, kind) == Defs.Unlock.NONE
	return sim.studied.get(kind, 0) >= _days(kind)


## Whether he has worked on anything yet.
static func has_begun(sim: Colony) -> bool:
	return sim.studied.keys().any(func(kind: String) -> bool: return not sim.ship.is_real or not UNAIDED.has(kind))


## Whether an adviser has suggested it, or London has asked for it.
static func is_suggested(sim: Colony, kind: String) -> bool:
	return Orders.asked_for(sim).has(kind) or sim.warnings.any(func(given: Dictionary) -> bool: return given.get("building", "") == kind)


## Whether he could be asked to work this out now.
static func can_study(sim: Colony, kind: String) -> bool:
	return Construction.waits_for(sim, kind) == Defs.Unlock.PLANS


## Whether the player has heard of this, so that people can speak of it.
static func is_heard_of(sim: Colony, kind: String) -> bool:
	return Construction.waits_for(sim, kind) in [Defs.Unlock.NONE, Defs.Unlock.PLANS]


## Whether he has nothing to do, though there is something to ask him for.
static func is_idle(sim: Colony) -> bool:
	return sim.studying == "" and KINDS.any(func(kind: String) -> bool: return can_study(sim, kind))


## How far he has got with it, out of 100.
static func progress(sim: Colony, kind: String) -> int:
	return mini(100, sim.studied.get(kind, 0) * 100 / maxi(1, _days(kind)))


## The same from 0 to 1, with how much of today is gone, so that it can be seen to move.
static func share_done(sim: Colony, kind: String) -> float:
	var today := float(sim.tick_count % B.TICKS_PER_DAY) / B.TICKS_PER_DAY if sim.studying == kind else 0.0
	return minf(1.0, (sim.studied.get(kind, 0) + today) / maxi(1, _days(kind)))


static func days_left(sim: Colony, kind: String) -> int:
	return maxi(0, _days(kind) - sim.studied.get(kind, 0))


## The player asks him for something. He keeps what he had worked out of the last thing.
static func study(sim: Colony, kind: String) -> String:
	if not can_study(sim, kind):
		return "The engineer can't work on that now."
	sim.studying = kind
	return ""


static func new_day(sim: Colony) -> void:
	if sim.studying == "" or sim.settlers.is_empty():
		return
	var kind := sim.studying
	sim.studied[kind] = sim.studied.get(kind, 0) + 1
	if is_known(sim, kind):
		sim.warnings.append({"kind": Warnings.Kind.PLANS, "day": sim.day(), "building": kind})
		sim.studying = ""


static func _days(kind: String) -> int:
	return Defs.DEFS[kind].get("study", 0)
