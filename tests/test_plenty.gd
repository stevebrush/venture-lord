extends "res://tests/test_case.gd"
## The sturgeon and the geese, which come at other times and in other numbers each year where people choose their own work.

const B := preload("res://scripts/sim/balance.gd")
const Calendar := preload("res://scripts/sim/calendar.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Fishing := preload("res://scripts/sim/fishing.gd")
const Hunting := preload("res://scripts/sim/hunting.gd")
const Place := preload("res://scripts/sim/place.gd")
const Plenty := preload("res://scripts/sim/plenty.gd")


func _colony(picks_work: bool) -> Colony:
	var place := Place.survival(7)
	place.picks_work = picks_work
	var sim := Colony.new()
	sim.setup(7, place)
	return sim


func test_day_of() -> void:
	for day in range(0, 1500, 13):
		var date := Calendar.date(day)
		check_eq(Calendar.day_of(date["year"], Vector2i(date["month"], date["day"])), day, "day %d" % day)


## The same as ever where people don't choose their own work.
func test_fixed() -> void:
	var sim := _colony(false)
	for day in 1000:
		sim.tick_count = day * B.TICKS_PER_DAY
		check_eq(Fishing.season(sim) == Fishing.Season.RUN, Calendar.is_between(day, B.RUN_FROM, B.RUN_TO), "sturgeon on day %d" % day)
		check_eq(Hunting.is_fowl_season(sim), Calendar.is_in_season(day, B.FOWL_COME, B.FOWL_LEAVE), "geese on day %d" % day)


func test_varies() -> void:
	var sim := _colony(true)
	var starts: Dictionary[int, bool] = {}
	var sizes: Dictionary[int, bool] = {}
	for year in 40:
		var day := Calendar.day_of(1608 + year, Vector2i(7, 20))
		var run := Plenty.sturgeon(sim, day)
		var usual := Calendar.day_of(1608 + year, B.RUN_FROM)
		check(absi(run.from - usual) <= B.RUN_SHIFTS and run.until - run.from >= B.RUN_DAYS.x and run.until - run.from <= B.RUN_DAYS.y, "the run of %d" % (1608 + year))
		check_eq(Plenty.sturgeon(sim, day - 100).from, run.from, "the same all year")
		var geese := Plenty.geese(sim, day)
		check_eq(Plenty.geese(sim, day + 200).from, geese.from, "the same after the New Year")
		check(geese.from > day and geese.until > geese.from + 60, "the geese of %d" % (1608 + year))
		starts[run.from - usual] = true
		sizes[run.size] = true
	check(starts.size() > 10 and sizes.size() == 3, "%d starts and %d sizes" % [starts.size(), sizes.size()])
	var run := Plenty.sturgeon(sim, 0)
	sim.tick_count = run.from * B.TICKS_PER_DAY
	var catching := Fishing.ticks_for_a_barrel(sim)
	check(Fishing.season(sim) == Fishing.Season.RUN and catching == B.FISH_TICKS * 100 / B.RUN_SIZES[run.size], "how fast they are caught")
	sim.tick_count = run.until * B.TICKS_PER_DAY
	check(Fishing.season(sim) == Fishing.Season.USUAL, "when it is over")
