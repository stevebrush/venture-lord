extends "res://tests/test_case.gd"
## What the foot of the screen says, and what only goes to the desk.

const Colony := preload("res://scripts/sim/colony.gd")
const NewsWords := preload("res://scripts/view/news_words.gd")
const Settler := preload("res://scripts/sim/settler.gd")


func test_only_what_needs_the_player() -> void:
	var sim := Colony.new()
	sim.setup(1)
	var said: Dictionary[String, int] = {}
	check(NewsWords.is_message(sim, {"kind": "wedding"}, said), "elsewhere everything is said")
	sim.picks_work = true
	for kind: String in ["wedding", "opened", "harvest", "sail", "death", "run_begins", "broke"]:
		check(not NewsWords.is_message(sim, {"kind": kind}, said), "%s needs nothing of the player at once" % kind)
	for kind: String in ["raid", "theft", "well_bad", "staff_unpaid"]:
		check(NewsWords.is_message(sim, {"kind": kind}, said), "nobody hears of %s" % kind)
	check(not NewsWords.is_message(sim, {"kind": "hard_frost", "exposed": 0}, said), "a frost that harms nobody")
	check(NewsWords.is_message(sim, {"kind": "hard_frost", "exposed": 3}, said), "a frost with people out in it")
	check(NewsWords.is_message(sim, {"kind": "sick", "of": Settler.Cause.WATER}, said), "foul water")
	check(not NewsWords.is_message(sim, {"kind": "sick", "of": Settler.Cause.CHANCE}, said), "a fever that nobody can help")


func test_thefts_are_not_said_every_day() -> void:
	var sim := Colony.new()
	sim.setup(1)
	sim.picks_work = true
	check(not NewsWords.is_message(sim, {"kind": "theft"}, {"theft": sim.day()} as Dictionary[String, int]), "said again the same day")
	check(NewsWords.is_message(sim, {"kind": "theft"}, {"theft": sim.day() - NewsWords.MESSAGES["theft"]} as Dictionary[String, int]), "never said again")
