extends "res://tests/test_homesteads.gd"
## How far buildings reach, and what those that stand too close do to each other, where people choose their own work.

const Fittings := preload("res://scripts/sim/fittings.gd")
const Health := preload("res://scripts/sim/health.gd")
const Needs := preload("res://scripts/sim/needs.gd")
const Nuisance := preload("res://scripts/sim/nuisance.gd")
const Rats := preload("res://scripts/sim/rats.gd")
const Reach := preload("res://scripts/sim/reach.gd")
const Water := preload("res://scripts/sim/water.gd")
const Widgets := preload("res://scripts/view/widgets.gd")


func _runs(method_name: String) -> bool:
	return method_name.begins_with("test_reach_")


## Something finished just where the test wants it, whatever the ground is like.
func _put(sim: Colony, kind: String, cell: Vector2i) -> Building:
	var made := Construction.add_building(sim, kind, cell, 0)
	made.delivered = int(made.def()["timber"])
	Construction.finish(sim, made)
	return made


## Whatever stands on a lit cell is near enough, and nothing else is.
func test_reach_is_what_is_lit() -> void:
	var wrong := 0
	for size: Vector2i in [Vector2i(2, 2), Vector2i(3, 2), Vector2i(4, 4), Vector2i(1, 1)]:
		var from := Rect2i(Vector2i(50, 50), size)
		for within: float in [5.0, 8.0, 10.0]:
			var lit: Dictionary[Vector2i, bool] = {}
			for cell in Reach.cells(from, within):
				lit[cell] = true
			for other: Vector2i in [Vector2i(3, 2), Vector2i(1, 1), Vector2i(4, 4)]:
				for cell in WorldMap.cells_in(Rect2i(35, 35, 34, 34)):
					var to := Rect2i(cell, other)
					var is_lit := WorldMap.cells_in(to).any(func(each: Vector2i) -> bool: return lit.has(each))
					wrong += int(is_lit != Reach.touches(from, within, to))
	check_eq(wrong, 0, "places where what is lit isn't what counts")


func test_reach_of_hogs_and_smoke() -> void:
	var sim := _survival()
	var at := sim.map.landing + sim.map.inland() * 20
	var home := _put(sim, Defs.BUNKHOUSE, at)
	var sleeper := sim.settlers[0]
	sleeper.home = home.id
	sleeper.seeks = Needs.Need.REST
	var rested := Needs._finds(sim, sleeper, home)
	check(Nuisance.at(sim, home).is_empty(), "something bothers it already")
	var pen := _put(sim, Defs.HOG_PEN, at + Vector2i(0, 4))
	check_eq(Nuisance.at(sim, home), [Nuisance.Kind.HOGS] as Array[Nuisance.Kind], "by a hog pen")
	check(Nuisance.harmed_by(sim, Defs.HOG_PEN, pen.rect()).has(home), "the pen harms nobody")
	Health.update_health(sim, sleeper)
	check(sleeper.taints[Settler.Cause.HOGS] > 0, "nobody sickens from the hogs")
	var smoke := _put(sim, Defs.SMOKEHOUSE, at + Vector2i(1, -4))
	check(Needs._finds(sim, sleeper, home) < rested, "they sleep as well in the smoke")
	check_eq(Nuisance.at(sim, smoke).size(), 0, "a smokehouse suffers too")
	check(Widgets.too_close(sim, Construction.plan_building(sim, Defs.BUNKHOUSE, at + Vector2i(5, 4))) != "", "nothing is said while one is placed")
	sim.picks_work = false
	check(Nuisance.at(sim, home).is_empty(), "it is so at Jamestown")


func test_reach_of_rats_and_not_of_graves() -> void:
	var sim := _survival()
	var at := sim.map.landing + sim.map.inland() * 20
	var well := _put(sim, Defs.WELL, at)
	check(Fittings.well_water(sim, well, 0) < B.Water.FOUL, "a new well is foul")
	_put(sim, Defs.GRAVEYARD, at + Vector2i(0, 4))
	check(Fittings.well_water(sim, well, 0) < B.Water.FOUL, "graves foul one")
	var home := _put(sim, Defs.BUNKHOUSE, at + Vector2i(10, 0))
	var store := _put(sim, Defs.STOREHOUSE, at + Vector2i(10, 7))
	check(Nuisance.harmed_by(sim, Defs.STOREHOUSE, store.rect()).is_empty(), "before there are rats")
	sim.rats_from = 0
	check(Nuisance.harmed_by(sim, Defs.STOREHOUSE, store.rect()).has(home), "once there are, it says nothing")
	check(Nuisance.at(sim, home).is_empty(), "with none in the store yet")
	store.rats = B.RATS_BOTHER
	check(Nuisance.is_at(sim, home, Nuisance.Kind.RATS) and Rats.bother(sim, home), "with a store full of them")


