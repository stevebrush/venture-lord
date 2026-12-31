extends RefCounted
## On trial, in Survival (`sim.picks_work`): some ships bring a few single women, who work like anyone. Once there is a
## chapel, one of them marries each Sunday, if she has been here for a month, and the couple can have a homestead. Until
## there is one, a few of the single men grumble about it.

const Calendar := preload("res://scripts/sim/calendar.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Building := preload("res://scripts/sim/building.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Homesteads := preload("res://scripts/sim/homesteads.gd")
const Newcomers := preload("res://scripts/sim/newcomers.gd")
const Settler := preload("res://scripts/sim/settler.gd")
const War := preload("res://scripts/sim/war.gd")

const FIRST_SHIP := 2  ## The first that brings any,
const EVERY := 2  ## and then each so many ships.
const ABOARD := Vector2i(2, 4)
const SETTLES := 30  ## Days here before she marries.
const ONE_IN := 4  ## Of the single men, who grumbles.


## How many come with the next ship to land.
static func aboard(sim: Colony) -> int:
	var number := sim.ship.landings.size() + 1
	if sim.ship.is_real:
		return int(sim.ship.voyage().get("single", 0)) if sim.picks_work else 0
	if not sim.picks_work or number < FIRST_SHIP or (number - FIRST_SHIP) % EVERY != 0:
		return 0
	return sim.rng.randi_range(ABOARD.x, ABOARD.y)


static func is_single(sim: Colony, settler: Settler) -> bool:
	return sim.settler_by_id(settler.spouse) == null


static func single_women(sim: Colony) -> int:
	return sim.once(&"single_women", func() -> int: return _single_women(sim))


static func _single_women(sim: Colony) -> int:
	return sim.settlers.filter(func(each: Settler) -> bool: return each.is_woman and is_single(sim, each)).size()


## Nobody is married under a sail.
static func has_chapel(sim: Colony) -> bool:
	return sim.buildings.any(func(each: Object) -> bool: return each.kind == Defs.CHAPEL and each.done and not each.is_shut())


## Whether someone minds that there is nowhere to be married.
static func grumbles(sim: Colony, settler: Settler) -> bool:
	return settler.id % ONE_IN == 0 and not settler.is_woman and is_single(sim, settler) and not has_chapel(sim) and single_women(sim) > 0


static func new_day(sim: Colony) -> void:
	if not sim.picks_work or Calendar.weekday(sim.day()) != Calendar.SUNDAY or not has_chapel(sim):
		return
	var brides: Array[Settler] = []
	var men: Array[Settler] = []
	for settler in sim.settlers:
		if not is_single(sim, settler) or settler.sick > 0 or settler.site < 0 or settler.refuses or sim.day() - settler.came < SETTLES or Homesteads.is_planter(sim, settler) or War.has_hold_of(sim, settler):
			continue
		if settler.is_woman:
			brides.append(settler)
		else:
			men.append(settler)
	var bride: Settler = null
	var groom: Settler = null
	for woman in brides:
		for man in men:  # Not her own brother.
			if man.name.get_slice(" ", 1) != woman.name.get_slice(" ", 1) and (groom == null or man.morale > groom.morale):
				bride = woman
				groom = man
		if groom != null:
			break
	if groom == null:
		return
	var was := bride.name
	Newcomers.wed(sim, groom, bride)
	sim.wed_on = sim.day()
	var chapel: Building = sim.buildings.filter(func(each: Building) -> bool: return each.kind == Defs.CHAPEL and each.done).front()
	sim.tell({"kind": "wedding", "wife": was, "husband": groom.name}, chapel)
	sim.revision += 1
