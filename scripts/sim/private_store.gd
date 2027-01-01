extends RefCounted
## The governor's own store. In September 1607, with half of them dead, the council deposed Edward Maria
## Wingfield. They said that he kept food and drink back for himself while men starved. He said
## that he had kept a little for the sick. Here the player is accused of the same, once, in the
## first autumn at Jamestown, if many have died and spirits are low. A colony that does well never
## hears of it.
##
## Each answer costs something: shared out, there is nothing for the sick; kept for them, people
## resent it; and if the accusers are let in to look, they write home about it. Nobody asks where London doesn't judge.

const B := preload("res://scripts/sim/balance.gd")
const Calendar := preload("res://scripts/sim/calendar.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Standing := preload("res://scripts/sim/standing.gd")
const Morale := preload("res://scripts/sim/morale.gd")
const Warnings := preload("res://scripts/sim/warnings.gd")

enum Answer { NONE, SHARE, KEEP, LOOK }


static func new_day(sim: Colony) -> void:
	if not sim.ship.is_real or not Standing.is_judged(sim) or sim.needs_off or not sim.ship.landings.is_empty() or is_asked(sim):
		return
	if not Calendar.is_in_season(sim.day(), B.STORE_ASKED[0], B.STORE_ASKED[1]):
		return
	if sim.dead.size() >= B.STORE_DEATHS and Morale.average_morale(sim) < B.STORE_SPIRITS:
		Warnings.say(sim, Warnings.Kind.STORE)


static func is_asked(sim: Colony) -> bool:
	return sim.warnings.any(func(given: Dictionary) -> bool: return given["kind"] == Warnings.Kind.STORE)


## The governor answers them, once.
static func answer(sim: Colony, how: Answer) -> String:
	if not is_asked(sim) or sim.store_answer != Answer.NONE:
		return "Nobody is asking."
	if how not in [Answer.SHARE, Answer.KEEP, Answer.LOOK]:
		return "That is no answer."
	sim.store_answer = how
	sim.store_answered = sim.day()
	if how == Answer.SHARE:
		sim.buildings[0].add(B.Good.FOOD, B.STORE_BARRELS)
	sim.revision += 1
	return ""


static func _since(sim: Colony) -> int:
	return sim.day() - sim.store_answered


static func is_cheered(sim: Colony) -> bool:
	return sim.store_answer == Answer.SHARE and _since(sim) < B.STORE_REMEMBERED


static func is_resented(sim: Colony) -> bool:
	return sim.store_answer == Answer.KEEP and _since(sim) < B.STORE_REMEMBERED


## Whether the sick are fed out of it.
static func feeds_the_sick(sim: Colony) -> bool:
	return sim.store_answer in [Answer.KEEP, Answer.LOOK] and _since(sim) < B.STORE_LASTS


## Whether the council has written home of it, and London hasn't said yet what it thinks.
static func is_written_of(sim: Colony) -> bool:
	return sim.store_answer == Answer.LOOK and sim.evaluations.is_empty()
