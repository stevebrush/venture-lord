extends RefCounted
## When the sturgeon run and the geese come, and how many of them.
##
## They keep to their time of year, but where people choose their own work the days and the numbers are
## different every year. They are settled by the map's seed, so nothing about them has to be saved.
## Anywhere else they are the same each year.

const B := preload("res://scripts/sim/balance.gd")
const Calendar := preload("res://scripts/sim/calendar.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Story := preload("res://scripts/sim/story.gd")

const FIRST_RUN := Vector2i(6, 27)  ## Not before this in the summer of 1607, so that nothing leaps about while the fort is being closed.
const FIRST_LASTS := 30  ## Days, at the least.

enum Size { FEW, USUAL, MANY }


class Season:
	var from := 0  ## The day it begins,
	var until := 0  ## and the day it is over.
	var size := Size.USUAL


	func has(day: int) -> bool:
		return day >= from and day < until


## The sturgeon run of the year that `day` is in.
static func sturgeon(sim: Colony, day: int) -> Season:
	var year: int = Calendar.date(day)["year"]
	var found := Season.new()
	found.from = Calendar.day_of(year, B.RUN_FROM)
	found.until = Calendar.day_of(year, B.RUN_TO) + 1
	if sim.picks_work:
		var dice := _dice(sim, "sturgeon", year)
		found.from += dice.randi_range(-B.RUN_SHIFTS, B.RUN_SHIFTS)
		found.until = found.from + dice.randi_range(B.RUN_DAYS.x, B.RUN_DAYS.y)
		found.size = _size(dice)
		if Story.is_told(sim) and year == B.START_YEAR:
			found.from = maxi(found.from, Calendar.day_of(year, FIRST_RUN))
			found.until = maxi(found.until, found.from + FIRST_LASTS)
	return found


## The geese of the winter that `day` is in, or of the next one.
static func geese(sim: Colony, day: int) -> Season:
	var date := Calendar.date(day)
	var year: int = date["year"] - int(date["month"] < 7)
	var found := Season.new()
	found.from = Calendar.day_of(year, B.FOWL_COME)
	found.until = Calendar.day_of(year + 1, B.FOWL_LEAVE)
	if sim.picks_work:
		var dice := _dice(sim, "geese", year)
		found.from += dice.randi_range(-B.FOWL_SHIFTS, B.FOWL_SHIFTS)
		found.until += dice.randi_range(-B.FOWL_SHIFTS, B.FOWL_SHIFTS)
		found.size = _size(dice)
	return found


static func _dice(sim: Colony, what: String, year: int) -> RandomNumberGenerator:
	var dice := RandomNumberGenerator.new()
	dice.seed = hash([sim.rng.seed, what, year])
	return dice


static func _size(dice: RandomNumberGenerator) -> Size:
	var roll := dice.randi_range(1, 100)
	return Size.FEW if roll <= B.FEW_COME else Size.MANY if roll > 100 - B.MANY_COME else Size.USUAL
