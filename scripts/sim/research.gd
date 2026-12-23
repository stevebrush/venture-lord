extends RefCounted
## The engineer, who works out how the finer buildings can be made in this country: what
## stone, clay and lumber there is for them, and who can be taught to do it.
##
## Nobody thinks of a building until the colony suffers for want of it. Then an adviser
## stops the game to suggest it (see BUILDS in warnings.gd), or a ship brings the makings of
## it, as a reward for orders carried out. From then on the player can
## ask the engineer to work it out. He takes one at a time, and does nothing unasked. How
## many days each needs is in building_defs.gd, as "study".

const B := preload("res://scripts/sim/balance.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Construction := preload("res://scripts/sim/construction.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Warnings := preload("res://scripts/sim/warnings.gd")

## All that there is for him to work out.
const KINDS: Array[String] = [Defs.WELL, Defs.WATCH_HOUSE, Defs.SMOKEHOUSE, Defs.CHAPEL, Defs.KITCHEN, Defs.HOUSE]


## The same, in the order that ships bring them.
const REWARDS: Array[String] = [Defs.HOUSE, Defs.KITCHEN, Defs.CHAPEL, Defs.SMOKEHOUSE, Defs.WATCH_HOUSE, Defs.WELL]


## Whether this can be built as far as he is concerned.
static func is_known(sim: Colony, kind: String) -> bool:
	return sim.studied.get(kind, 0) >= _days(kind)


## Whether an adviser has suggested it.
static func is_suggested(sim: Colony, kind: String) -> bool:
	return sim.warnings.any(func(given: Dictionary) -> bool: return given.get("building", "") == kind)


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


static func days_left(sim: Colony, kind: String) -> int:
	return maxi(0, _days(kind) - sim.studied.get(kind, 0))


## The player asks him for something. He keeps what he had worked out of the last thing.
static func study(sim: Colony, kind: String) -> String:
	if not can_study(sim, kind):
		return "The engineer can't work on that now."
	sim.studying = kind
	return ""


## What a ship brings to a governor who has carried out nearly all its orders: something the
## colony hasn't thought of yet, or nothing if there is no more.
static func reward(sim: Colony, missed: int) -> void:
	if missed > B.REWARD_MISSES:
		return
	for kind in REWARDS:
		if Construction.waits_for(sim, kind) == Defs.Unlock.TROUBLE:
			sim.warnings.append({"kind": Warnings.Kind.REWARD, "day": sim.day(), "building": kind})
			return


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
