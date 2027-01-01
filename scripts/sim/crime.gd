extends RefCounted
## On trial, in Survival (`sim.picks_work`): why anyone steals in a town that has enough to eat, and what the rest think of it.
## How a theft goes, and what a watch house does about it, is in discipline.gd.
##
## Now and then somebody takes a barrel only because nobody is looking, sooner the more people there are. Those with no work,
## and those who have been drinking, do it more often. The broken barrel lies where it was eaten until the watch clears it
## away, and whoever walks past it minds for some days, the more the more of them there are. Others smash something instead, for no
## good reason at all. Each time that somebody gets away with it, the whole town is shaken for some days.

const B := preload("res://scripts/sim/balance.gd")
const Building := preload("res://scripts/sim/building.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Discipline := preload("res://scripts/sim/discipline.gd")
const Food := preload("res://scripts/sim/food.gd")
const Repairs := preload("res://scripts/sim/repairs.gd")
const Homesteads := preload("res://scripts/sim/homesteads.gd")
const PublicHouse := preload("res://scripts/sim/public_house.gd")
const Settler := preload("res://scripts/sim/settler.gd")
const WorldMap := preload("res://scripts/sim/world_map.gd")

## Why somebody did it, the plainest reason first.
enum Why { NEED, DRINK, IDLE, CHANCE }

const FROM := 30  ## The first day that anyone thinks of it.
const FROM_AT_JAMESTOWN := 60  ## The same there, for the hungry too: three weeks after Newport has sailed.
const CHANCE := 10  ## In 10,000 each day, for someone in good heart with work to do, and up to twice that in despair.
const IDLE := 2  ## Times as often, after B.IDLE_FED days with no work,
const DRUNK := 2  ## and the day after a night at a public house that the watch hasn't been to lately.
const VANDALS := 40  ## In a hundred who aren't in need, and who break something and steal nothing,
const BREAKS := 200  ## which takes this much off its reliability, out of 1000.
const WALKS := 25.0  ## Cells that a thief would go to a store.
const APART := 5  ## Days from one time to the next, at the least, so that a town in low spirits isn't robbed every day.
const LIES := 7  ## Days that a broken barrel does, if nobody clears it away.
const SEEN_WITHIN := 3.0  ## Cells from one, for whoever walks past,
const MINDED_FOR := 3  ## and the days that they mind it.
const SHAKEN_FOR := 2  ## The same for the whole town, each time that somebody gets away with it.
const COUNTS := 2  ## Barrels, past which it is no worse.


## The chance, in 10,000, that someone who wants for nothing sets out to steal today.
static func odds(sim: Colony, settler: Settler) -> int:
	if not sim.picks_work or sim.day() < FROM or Homesteads.is_planter(sim, settler) or _is_watchman(sim, settler):
		return 0
	var chance := CHANCE * (200 - settler.morale) / 100
	if is_drunk(sim, settler):
		chance *= DRUNK
	if _is_idle(settler):
		chance *= IDLE
	return chance


static func _is_watchman(sim: Colony, settler: Settler) -> bool:
	var site := sim.building_by_id(settler.site)
	return site != null and site.kind == Defs.WATCH_HOUSE


## Whether someone had ale in the last day where no watch could see them home.
static func is_drunk(sim: Colony, settler: Settler) -> bool:
	if settler.ale_until < sim.day() + PublicHouse.DOES_GOOD - 1:
		return false
	return sim.buildings.any(func(house: Building) -> bool: return PublicHouse.is_one(house) and house.done and not Discipline.is_watched(sim, house))


static func _is_idle(settler: Settler) -> bool:
	return settler.idle_days >= B.IDLE_FED


static func why(sim: Colony, settler: Settler) -> Why:
	if settler.morale < B.STEALS_BELOW or settler.hunger_state() != Settler.Hunger.FED:
		return Why.NEED
	if is_drunk(sim, settler):
		return Why.DRINK
	return Why.IDLE if _is_idle(settler) else Why.CHANCE


## Whoever walks past a broken barrel knows what it means.
static func notice(sim: Colony, settler: Settler) -> void:
	for wreck in sim.wrecks:
		if WorldMap.distance(settler.cell(), Vector2i(wreck.x, wreck.y)) <= SEEN_WITHIN:
			settler.robbed_until = sim.day() + MINDED_FOR
			return


## How many times over someone minds it now, or 0.
static func weighs(sim: Colony, settler: Settler) -> int:
	return clampi(sim.wrecks.size(), 1, COUNTS) if sim.day() < settler.robbed_until else 0


## Somebody has got away with it, and by evening the whole town knows.
static func shake(sim: Colony) -> void:
	for settler in sim.settlers:
		settler.robbed_until = maxi(settler.robbed_until, sim.day() + SHAKEN_FOR)


## What somebody would smash, or null: the closest building of the town's that isn't broken already, sooner one that no watch has been to.
static func to_smash(sim: Colony, settler: Settler) -> Building:
	if not Repairs.breaks_down(sim):  # Nobody could put it right.
		return null
	var best: Building = null
	var best_score := INF
	for building in sim.buildings:
		if not Repairs.wears(building) or building.broken or building.renewing or building.kind == Defs.PALISADE:
			continue
		var score := WorldMap.distance(settler.cell(), building.cell)
		if score > WALKS:
			continue
		score += 1000.0 if Discipline.is_watched(sim, building) else 0.0
		if score < best_score and sim.map.reachable(settler.cell(), Food.seat(sim, settler, building.id)):
			best = building
			best_score = score
	return best


static func smash(sim: Colony, building: Building) -> void:
	building.wear = mini(Repairs.FULL, building.wear + BREAKS)
	sim.thefts += 1
	sim.stolen_on = sim.day()
	shake(sim)
	sim.tell({"kind": "vandals", "name": building.title()}, building)
	sim.revision += 1


## The closest broken barrel for the watch to clear away that none of them is going to yet, or NOWHERE.
static func to_clear(sim: Colony, settler: Settler) -> Vector2i:
	var best := Colony.NOWHERE
	for wreck in sim.wrecks:
		var cell := Vector2i(wreck.x, wreck.y)
		if not sim.picks_work or not sim.map.reachable(settler.cell(), cell):
			continue
		if sim.settlers.any(func(each: Settler) -> bool: return each != settler and each.task == Settler.Task.PATROL and each.target == cell):
			continue
		if best == Colony.NOWHERE or WorldMap.distance(settler.cell(), cell) < WorldMap.distance(settler.cell(), best):
			best = cell
	return best


static func clear(sim: Colony, cell: Vector2i) -> void:
	var left := sim.wrecks.filter(func(wreck: Vector3i) -> bool: return Vector2i(wreck.x, wreck.y) != cell)
	if left.size() < sim.wrecks.size():
		sim.wrecks.assign(left)
		sim.revision += 1
