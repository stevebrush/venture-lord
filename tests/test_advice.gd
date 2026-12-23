extends "res://tests/test_case.gd"
## What the governor's advisers say, and when.

const Advice := preload("res://scripts/view/advice.gd")
const B := preload("res://scripts/sim/balance.gd")
const Calendar := preload("res://scripts/sim/calendar.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Health := preload("res://scripts/sim/health.gd")
const Place := preload("res://scripts/sim/place.gd")
const Settler := preload("res://scripts/sim/settler.gd")
const Widgets := preload("res://scripts/view/widgets.gd")

const FIRST := ["nobody felling trees", "out of the barrels", "keep on a beach"]


func test_advice_begins_with_lumber() -> void:
	for place: Place in [Place.jamestown(), Place.survival(3)]:
		var sim := Colony.new()
		place.has_river = true
		sim.setup(3, place)
		for day in [0, 1, 5]:
			while sim.day() < day:
				sim.tick()
			var said := _all_said(sim)
			for words: String in FIRST:
				check(said.contains(words), "on day %d nobody says '%s', but '%s'" % [day, words, said])


func test_advice_about_the_well_waits_for_the_heat() -> void:
	var sim := Colony.new()
	sim.setup(1, Place.jamestown())
	check_eq(Advice._water(sim), "", "about the water in May")
	while sim.day() < 33:
		sim.tick()
	check(Advice._water(sim).contains("well"), "in June they say '%s'" % Advice._water(sim))
	check(_all_said(sim).contains("well"), "other things crowd it out: '%s'" % _all_said(sim))


## The dead and the cold go before anything that can wait, however much of that there is.
func test_advice_puts_the_worst_first() -> void:
	var sim := Colony.new()
	sim.setup(1, Place.jamestown())
	sim.apply_command({"type": "dev_unlock", "on": true})
	while Calendar.date(sim.day())["month"] != 12:
		sim.tick_count += B.TICKS_PER_DAY
	Health.die(sim, sim.settlers[0], "sickness")
	var said := Advice.for_colony(sim)
	check(said.size() <= Advice.MOST and _all_said(sim).contains("dead into the ground"), "in December they say '%s'" % _all_said(sim))


## What they say of sickness is what caused it, and not always the water.
func test_advice_names_the_cause() -> void:
	var sim := Colony.new()
	sim.setup(1, Place.jamestown())
	check_eq(Advice._sickness(sim), "", "with nobody sick")
	var words := {
		Settler.Cause.WATER: "Dig a well", Settler.Cause.FOOD: "Bad barrels", Settler.Cause.MARSH: "marsh",
		Settler.Cause.COLD: "Bunkhouses", Settler.Cause.BODIES: "graveyard", Settler.Cause.CAUGHT: "each other",
	}
	for cause: Settler.Cause in words:
		for settler in sim.settlers:
			settler.sick = 0
		for i in 3:
			Health.fall_sick(sim, sim.settlers[i], cause)
		Health.fall_sick(sim, sim.settlers[3], Settler.Cause.CAUGHT)
		check_eq(Health.main_cause(sim), cause, "the main cause")
		check(Advice._sickness(sim).contains(words[cause]), "for cause %d they say '%s'" % [cause, Advice._sickness(sim)])
		check(Widgets.sick_counts(sim).contains(Widgets.CAUSES[cause]), "it says '%s'" % Widgets.sick_counts(sim))
		check(Advice.SICKNESS.has(cause), "no warning for cause %d" % cause)


func _all_said(sim: Colony) -> String:
	return " ".join(Advice.for_colony(sim).map(func(each: Array) -> String: return each[1]))
