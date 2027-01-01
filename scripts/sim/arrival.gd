extends RefCounted
## The weeks after the first supply lands at Jamestown. Newport came in on 2 January 1608, the
## town burned five days later, his sailors helped to put up a church and a storehouse, and by
## February everyone was digging for gold. Here each of those has a week or more to itself, so
## that it can be answered before the next. The steps are in voyages.gd.

const B := preload("res://scripts/sim/balance.gd")
const Building := preload("res://scripts/sim/building.gd")
const Calendar := preload("res://scripts/sim/calendar.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Construction := preload("res://scripts/sim/construction.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Expedition := preload("res://scripts/sim/expedition.gd")
const Exploring := preload("res://scripts/sim/exploring.gd")
const Fire := preload("res://scripts/sim/fire.gd")
const Lading := preload("res://scripts/sim/lading.gd")
const Ship := preload("res://scripts/sim/ship.gd")
const Step := preload("res://scripts/sim/voyages.gd").Step
const Story := preload("res://scripts/sim/story.gd")
const Warnings := preload("res://scripts/sim/warnings.gd")

const DONE := "done"  ## In place of the kind, once they have helped.


## What Newport's sailors could help to put up. The real ones built a church and a storehouse.
const HELPED: Array[String] = [Defs.STOREHOUSE, Defs.BUNKHOUSE, Defs.CHAPEL]
const HELPED_THERE: Array[String] = [Defs.STOREHOUSE, Defs.BUNKHOUSE, Defs.MEETING_HOUSE]  ## Where people choose their own work.


static func helped(sim: Colony) -> Array[String]:
	return HELPED_THERE if sim.picks_work else HELPED


## The player says what her sailors are to help with, once. They know how a church is framed, so the
## engineer isn't needed for that.
static func set_to_build(sim: Colony, kind: String) -> String:
	if not Lading.is_loading(sim) or not Lading.wants_gold(sim) or not sim.ship.has_reached(Step.REBUILD):
		return "There are no sailors to help."
	if sim.ship.builds != "" or not helped(sim).has(kind):
		return "They won't help with that."
	sim.ship.builds = kind
	if kind == Defs.CHAPEL:
		sim.studied[kind] = int(Defs.DEFS[kind]["study"])
		if sim.studying == kind:
			sim.studying = ""
	sim.revision += 1
	return ""


## The site they are at work on, or null. The colony has to mark it out, and bring the lumber.
static func helped_site(sim: Colony) -> Building:
	if sim.ship.builds == "" or not sim.ship.has_reached(Step.REBUILD) or not Lading.is_loading(sim):
		return null
	for site in sim.buildings:
		if site.kind == sim.ship.builds and not site.done and not site.dismantling:
			return site
	return null


## Where the winter is told as a story, they help with whatever is being built, for as long as they are here.
## After the fire they cut lumber too.
static func _help_rebuild(sim: Colony) -> void:
	if sim.ship.at != Ship.At.HERE or not sim.ship.has_reached(Step.REBUILD) or sim.ship.landings.size() != 1:
		return
	if Story.is_written(sim, Story.Page.FIRE):
		sim.buildings[0].add(B.Good.TIMBER, B.SAILORS_FELL)
		sim.lumber_had += B.SAILORS_FELL
	var left := B.SAILORS_BUILD * B.TICKS_PER_DAY
	for site: Building in sim.buildings.duplicate():
		if left <= 0:
			return
		if site.done or site.dismantling or site.is_ruin() or site.kind in [Defs.PALISADE, Defs.HOMESTEAD] or site.is_field():
			continue
		var does := clampi(site.work_allowed() - site.work, 0, left)
		site.work += does
		left -= does
		if does > 0 and site.work >= int(site.def()["work"]):
			Construction.finish(sim, site)


static func _sailors_build(sim: Colony) -> void:
	if Story.is_told(sim):
		_help_rebuild(sim)
		return
	var site := helped_site(sim)
	if site == null:
		return
	site.work = maxi(site.work, mini(site.work + B.SAILORS_BUILD * B.TICKS_PER_DAY, site.work_allowed()))
	if site.work >= int(site.def()["work"]):
		Construction.finish(sim, site)
		sim.ship.builds = DONE
		sim.tell({"kind": "sailors_built", "building": site.kind}, site)


## Whether these weeks are now.
static func is_on(sim: Colony) -> bool:
	return sim.ship.is_real and sim.ship.landings.size() == 1 and sim.ship.step < Step.PLANTING


static func new_day(sim: Colony) -> void:
	_sailors_build(sim)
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
		Step.REBUILD:
			if Lading.is_loading(sim) and not Story.is_told(sim):
				Warnings.say(sim, Warnings.Kind.REBUILD)
		Step.GOLD:
			if Lading.takes_ore(sim):  # Whoever filled her with lumber in time is spared it.
				Warnings.say(sim, Warnings.Kind.GOLD, Defs.DIGGINGS)
			Story.tell_of_gold(sim)
		Step.SMOKE when Exploring.knows_far_towns(sim):
			sim.tell({"kind": "far_smoke"})
			Warnings.say(sim, Warnings.Kind.SMOKE, "", Expedition.Goal.UP_RIVER)
		Step.PLANTING:
			if not sim.picks_work:  # They have been able to all along there.
				Warnings.say(sim, Warnings.Kind.PLANTING, Defs.FIELD)
