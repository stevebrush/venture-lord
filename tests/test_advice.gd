extends "res://tests/test_case.gd"
## What the governor's advisers say, and when.

const Advice := preload("res://scripts/view/advice.gd")
const B := preload("res://scripts/sim/balance.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Place := preload("res://scripts/sim/place.gd")

const FIRST := ["out of the barrels", "keep on a beach", "where that river goes"]


func test_advice_begins_with_what_london_wants() -> void:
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


func _all_said(sim: Colony) -> String:
	return " ".join(Advice.for_colony(sim).map(func(each: Array) -> String: return each[1]))
