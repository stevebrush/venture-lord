extends RefCounted
## The engineer, who works out how the finer buildings can be made in this country: what
## stone, clay and lumber there is for them, and who can be taught to do it. He is at one
## at a time. The player says which, or he goes by what troubles the colony. While people
## suffer for want of one, he gets on with it twice as fast.
##
## How many days each takes him is in building_defs.gd, as "study".

const B := preload("res://scripts/sim/balance.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Construction := preload("res://scripts/sim/construction.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Health := preload("res://scripts/sim/health.gd")
const Settler := preload("res://scripts/sim/settler.gd")
const Warnings := preload("res://scripts/sim/warnings.gd")
const Water := preload("res://scripts/sim/water.gd")

## What he turns to, one after the other, when nobody tells him and nothing is wrong.
const ORDER: Array[String] = [Defs.WELL, Defs.WATCH_HOUSE, Defs.SMOKEHOUSE, Defs.CHAPEL, Defs.KITCHEN, Defs.HOUSE]


## Whether this can be built as far as he is concerned.
static func is_known(sim: Colony, kind: String) -> bool:
	return sim.studied.get(kind, 0) >= _days(kind)


## Whether he could be put to this now.
static func can_study(sim: Colony, kind: String) -> bool:
	return Construction.waits_for(sim, kind) == Defs.Unlock.PLANS


## What the colony suffers for want of this, so that he hurries.
static func is_pressing(sim: Colony, kind: String) -> bool:
	match kind:
		Defs.WELL:
			return Water.shore_water(sim) > B.Water.POOR or Health.causes(sim).has(Settler.Cause.WATER)
		Defs.WATCH_HOUSE:
			return sim.thefts > 0
		Defs.CHAPEL:
			return Health.deaths_lately(sim) >= B.STUDY_DEATHS
		Defs.HOUSE:
			return sim.settlers.any(func(each: Settler) -> bool: return each.is_woman) or Health.causes(sim).get(Settler.Cause.CAUGHT, 0) >= B.STUDY_CAUGHT
		Defs.KITCHEN:
			var cold := sim.settlers.filter(func(each: Settler) -> bool: return each.last_meal == Settler.Meal.COLD).size()
			return cold * 4 > sim.settlers.size()
		Defs.SMOKEHOUSE:
			return sim.catch_gone_bad >= B.WARN_ROT
	return false


## How far he has got with it, out of 100.
static func progress(sim: Colony, kind: String) -> int:
	return mini(100, sim.studied.get(kind, 0) * 100 / maxi(1, _days(kind)))


## How many days he needs for it, if things stay as they are.
static func days_left(sim: Colony, kind: String) -> int:
	return ceili((_days(kind) - sim.studied.get(kind, 0)) / float(_pace(sim, kind)))


## The player puts him to something. He keeps what he had worked out of the last thing.
static func study(sim: Colony, kind: String) -> String:
	if not can_study(sim, kind):
		return "The engineer can't work on that now."
	sim.studying = kind
	sim.study_ordered = true
	return ""


static func new_day(sim: Colony) -> void:
	if sim.unlock_all or sim.settlers.is_empty():
		return
	_choose(sim)
	if sim.studying == "":
		return
	var kind := sim.studying
	sim.studied[kind] = mini(_days(kind), sim.studied.get(kind, 0) + _pace(sim, kind))
	if is_known(sim, kind):
		sim.warnings.append({"kind": Warnings.Kind.PLANS, "day": sim.day(), "building": kind})
		sim.studying = ""
		sim.study_ordered = false
		_choose(sim)


## He stays at what he was told to do. Left to himself he goes to whatever is pressing,
## and otherwise finishes what he is at.
static func _choose(sim: Colony) -> void:
	var is_stopped := sim.studying == "" or not can_study(sim, sim.studying)
	if not is_stopped and (sim.study_ordered or is_pressing(sim, sim.studying)):
		return
	sim.study_ordered = false
	var could := ORDER.filter(func(kind: String) -> bool: return can_study(sim, kind))
	for kind: String in could:
		if is_pressing(sim, kind):
			sim.studying = kind
			return
	if is_stopped:
		sim.studying = "" if could.is_empty() else could[0]


static func _pace(sim: Colony, kind: String) -> int:
	return B.STUDY_HURRY if is_pressing(sim, kind) else 1


static func _days(kind: String) -> int:
	return Defs.DEFS[kind].get("study", 0)
