extends RefCounted
## Jamestown is told in chapters, each a game of its own with one goal. So far there is the first, The First Winter: from 8 June
## 1607 to 10 April 1608, when Newport sailed for home. It is won with enough settlers alive on that day, and lost as soon as
## too few are left: 38 until the first supply comes, and after that as many as it takes to win. Nobody in London judges the governor in one.
##
## After a victory the colony can be played on, with no goal. See "Jamestown in three chapters" in GAME_PLAN.md.

const B := preload("res://scripts/sim/balance.gd")
const Calendar := preload("res://scripts/sim/calendar.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Orders := preload("res://scripts/sim/orders.gd")
const Ship := preload("res://scripts/sim/ship.gd")
const Standing := preload("res://scripts/sim/standing.gd")
const Story := preload("res://scripts/sim/story.gd")

const ENDS := Vector2i(4, 10)  ## The next year.
const WANTED := 100  ## Alive on that day, out of some 174 who will have come. See Orders.ALIVE for how many it takes until then.
const REALLY := 38  ## Of the first, who were alive when Newport came back. Some say 40.

enum Season { SUMMER, AUTUMN, WINTER, SPRING }
## The day each begins, in the order they come in the chapter. The first is the day it opens.
const SEASONS: Dictionary[Season, Vector2i] = {
	Season.SUMMER: Story.BEGINS, Season.AUTUMN: Vector2i(9, 1), Season.WINTER: Vector2i(12, 1), Season.SPRING: Vector2i(3, 1),
}


static func last_day() -> int:
	return Calendar.day_of(B.START_YEAR + 1, ENDS)


static func begins_on(season: Season) -> int:
	return Calendar.day_of(B.START_YEAR + int(season == Season.SPRING), SEASONS[season])


## Whether there is a goal still to reach.
static func is_on(sim: Colony) -> bool:
	return Story.is_told(sim) and sim.ending == Standing.Ending.PLAYING and sim.day() <= last_day()


static func season(sim: Colony) -> Season:
	var now := Season.SUMMER
	for each in SEASONS:
		if sim.day() >= begins_on(each):
			now = each
	return now


## Whether one begins on this very day, and it isn't the first, so that the game keeps a copy to come back to.
static func is_turning(sim: Colony) -> bool:
	return is_on(sim) and season(sim) != Season.SUMMER and sim.day() == begins_on(season(sim))


## The fewest who have to be alive now. Nobody comes but by ship, so it is lost as soon as there are fewer.
static func wanted(sim: Colony) -> int:
	return Orders.ALIVE if sim.ship.landings.is_empty() else WANTED


static func new_day(sim: Colony) -> void:
	if not is_on(sim):
		return
	if sim.settlers.size() < wanted(sim):
		finish(sim, false)
	elif sim.day() == last_day():
		finish(sim, true)


## Newport sails on that very day, and both his ship and the fort fire a salute.
static func _see_him_off(sim: Colony) -> void:
	if sim.ship.at == Ship.At.HERE:
		sim.ship.sails_by = mini(sim.ship.sails_by, sim.day())
		sim.ship.ticks_left = 1
	sim.saluted_on = sim.day()


static func finish(sim: Colony, is_won: bool) -> void:
	sim.ending = Standing.Ending.WON if is_won else Standing.Ending.LOST
	if is_won:
		_see_him_off(sim)
	sim.revision += 1


## How many died of each thing, the commonest first, as [what, how many]. What is a Health.Group for those who were sick, if it
## is known what made them so, and else what Health.die() was told.
static func died_of(sim: Colony) -> Array[Array]:
	var counts := {}
	for each in sim.dead:
		var what: Variant = int(each["group"]) if int(each.get("group", -1)) >= 0 else each["of"]
		counts[what] = int(counts.get(what, 0)) + 1
	var found: Array[Array] = []
	for what: Variant in counts:
		found.append([what, counts[what]])
	found.sort_custom(func(a: Array, b: Array) -> bool: return a[1] > b[1] or a[1] == b[1] and str(a[0]) < str(b[0]))
	return found