func test_reach_of_a_well() -> void:
	var sim := _survival()
	var at := sim.map.landing + sim.map.inland() * 30
	var fire := _put(sim, Defs.COOK_FIRE, at)
	var near := _put(sim, Defs.WELL, at + sim.map.leftward() * 14)
	check(Water.in_reach(sim, near.rect()).has(fire), "one near enough doesn't serve it")
	check(not Water.reaches(sim, Rect2i(at + sim.map.leftward() * 19, near.rect().size), fire), "one too far off does")


## What the map shows for each of the three: where it reaches, and which places have none.
func test_reach_of_the_four() -> void:
	var sim := _survival()
	var at := sim.map.landing + sim.map.inland() * 30
	var camp := _put(sim, Defs.LUMBER_CAMP, at)
	check(JobRating.lacking(sim, JobRating.Part.FAITH).has(camp), "a camp with no church has one")
	var sail := _put(sim, Defs.SAIL_CHURCH, at + sim.map.leftward() * 8)
	check(not JobRating.lacking(sim, JobRating.Part.FAITH).has(camp), "one by a church has none")
	check(JobRating.wanting(sim, JobRating.Part.FAITH).has(camp) and not JobRating.wanting(sim, JobRating.Part.FAITH).has(sail), "who wants one")
	check_eq(JobRating.covered(sim, JobRating.Part.FAITH).size(), Reach.cells(sail.rect(), B.NEEDS_WITHIN).size(), "cells that it reaches")
	var fire := _put(sim, Defs.COOK_FIRE, at + sim.map.leftward() * 4)
	check_eq(JobRating.worth(sim).get(fire.cell, 0), 2, "what a cell that both reach is worth")
	camp.closed = true
	check(not JobRating.lacking(sim, JobRating.Part.BED).has(camp), "a closed place wants something")


## A meal is worth a longer walk than the rest, or the first cook fire wouldn't reach the first fishing stages.
func test_reach_of_food() -> void:
	check_eq(JobRating.within(Defs.COOK_FIRE), B.EATS_WITHIN, "a cook fire reaches as far as people go to eat")
	check_eq(JobRating.within(Defs.BUNKHOUSE), B.NEEDS_WITHIN, "a bunkhouse")
	check(JobRating.within(Defs.CHAPEL) >= JobRating.within(Defs.SAIL_CHURCH) * 2, "a chapel reaches little farther than a sail")
	var sim := _survival()
	var at := sim.map.landing + sim.map.inland() * 30
	var camp := _put(sim, Defs.LUMBER_CAMP, at)
	_put(sim, Defs.COOK_FIRE, at + sim.map.leftward() * 13)
	_put(sim, Defs.SAIL_CHURCH, at - sim.map.leftward() * 13)
	check_eq(JobRating.parts(sim, camp.rect()), [JobRating.Part.FOOD] as Array[JobRating.Part], "what reaches a camp 13 cells off")


func test_reach_sick_house_spreads() -> void:
	var sim := _survival()
	var home := _put(sim, Defs.BUNKHOUSE, sim.map.landing + sim.map.inland() * 20)
	var ward := Building.new()
	ward.id = 900
	ward.kind = Defs.SICK_HOUSE
	ward.done = true
	ward.cell = home.cell + Vector2i(home.rect().size.x + 2, 0)
	sim.buildings.append(ward)
	check_eq(Nuisance.at(sim, home), [Nuisance.Kind.SICK] as Array[Nuisance.Kind], "a home by a sick house")
	var one := sim.settlers[0]
	var caught := func() -> int:
		one.home = home.id
		one.taints[Settler.Cause.CAUGHT] = 0
		Health.update_health(sim, one)
		return one.taints[Settler.Cause.CAUGHT]
	check_eq(caught.call(), 0, "with nobody in it")
	var ill := sim.settlers[1]
	ill.sick = 5
	ill.task = Settler.Task.VISIT
	ill.seeks = Needs.Need.CARE
	ill.staying = 5
	ill.to_id = ward.id
	check(caught.call() > 0 and one.taint_from[Settler.Cause.CAUGHT] == ward.id, "with someone sick in it")
	ward.cell += Vector2i(8, 0)
	check(Nuisance.at(sim, home).is_empty(), "one that is far enough off")
