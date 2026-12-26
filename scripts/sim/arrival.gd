extends RefCounted
## The weeks after the first supply lands at Jamestown. Newport came in on 2 January 1608, the
## town burned five days later, his sailors helped to put up a church and a storehouse, and by
## February everyone was digging for gold. Here each of those has a week or more to itself, so
## that it can be answered before the next. The steps are in voyages.gd.

const B := preload("res://scripts/sim/balance.gd")
const Calendar := preload("res://scripts/sim/calendar.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Fire := preload("res://scripts/sim/fire.gd")
const Lading := preload("res://scripts/sim/lading.gd")
const Step := preload("res://scripts/sim/voyages.gd").Step
const Warnings := preload("res://scripts/sim/warnings.gd")


## Whether these weeks are now.
static func is_on(sim: Colony) -> bool:
	return sim.ship.is_real and sim.ship.landings.size() == 1 and sim.ship.step < Step.PLANTING


static func new_day(sim: Colony) -> void:
	if is_on(sim) and _is_time(sim, (sim.ship.step + 1) as Step):
		go_on(sim)


static func _is_time(sim: Colony, step: Step) -> bool:
	var since := sim.day() - int(sim.ship.landings[0]["day"])
	if Fire.is_burning(sim):
		return false
	match step:
		Step.REBUILD:
			return sim.fires > 0 or since >= B.REBUILD_BY
		Step.GOLD:
			return since >= B.GOLD_FROM
		Step.SMOKE:
			return since >= B.SMOKE_FROM
		Step.PLANTING:
			var month: int = Calendar.date(sim.day())["month"]
			return sim.day() - sim.ship.stepped >= B.STEP_LASTS and month >= B.CLEARING_FROM and month < 12
	return false


## The next of them comes, and somebody says so.
static func go_on(sim: Colony) -> void:
	sim.ship.step = (sim.ship.step + 1) as Step
	sim.ship.stepped = sim.day()
	sim.revision += 1
	match sim.ship.step:
		Step.GOLD:
			if Lading.takes_ore(sim):  # Whoever filled her with lumber in time is spared it.
				Warnings.say(sim, Warnings.Kind.GOLD, Defs.DIGGINGS)
		Step.SMOKE:
			sim.tell({"kind": "far_smoke"})
			Warnings.say(sim, Warnings.Kind.SMOKE)
		Step.PLANTING:
			Warnings.say(sim, Warnings.Kind.PLANTING)
