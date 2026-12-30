extends "res://tests/test_case.gd"

const B := preload("res://scripts/sim/balance.gd")
const Building := preload("res://scripts/sim/building.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Construction := preload("res://scripts/sim/construction.gd")
const Crews := preload("res://scripts/sim/crews.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Fishing := preload("res://scripts/sim/fishing.gd")
const Food := preload("res://scripts/sim/food.gd")
const Hauling := preload("res://scripts/sim/hauling.gd")
const Kitchens := preload("res://scripts/sim/kitchens.gd")
const Morale := preload("res://scripts/sim/morale.gd")
const Housing := preload("res://scripts/sim/housing.gd")
const Settler := preload("res://scripts/sim/settler.gd")
const Tools := preload("res://scripts/sim/tools.gd")
const Weather := preload("res://scripts/sim/weather.gd")
const Woodcutting := preload("res://scripts/sim/woodcutting.gd")
const WorldMap := preload("res://scripts/sim/world_map.gd")

const WHOLE_MAP := Rect2i(0, 0, WorldMap.SIZE, WorldMap.SIZE)


# --- Helpers -----------------------------------------------------------------


## Everything can be built, the whole country is known, and the ship left no lumber.
## Unless asked for the real thing, it never rains and nobody needs to eat, so
## that those don't upset the timings.
func _colony(seed_value := 1, real := false) -> Colony:
	var sim := Colony.new()
	sim.setup(seed_value)
	sim.apply_command({"type": "dev_unlock", "on": true})
	sim.apply_command({"type": "dev_reveal"})
	sim.apply_command({"type": "dev_stock", "good": B.Good.TIMBER, "count": -B.START_LUMBER})
	if not real:
		sim.apply_command({"type": "dev_weather", "hold": Weather.Hold.DRY})
		sim.apply_command({"type": "dev_needs", "on": false})
	return sim


## A dry colony where people do get hungry.
func _hungry_colony(seed_value := 1) -> Colony:
	var sim := _colony(seed_value)
	sim.apply_command({"type": "dev_needs", "on": true})
	return sim


func _run(sim: Colony, days: float) -> void:
	for i in int(days * B.TICKS_PER_DAY):
		sim.tick()


func _send(sim: Colony, site: Building, workers: Array[int]) -> String:
	return sim.apply_command({"type": "send_workers", "id": site.id, "workers": workers})


func _free(sim: Colony, people: Array[int]) -> String:
	return sim.apply_command({"type": "free_people", "people": people})


## Sends this many idle people, leaving the skilled out so timings are plain.
func _staff(sim: Colony, site: Building, count: int) -> String:
	var workers: Array[int] = []
	for settler in sim.settlers:
		if workers.size() < count and settler.site == 0 and settler.skill == B.Skill.NONE:
			workers.append(settler.id)
	return _send(sim, site, workers)


func _mark(sim: Colony, camp: Building, rect := WHOLE_MAP, marked := true) -> String:
	return sim.apply_command(
		{"type": "mark_trees", "camp": camp.id, "rect": rect, "marked": marked}
	)


## The order to place a building with the fewest people it takes. A camp also
## gets the first tree it could have.
func _order(sim: Colony, kind: String, cell: Vector2i) -> Dictionary:
	var plan := Construction.plan_building(sim, kind, cell)
	var workers: Array[int] = []
	for settler in sim.settlers:
		if workers.size() < plan.workers_fewest() and settler.site == 0:
			if settler.skill == B.Skill.NONE:
				workers.append(settler.id)
	var trees: Array[Vector2i] = []
	if kind == Defs.LUMBER_CAMP:
		trees = Woodcutting.trees_for(sim, plan, WHOLE_MAP).slice(0, 1)
	return {
		"type": "place_building", "kind": kind, "cell": cell, "workers": workers, "trees": trees,
	}


## Puts lumber at the landing place, to pay for something.
func _lend(sim: Colony, loads: int) -> void:
	sim.apply_command({"type": "dev_stock", "good": B.Good.TIMBER, "count": loads})


## Gives an order to place a building without having to pay for it: the lumber is
## there when it is started and gone straight after.
func _start_unpaid(sim: Colony, order: Dictionary) -> String:
	var lent := 1000
	sim.buildings[0].add(B.Good.TIMBER, lent)
	var problem := sim.apply_command(order)
	sim.buildings[0].add(B.Good.TIMBER, -lent)
	return problem


## Places a building, then empties it, so a test can choose who is there and
## what they cut. Its lumber isn't paid for, except that a camp has its own.
func _place_at(sim: Colony, kind: String, cell: Vector2i) -> Building:
	check_eq(_start_unpaid(sim, _order(sim, kind, cell)), "", "placing a %s" % kind)
	var building := sim.building_at(cell)
	_send(sim, building, [])
	if kind == Defs.LUMBER_CAMP:
		_supply(sim, building)
		_mark(sim, building, WHOLE_MAP, false)
	return building


## Places an empty building on an allowed spot close to `near`.
func _place(sim: Colony, near: Vector2i, kind := Defs.STOREHOUSE) -> Building:
	for reach in WorldMap.SIZE:
		var ring := Rect2i(near, Vector2i.ONE).grow(reach)
		for cell in WorldMap.cells_in(ring):
			if reach > 0 and ring.grow(-1).has_point(cell) or not sim.map.in_bounds(cell):
				continue
			if Construction.placement_problem(sim, kind, cell) == "":
				return _place_at(sim, kind, cell)
	check(false, "no room for a %s" % kind)
	return null


## Clears a site and gives it all its timber, so only the building is left.
func _supply(sim: Colony, site: Building) -> void:
	site.delivered = site.def()["timber"]


## A lumber camp that is ready to use, with some timber in it and nobody there.
func _camp(sim: Colony, near: Vector2i, timber := 0) -> Building:
	var camp := _place(sim, near, Defs.LUMBER_CAMP)
	camp.work = int(camp.def()["work"]) - 1
	_staff(sim, camp, 1)
	_run_until(sim, func() -> bool: return camp.done, 10)
	check(camp.done, "lumber camp not finished")
	_send(sim, camp, [])
	camp.add(B.Good.TIMBER, timber)
	return camp


func _run_until(sim: Colony, ready: Callable, days: int) -> void:
	var stop := sim.day() + days
	while not ready.call() and sim.day() < stop:
		sim.tick()


## All goods of a kind, wherever they are, counting timber built into things other
## than camps, which come with their own.
func _everywhere(sim: Colony, good: int) -> int:
	var total := sim.total_stored(good) + sim.total_on_ground(good) + sim.total_carried(good)
	if good == B.Good.TIMBER:
		total += sim.loads_burned
		for building in sim.buildings:
			total += building.delivered if building.kind != Defs.LUMBER_CAMP else 0
			if building.job() == Defs.Job.COOK:
				total += building.amount(good)
	return total


# --- The people --------------------------------------------------------------


func test_the_settlers() -> void:
	var sim := _colony()
	check_eq(sim.settlers.size(), B.START_SETTLERS, "settlers")
	check_eq(sim.idle_count(), B.START_SETTLERS, "idle at the start")
	var names := {}
	var skills := {}
	for settler in sim.settlers:
		names[settler.name] = true
		skills[settler.skill] = skills.get(settler.skill, 0) + 1
	check_eq(names.size(), B.START_SETTLERS, "different names")
	for skill: int in B.START_SKILLS:
		check_eq(skills.get(skill, 0), B.START_SKILLS[skill], "people with skill %d" % skill)


func test_nothing_happens_without_orders() -> void:
	var sim := _colony()
	_place(sim, sim.map.landing - Vector2i(6, 0))
	_run(sim, 5)
	check_eq(sim.day(), 5, "days passed")
	check_eq(sim.trees_felled, 0, "trees felled")
	check_eq(sim.buildings[1].work, 0, "work done with nobody there")
	check_eq(sim.total_stored(B.Good.FOOD), B.START_FOOD, "food")


func test_a_building_needs_its_people_before_it_is_placed() -> void:
	var sim := _colony()
	_lend(sim, 50)
	var before := sim.to_json()
	var cell := _place(_colony(), sim.map.landing - Vector2i(6, 0)).cell
	var order := _order(sim, Defs.STOREHOUSE, cell)
	var team: Array[int] = order["workers"]
	check_eq(team.size(), 10, "people in the order")
	order["workers"] = team.slice(0, 9)
	check(sim.apply_command(order) != "", "a storehouse was started with 9")
	order["workers"] = [] as Array[int]
	check(sim.apply_command(order) != "", "a storehouse was started with nobody")
	check(sim.to_json() == before, "the colony changed after orders that failed")
	order["workers"] = team
	check_eq(sim.apply_command(order), "", "placing it with 10")
	check_eq(sim.workers_at(sim.building_at(cell).id), team, "people at the new site")


func test_a_camp_needs_people_and_axes_before_it_is_placed() -> void:
	var sim := _colony()
	_lend(sim, 10)
	var before := sim.to_json()
	var cell := _place(_colony(), sim.map.landing - Vector2i(25, 0), Defs.LUMBER_CAMP).cell
	var plan := Construction.plan_building(sim, Defs.LUMBER_CAMP, cell)
	var team := Crews.suggest_workers(sim, plan)
	var trees := Woodcutting.trees_for(sim, plan, Rect2i(cell - Vector2i(4, 4), Vector2i(9, 9)))
	check(trees.size() > 5, "too few trees to test with")
	var order := _order(sim, Defs.LUMBER_CAMP, cell)
	for missing: Array in [[[], trees], [[], []], [team, [cell]]]:
		order["workers"] = Array(missing[0], TYPE_INT, "", null)
		order["trees"] = Array(missing[1], TYPE_VECTOR2I, "", null)
		check(sim.apply_command(order) != "", "a camp was started with %s" % [missing])
	check(sim.to_json() == before, "the colony changed after orders that failed")

	# With both, the people who lay it out go straight on to those trees.
	order["workers"] = team
	order["trees"] = trees
	check_eq(sim.apply_command(order), "", "placing it with people and trees")
	var camp := sim.building_at(cell)
	check_eq(Woodcutting.marked_count(sim, camp.id), trees.size(), "trees marked for it")
	team.sort()
	_run_until(sim, func() -> bool: return sim.trees_felled > 0, 20)
	check(camp.done and sim.trees_felled > 0, "no tree was felled")
	check_eq(sim.workers_at(camp.id), team, "people at the camp once they are cutting")

	# Nobody has to choose them. Its people lay it out, and find the closest.
	var other := _colony()
	order["trees"] = Array([], TYPE_VECTOR2I, "", null)
	order["workers"] = Crews.suggest_workers(other, plan)
	check_eq(other.apply_command(order), "", "placing one with no trees")
	camp = other.building_at(cell)
	check(not Woodcutting.needs_trees(other, camp), "it asks for trees before it is there")
	_run_until(other, func() -> bool: return Woodcutting.marked_count(other, camp.id) > 0, 20)
	var closest := INF
	for tree in other.map.trees:
		closest = minf(closest, WorldMap.distance(tree, camp.cell))
	check(other.map.marked.keys().any(func(tree: Vector2i) -> bool: return WorldMap.distance(tree, camp.cell) == closest), "they passed over the closest tree")
	check(other.map.marked.size() <= B.TREES_AT_ONCE, "they settled on %d trees" % other.map.marked.size())
	_run_until(other, func() -> bool: return other.loads_cut > 0, 10)
	check(other.loads_cut > 0, "nobody cut any with no trees chosen")


func test_sending_people_to_a_site() -> void:
	var sim := _colony()
	var store := _place(sim, sim.map.landing - Vector2i(6, 0))
	check(Crews.needs_people(sim, store), "an empty site needs people")
	check(_staff(sim, store, 41) != "", "41 is too many")
	check_eq(sim.workers_at(store.id).size(), 0, "people sent by orders that failed")
	check_eq(_staff(sim, store, 30), "", "what has been started takes whoever there is")
	check_eq(Crews.people_short(sim, store), 0, "people short with more than it takes")
	check(not Crews.needs_people(sim, store), "it nags for a full forty")
	check_eq(Crews.crew_to_choose(sim, store), 40, "people to choose, with plenty idle")
	check_eq(Crews.suggest_workers(sim, store).size(), 40, "people suggested")
	for id in sim.workers_at(store.id):
		check(Crews.suggest_workers(sim, store).has(id), "someone there already wasn't suggested")
	check_eq(sim.idle_count(), 70, "idle")

	# Sending a list sets exactly who is there.
	var fewer := sim.workers_at(store.id)
	fewer[0] = 99 if not fewer.has(99) else 98
	check_eq(_send(sim, store, fewer), "", "swapping one person")
	check_eq(sim.workers_at(store.id).size(), 30, "people after swapping one")
	check(sim.settler_by_id(fewer[0]).site == store.id, "the new one isn't there")

	# Nobody is taken off one job for another. They have to be freed first.
	var bunkhouse := _place(sim, sim.map.landing - Vector2i(6, 6), Defs.BUNKHOUSE)
	check(_send(sim, bunkhouse, fewer.slice(0, 3)).contains("already has a job at the storehouse"), "it should say where they work")
	check_eq(sim.workers_at(store.id).size(), 30, "people at the storehouse after that")
	check_eq(sim.workers_at(bunkhouse.id).size(), 0, "people at the bunkhouse after that")
	check_eq(_free(sim, fewer.slice(0, 3)), "", "freeing three")
	check_eq(sim.idle_count(), 73, "idle after freeing three")
	check(_free(sim, fewer.slice(0, 3)) != "", "freeing people who are idle")
	check_eq(_send(sim, bunkhouse, fewer.slice(0, 3)), "", "sending them once they are free")
	check_eq(sim.workers_at(store.id).size(), 27, "people left at the storehouse")
	check_eq(sim.workers_at(bunkhouse.id).size(), 3, "people at the bunkhouse")
	check_eq(_send(sim, store, []), "", "sending everyone home")
	check_eq(sim.idle_count(), 97, "idle afterwards")
	check(_send(sim, sim.buildings[0], fewer) != "", "the landing place has no work")


func test_running_out_of_idle_people() -> void:
	var sim := _colony()
	var fire := _place(sim, sim.map.landing - Vector2i(3, 8), Defs.COOK_FIRE)
	_send(sim, fire, Crews.suggest_workers(sim, fire).slice(0, 4))
	var stores: Array[Building] = []
	for i in 3:
		stores.append(_place(sim, sim.map.landing - Vector2i(6 + i * 5, 0)))
	for store in stores:
		_send(sim, store, Crews.suggest_workers(sim, store).slice(0, 30))
	check_eq(sim.idle_count(), 6, "people left idle")
	check_eq(Crews.crew_to_choose(sim, stores[0]), 36, "people to choose, with few idle")
	var plan := Construction.plan_building(sim, Defs.STOREHOUSE, Vector2i(20, 20))
	var nobody: Array[int] = []
	check_eq(Crews.suggest_workers(sim, plan).size(), 6, "suggested people who are busy")
	check_eq(
		Crews.workers_problem(sim, plan, nobody), "Only 6 people are idle, and this takes 10. Free some up first.",
		"what it says with too few idle"
	)


func test_the_likeliest_people_come_first() -> void:
	var sim := _colony()
	for settler in sim.settlers:
		settler.hates = Defs.Work.NONE
		settler.demeanor = B.Demeanor.STEADY
	var store := _place(sim, sim.map.landing - Vector2i(6, 0))
	var camp := _place(sim, sim.map.landing - Vector2i(10, 0), Defs.LUMBER_CAMP)
	var order := Crews.candidates(sim, store)
	check_eq(order.size(), B.START_SETTLERS, "people to choose from")
	var carpenters: int = B.START_SKILLS[B.Skill.CARPENTER]
	var woodsmen: int = B.START_SKILLS[B.Skill.WOODSMAN]
	for i in order.size():
		var expected := B.Skill.NONE
		if i < carpenters:
			expected = B.Skill.CARPENTER
		elif i >= order.size() - woodsmen - 1:  # And the chaplain, skilled at something else too.
			check(sim.settler_by_id(order[i]).skill in [B.Skill.WOODSMAN, B.Skill.CHAPLAIN], "skill of number %d" % i)
			continue
		check_eq(sim.settler_by_id(order[i]).skill, expected, "skill of number %d" % i)
	check_eq(sim.settler_by_id(Crews.candidates(sim, camp)[0]).skill, B.Skill.WOODSMAN, "first for a camp")

	# Those already there come before everyone, and those busy elsewhere last.
	var team := order.slice(20, 50)
	_send(sim, store, team)
	check_eq(_sorted(Crews.candidates(sim, store).slice(0, 30)), _sorted(team), "first for the storehouse")
	check_eq(_sorted(Crews.candidates(sim, camp).slice(-30)), _sorted(team), "last for the camp")


func test_suggestions_leave_busy_people_alone() -> void:
	var sim := _colony()
	var camps: Array[Building] = []
	for i in 5:
		camps.append(_place(sim, sim.map.landing - Vector2i(8, 0), Defs.LUMBER_CAMP))
	var first := Crews.suggest_workers(sim, camps[0])
	check_eq(first.size(), 5, "people suggested for a camp")
	_send(sim, camps[0], first)
	for id in first:
		check_eq(sim.settler_by_id(id).skill, B.Skill.WOODSMAN, "skill of who was suggested")
	for i in range(1, 4):
		var next := Crews.suggest_workers(sim, camps[i])
		for id in next:
			check_eq(sim.settler_by_id(id).site, 0, "where someone suggested is now")
		_send(sim, camps[i], next)
	check(Crews.suggest_workers(sim, camps[4]).is_empty(), "suggested people with no axes left")

	# When hardly anyone is idle, it suggests only those.
	var store := _place(sim, sim.map.landing - Vector2i(6, 6))
	for settler in sim.settlers:
		if settler.site == 0 and sim.idle_count() > 4:
			settler.site = store.id
	sim.apply_command({"type": "dev_axes", "count": 100 - B.START_AXES})
	check_eq(Crews.suggest_workers(sim, camps[4]).size(), 4, "people suggested with four idle")


func _sorted(ids: Array[int]) -> Array[int]:
	var copy := ids.duplicate()
	copy.sort()
	return copy


func test_carpenters_build_faster() -> void:
	var took: Array[float] = []
	for skilled: bool in [false, true]:
		var sim := _colony()
		var bunkhouse := _place(sim, sim.map.landing - Vector2i(6, 0), Defs.BUNKHOUSE)
		_supply(sim, bunkhouse)
		if skilled:
			_send(sim, bunkhouse, Crews.suggest_workers(sim, bunkhouse))
		else:
			_staff(sim, bunkhouse, 5)
		var guess := Construction.days_to_build(sim, bunkhouse, sim.workers_at(bunkhouse.id))
		if not skilled:
			check_eq(guess, Construction.days_for(bunkhouse, 5), "two ways to work out the same thing")
		_run_until(sim, func() -> bool: return bunkhouse.done, 40)
		took.append(sim.tick_count / float(B.TICKS_PER_DAY))
		check(absf(took.back() - guess) < 3.0, "guessed %.1f days, took %.1f" % [guess, took.back()])
	check(took[1] < took[0] * 0.75, "carpenters %.1f days, others %.1f" % [took[1], took[0]])


# --- Lumber camps ------------------------------------------------------------


func test_a_camp_is_laid_out_and_then_fells_its_trees() -> void:
	var sim := _colony()
	var camp := _place(sim, sim.map.landing - Vector2i(25, 0), Defs.LUMBER_CAMP)
	check(not sim.map.trees.has(camp.cell), "the camp went on top of a tree")
	_staff(sim, camp, 5)
	var team := sim.workers_at(camp.id)
	for tree in Woodcutting.trees_for(sim, camp, Rect2i(camp.cell - Vector2i(4, 4), Vector2i(9, 9))).slice(0, 6):
		_mark(sim, camp, Rect2i(tree, Vector2i.ONE))
	var wanted := Woodcutting.marked_count(sim, camp.id)
	var outside := sim.map.trees.size() - wanted
	check_eq(wanted, 6, "trees marked to test with")
	while not camp.done and sim.day() < 10:
		sim.tick()
		check(sim.trees_felled == 0, "a tree was felled before the camp was ready")
	check_eq(sim.workers_at(camp.id), team, "people once the camp is ready")
	check(not Woodcutting.needs_trees(sim, camp), "a camp with trees asked for more")
	var others := sim.map.trees.keys().filter(func(tree: Vector2i) -> bool: return not sim.map.marked.has(tree))
	_run_until(sim, func() -> bool: return others.size() < outside or sim.trees_felled >= wanted, 90)
	check(sim.trees_felled >= wanted and sim.trees_felled < wanted + 5, "they cut others while there were some chosen for them")

	# When those are gone they go on with the closest, and only wait by the camp when none are in reach.
	_run(sim, 6)
	check_eq(sim.workers_at(camp.id), team, "people once the trees are gone")
	check(not Woodcutting.needs_trees(sim, camp) and Woodcutting.marked_count(sim, camp.id) > 0, "they found no more by themselves")
	var stands := sim.map.trees.duplicate()
	sim.map.trees.clear()
	sim.map.marked.clear()
	_run(sim, 6)
	check(Woodcutting.needs_trees(sim, camp), "a camp with people and no trees should ask for some")
	for id in team:
		var gap := WorldMap.distance(sim.settler_by_id(id).cell(), camp.cell)
		check(gap < 9.0, "someone is waiting %.1f tiles from the camp" % gap)
	sim.map.trees.assign(stands)
	var cut := sim.loads_cut
	_run(sim, 10)
	check(not Woodcutting.needs_trees(sim, camp), "still asking for trees")
	check(sim.loads_cut > cut, "nobody went back to cutting")

	# With nobody there, it asks for people.
	_send(sim, camp, [])
	check(Crews.needs_people(sim, camp), "a camp with trees and nobody there needs people")
	check(not Woodcutting.needs_trees(sim, camp), "an empty camp asked for trees")
	_mark(sim, camp, WHOLE_MAP, false)
	check(not Crews.needs_people(sim, camp), "a camp with no trees needs nobody")


func test_woodsmen_fell_faster() -> void:
	var felled: Array[int] = []
	for skilled: bool in [false, true]:
		var sim := _colony()
		var camp := _camp(sim, sim.map.landing - Vector2i(10, 0))
		_mark(sim, camp)
		if skilled:
			_send(sim, camp, Crews.suggest_workers(sim, camp))
		else:
			_staff(sim, camp, 5)
		_run(sim, 25)
		felled.append(sim.loads_cut)
	check(felled[1] > felled[0] * 1.2, "woodsmen cut %d loads, others %d" % [felled[1], felled[0]])


func test_each_camp_cuts_only_its_own_trees() -> void:
	var sim := _colony()
	var first := _camp(sim, sim.map.landing - Vector2i(8, -6))
	var second := _camp(sim, sim.map.landing - Vector2i(8, 6))
	for tree in Woodcutting.trees_for(sim, first, Rect2i(first.cell - Vector2i(5, 3), Vector2i(8, 8))).slice(0, 8):
		_mark(sim, first, Rect2i(tree, Vector2i.ONE))
	_mark(sim, second, Rect2i(second.cell - Vector2i(5, 3), Vector2i(8, 8)))
	var for_second := Woodcutting.marked_count(sim, second.id)
	check(Woodcutting.marked_count(sim, first.id) > 0 and for_second > 0, "no trees to test with")
	_staff(sim, first, 5)
	_run(sim, 60)
	check(sim.trees_felled > 8, "the first camp didn't go on to others")
	check_eq(Woodcutting.marked_count(sim, second.id), for_second, "trees left for the second camp")


func test_a_camp_cannot_take_another_camps_trees() -> void:
	var sim := _colony()
	var first := _camp(sim, sim.map.landing - Vector2i(8, -6))
	var second := _camp(sim, sim.map.landing - Vector2i(8, 6))
	var woods := Rect2i(second.cell - Vector2i(5, 3), Vector2i(8, 8))
	_mark(sim, second, woods)
	var count := Woodcutting.marked_count(sim, second.id)
	check(count > 0, "no trees to test with")
	_mark(sim, first, WHOLE_MAP, false)
	check(_mark(sim, first, woods).contains("lumber camp 2"), "it should say whose trees they are")
	check_eq(Woodcutting.marked_count(sim, first.id), 0, "trees the first camp took")

	# Over a wider area it gets the rest, and can't unmark the other camp's.
	check_eq(_mark(sim, first, woods.grow(3)), "", "marking trees around them")
	check(Woodcutting.marked_count(sim, first.id) > 0, "the first camp got no trees at all")
	check_eq(Woodcutting.marked_count(sim, second.id), count, "trees the second camp has left")
	_mark(sim, first, WHOLE_MAP, false)
	check_eq(Woodcutting.marked_count(sim, second.id), count, "trees after the first camp unmarks its own")

	# A new camp can't start on them either, until they are given up.
	var spot := _place(sim, sim.map.landing - Vector2i(8, 0), Defs.LUMBER_CAMP).cell
	sim.apply_command({"type": "cancel_building", "id": sim.building_at(spot).id})
	var order := _order(sim, Defs.LUMBER_CAMP, spot)
	var taken: Array[Vector2i] = [sim.map.marked.keys()[0]]
	order["trees"] = taken
	check(sim.apply_command(order) != "", "a new camp started on another's tree")
	_mark(sim, second, WHOLE_MAP, false)
	check_eq(sim.apply_command(order), "", "a new camp on a tree that was given up")


func test_timber_goes_to_the_nearest_camp() -> void:
	var sim := _colony()
	var near := _camp(sim, sim.map.landing - Vector2i(14, 0))
	var far := _camp(sim, sim.map.landing - Vector2i(4, 8))
	_mark(sim, far, Rect2i(near.cell - Vector2i(3, 3), Vector2i(7, 7)))
	_staff(sim, far, 5)
	_run(sim, 30)
	check(near.amount(B.Good.TIMBER) + far.amount(B.Good.TIMBER) > 0, "nothing was brought in")
	for key in sim.piles:
		var pile := Vector2i(key.x, key.y)
		var closest := near if WorldMap.distance(pile, near.cell) <= WorldMap.distance(pile, far.cell) else far
		check_eq(Woodcutting._nearest_camp(sim, pile), closest, "where timber at %s goes" % pile)


func test_axes_limit_the_camps() -> void:
	var sim := _colony()
	var camps: Array[Building] = []
	for i in 5:
		camps.append(_place(sim, sim.map.landing - Vector2i(8, 0), Defs.LUMBER_CAMP))
	for i in 4:
		check_eq(_staff(sim, camps[i], 5), "", "camp %d" % i)
	check_eq(Crews.workers_max(sim, camps[4]), 0, "room at a fifth camp")
	check(_staff(sim, camps[4], 1) != "", "a twenty-first axe appeared")
	# Freeing a camp's people frees their axes.
	var team := sim.workers_at(camps[0].id)
	_free(sim, team)
	check_eq(_send(sim, camps[4], team), "", "moving a whole camp")
	check_eq(Crews.workers_max(sim, camps[0]), 0, "room at the camp they left")
	check_eq(Tools.spare(sim, B.Good.AXE), 0, "axes free")
	check_eq(Tools.spare(sim, B.Good.AXE, camps[4]), 5, "axes a camp holds itself")
	_send(sim, camps[1], [])
	check_eq(Tools.spare(sim, B.Good.AXE), 5, "axes free once five come home")


func test_chopping_is_not_lost_when_someone_leaves() -> void:
	var sim := _colony()
	var camp := _camp(sim, sim.map.landing - Vector2i(6, 0))
	var tree: Vector2i = sim.map.trees.keys()[0]
	for cell in sim.map.trees:
		if WorldMap.distance(cell, camp.cell) < WorldMap.distance(tree, camp.cell):
			tree = cell
	_mark(sim, camp, Rect2i(tree, Vector2i.ONE))
	_staff(sim, camp, 1)
	_run_until(sim, func() -> bool: return sim.map.cuts.get(tree, 0) >= 300, 30)
	_send(sim, camp, [])
	_run(sim, 1)
	check_eq(sim.map.cuts.get(tree, 0), 300, "chopping done so far")
	_staff(sim, camp, 1)
	_run(sim, 1.5)
	check(sim.map.cuts.get(tree, 0) > 300, "started again from nothing")


func test_a_camp_near_the_trees_brings_in_more_timber() -> void:
	var stored: Array[int] = []
	for away: int in [4, 22]:
		var sim := _colony()
		var camp := _camp(sim, sim.map.landing - Vector2i(away, 0))
		_mark(sim, camp, Rect2i(sim.map.landing - Vector2i(28, 5), Vector2i(12, 12)))
		_staff(sim, camp, 5)
		_run(sim, 50)
		stored.append(sim.total_stored(B.Good.TIMBER))
	check(stored[1] > stored[0] * 1.3, "near %d, far %d" % [stored[1], stored[0]])


# --- Building ----------------------------------------------------------------


func test_people_supply_and_build_a_storehouse() -> void:
	var sim := _colony()
	var camp := _camp(sim, sim.map.landing - Vector2i(12, 0), 50)
	var store := _place(sim, sim.map.landing - Vector2i(6, 0))
	_staff(sim, store, 40)
	var started_with := 0
	while not store.done and sim.day() < 60:
		sim.tick()
		if started_with == 0 and store.work > 0:
			started_with = store.delivered
		if store.work > store.work_allowed():
			check(false, "built more than the timber allows")
			break
	check(store.done, "storehouse not finished, stage %d" % Crews.stage(sim, store))
	check(started_with > 0 and started_with < 40, "started with %d loads" % started_with)
	check_eq(camp.amount(B.Good.TIMBER), 10, "timber left at the camp")
	check_eq(sim.idle_count(), 100, "idle as soon as it is built")
	check_eq(store.amount(B.Good.FOOD), 0, "food nobody asked to have moved")
	check_eq(sim.news.back(), {"kind": "storehouse", "name": "Storehouse", "barrels": B.START_FOOD, "day": sim.day(), "id": sim.buildings[0].id}, "the news")
	check_eq(_everywhere(sim, B.Good.TIMBER), 50, "timber lost or made")


func test_nothing_is_built_on_trees() -> void:
	var sim := _colony()
	var rect := Rect2i()
	for cell in WorldMap.cells_in(Rect2i(sim.map.landing - Vector2i(15, 8), Vector2i(12, 16))):
		var here := Rect2i(cell, Vector2i(2, 2))
		if rect.size == Vector2i.ZERO and Woodcutting.trees_for(sim, null, here).size() == 2:
			if Construction.placement_problem(sim, Defs.BUNKHOUSE, cell).contains("trees in the way"):
				rect = here
	check(rect.size != Vector2i.ZERO, "no wooded spot to test with")
	check(Construction.placement_problem(sim, Defs.BUNKHOUSE, rect.position).begins_with("2 trees in the way"), "what it says")
	for kind in Defs.CAN_BUILD:
		if kind == Defs.OUTPOST:  # Its builders clear the ground themselves.
			continue
		for cell in sim.map.trees.keys().slice(0, 200):
			check(Construction.placement_problem(sim, kind, cell) != "", "a %s on a tree at %s" % [kind, cell])

	# Once a camp has cut them down, it is as good as any other spot.
	var camp := _camp(sim, rect.position + Vector2i(0, 4))
	_mark(sim, camp, rect)
	_send(sim, camp, Crews.suggest_workers(sim, camp))
	_run_until(sim, func() -> bool: return Woodcutting.marked_count(sim, camp.id) == 0, 60)
	check_eq(Construction.placement_problem(sim, Defs.BUNKHOUSE, rect.position), "", "building there once it is clear")
	var bunkhouse := _place_at(sim, Defs.BUNKHOUSE, rect.position)
	check_eq(sim.loads_cut, 2 * B.TIMBER_PER_TREE, "loads from the trees")
	for key in sim.piles:
		check(not bunkhouse.rect().has_point(Vector2i(key.x, key.y)), "logs left under the bunkhouse")


func test_fetching_never_brings_too_much() -> void:
	for seed_value in 6:
		var sim := _colony(seed_value)
		_camp(sim, sim.map.landing - Vector2i(12, 0), 60)
		var store := _place(sim, sim.map.landing - Vector2i(7, 0))
		_staff(sim, store, 40)
		_run_until(sim, func() -> bool: return store.delivered >= 40, 40)
		_run(sim, 3)
		check_eq(store.delivered, 40, "seed %d: timber on site" % seed_value)
		check_eq(_everywhere(sim, B.Good.TIMBER), 60 + sim.loads_cut, "seed %d: timber" % seed_value)


func test_building_goes_as_far_as_the_timber_allows() -> void:
	var sim := _colony()
	var store := _place(sim, sim.map.landing - Vector2i(6, 0))
	_supply(sim, store)
	_staff(sim, store, 40)
	var total: int = store.def()["work"]

	store.delivered = 0
	_run(sim, 3)
	check_eq(store.work, 0, "work done with no timber")
	check_eq(Crews.stage(sim, store), Colony.Stage.TIMBER, "stage with no timber")
	store.delivered = int(store.def()["timber"]) / 5
	_run(sim, 8)
	check_eq(store.work, total / 5, "work done with a fifth of the timber")
	check_eq(Crews.work_under_way(sim, store)["waiting"], 40, "people waiting")
	_supply(sim, store)
	_run(sim, 25)
	check(store.done, "not finished with all the timber")


func test_ten_can_build_a_storehouse() -> void:
	var sim := _colony()
	sim.apply_command({"type": "dev_stock", "good": B.Good.TIMBER, "count": 40})
	var order := _order(sim, Defs.STOREHOUSE, Vector2i.ZERO)
	for cell in WorldMap.cells_in(Rect2i(sim.map.landing, Vector2i.ONE).grow(14)):
		if Construction.placement_problem(sim, Defs.STOREHOUSE, cell) == "":
			order["cell"] = cell
	var ten: Array[int] = order["workers"]
	check_eq(ten.size(), 10, "the fewest it takes")
	order["workers"] = ten.slice(0, 9)
	check(sim.apply_command(order) != "", "nine could start it")
	order["workers"] = ten
	check_eq(sim.apply_command(order), "", "ten starting it")
	var store: Building = sim.buildings.back()
	check(not Crews.needs_people(sim, store), "it asks for more than ten")
	_run_until(sim, func() -> bool: return store.done, 45)
	check(store.done and sim.day() >= 20, "ten built it by day %d" % sim.day())


func test_four_can_start_the_middling_buildings() -> void:
	for kind: String in [Defs.WELL, Defs.BUNKHOUSE, Defs.CHAPEL, Defs.OUTPOST]:
		var sim := _colony()
		sim.apply_command({"type": "dev_stock", "good": B.Good.TIMBER, "count": 60})
		var order := _order(sim, kind, Vector2i.ZERO)
		for cell in WorldMap.cells_in(Rect2i(sim.map.landing, Vector2i.ONE).grow(14)):
			if Construction.placement_problem(sim, kind, cell) == "":
				order["cell"] = cell
		var four: Array[int] = order["workers"]
		check_eq(four.size(), 4, "the fewest a %s takes" % kind)
		order["workers"] = four.slice(0, 3)
		check(sim.apply_command(order) != "", "three could start a %s" % kind)
		order["workers"] = four
		check_eq(sim.apply_command(order), "", "four starting a %s" % kind)
		var site: Building = sim.buildings.back()
		check(not Crews.needs_people(sim, site), "the %s asks for more than four" % kind)
		_run_until(sim, func() -> bool: return site.done, 75)
		check(site.done, "four never finished the %s" % kind)


func test_building_goes_on_with_whoever_is_left() -> void:
	var sim := _colony()
	var store := _place(sim, sim.map.landing - Vector2i(6, 0))
	_supply(sim, store)
	_staff(sim, store, 40)
	var team := sim.workers_at(store.id)
	_run(sim, 2)
	check_eq(Crews.people_short(sim, store), 0, "people short with everyone there")
	check(not Crews.needs_people(sim, store), "a full crew needs nobody")
	var before := store.work
	_run(sim, 1)
	var full := store.work - before

	# Half of them go, and it carries on at half the pace.
	_free(sim, team.slice(0, 20))
	before = store.work
	_run(sim, 1)
	var half := store.work - before
	check(half > full * 4 / 10 and half < full * 6 / 10, "half the crew did %d in a day, and all of it %d" % [half, full])
	check(not Crews.needs_people(sim, store), "twenty is enough, but it asks for more")
	_free(sim, team.slice(20, 34))
	check_eq(Crews.people_short(sim, store), 4, "people short of the fewest it takes")
	check(Crews.needs_people(sim, store), "the site should ask for people")
	_send(sim, store, team.slice(20))

	# It doesn't nag when there is nobody to send.
	for settler in sim.settlers:
		if settler.site == 0:
			settler.site = 999
	check(not Crews.needs_people(sim, store), "it asks for people when nobody is idle")
	_run_until(sim, func() -> bool: return store.done, 60)
	check(store.done, "half the crew never finished it")


## The player can leave people out of a crew once a place is started, and isn't nagged.
func test_smaller_crews() -> void:
	var sim := _colony()
	var fire := _kitchen(sim, sim.map.landing - Vector2i(6, 0))
	_staff(sim, fire, 4)
	var team := sim.workers_at(fire.id)
	check_eq(_send(sim, fire, team.slice(0, 2)), "", "leaving two cooks")
	check_eq([sim.workers_at(fire.id).size(), fire.fewer], [2, 2], "cooks, and how many were chosen")
	check(Crews.people_short(sim, fire) == 0 and not Crews.needs_people(sim, fire), "it still asks for more")
	check_eq(Crews.suggest_workers(sim, fire).size(), 2, "how many it suggests")
	var again := Colony.new()
	again.from_dict(JSON.parse_string(sim.to_json()))
	check_eq(again.building_by_id(fire.id).fewer, 2, "how many were chosen, once saved")
	_free(sim, [team[0]] as Array[int])
	check_eq(Crews.people_short(sim, fire), 1, "how many it is short of those chosen")
	_send(sim, fire, team)
	check_eq(fire.fewer, 0, "what is remembered once the crew is full")
	_send(sim, fire, team.slice(0, 1))
	_send(sim, fire, [] as Array[int])
	check(fire.fewer == 0 and Crews.people_short(sim, fire) == 4, "sending everyone home left a crew of %d" % fire.fewer)
	# Those who couldn't be found aren't left out on purpose.
	for settler in sim.settlers:
		if settler.site == 0 and not team.has(settler.id):
			settler.site = 999
	for id in team.slice(3):
		sim.settler_by_id(id).site = 999
	_send(sim, fire, team.slice(0, 3))
	check_eq(fire.fewer, 0, "what is remembered when there were only three")


func test_a_camp_is_quick_to_lay_out() -> void:
	for count: int in [1, 5]:
		var sim := _colony()
		var camp := _place(sim, sim.map.landing - Vector2i(11, 0), Defs.LUMBER_CAMP)
		_staff(sim, camp, count)
		_run_until(sim, func() -> bool: return camp.work > 0, 10)
		var arrived := sim.tick_count
		_run_until(sim, func() -> bool: return camp.done, 10)
		var took := (sim.tick_count - arrived) / float(B.TICKS_PER_DAY)
		check(camp.done and took < 0.5, "%d took %.1f days once there" % [count, took])


func _finished_storehouse(sim: Colony, near: Vector2i) -> Building:
	var store := _place(sim, near)
	sim.apply_command({"type": "dev_finish", "id": store.id})
	return store


func test_moving_barrels_to_a_storehouse() -> void:
	var sim := _colony()
	var beach := sim.buildings[0]
	check(not Crews.needs_people(sim, beach), "the landing place wants people with no storehouse")
	check(_staff(sim, beach, 5) != "", "sent people to move barrels nowhere")
	var store := _finished_storehouse(sim, sim.map.landing - Vector2i(6, 0))
	beach.add(B.Good.FOOD, 190 - B.START_FOOD)  # So that there is a slot for them all.
	check_eq(Hauling.to_move(sim), Vector2i(190, 10), "barrels and tools to move")
	check(Crews.needs_people(sim, beach), "nothing says there are barrels to move")
	_run(sim, 5)
	check_eq(store.amount(B.Good.FOOD), 0, "barrels that moved themselves")

	check_eq(_staff(sim, beach, 40), "", "as many as the player likes")
	check(not Crews.needs_people(sim, beach), "it still asks for people")
	_run_until(sim, func() -> bool: return sim.idle_count() == 100, 60)
	check_eq(sim.idle_count(), 100, "idle once it is done")
	check_eq(beach.amount(B.Good.FOOD), 0, "barrels left behind")
	check_eq(store.amount(B.Good.FOOD), 190, "barrels in the storehouse")
	check_eq(Hauling.to_move(sim), Vector2i.ZERO, "goods to move afterwards")

	# Anything that comes later waits to be moved too, if there is a slot for it.
	store.add(B.Good.FOOD, -20)
	sim.apply_command({"type": "dev_stock", "good": B.Good.FOOD, "count": 12})
	_run(sim, 4)
	check_eq(beach.amount(B.Good.FOOD), 12, "barrels waiting at the landing place")
	check(Crews.needs_people(sim, beach), "nothing says there are more to move")
	sim.apply_command({"type": "dev_stock", "good": B.Good.FOOD, "count": -11})
	check(Crews.needs_people(sim, beach), "nothing says there is one barrel to move")
	check(not Hauling.needs_a_storehouse(sim), "it wants another storehouse, with room in this one")

	# What a party or a trader brings goes where there is room.
	store.add(B.Good.FOOD, 200 - store.slots_taken() - 5)
	var there := beach.amount(B.Good.FOOD)
	Hauling.take_in(sim, B.Good.FOOD, 8, sim.map.landing)
	check_eq(store.room(), 0, "slots left in the storehouse")
	check_eq(beach.amount(B.Good.FOOD), there + 3, "what there was no room for")
	check(Hauling.needs_a_storehouse(sim), "nothing says that a storehouse is wanted")


func test_moving_stops_when_the_storehouses_are_full() -> void:
	var sim := _colony()
	var beach := sim.buildings[0]
	beach.add(B.Good.FOOD, 250)
	var near := _finished_storehouse(sim, sim.map.landing - Vector2i(5, 0))
	var far := _finished_storehouse(sim, sim.map.landing - Vector2i(14, 0))
	_staff(sim, beach, 10)
	_run(sim, 1)
	check(near.amount(B.Good.FOOD) > 0 and far.amount(B.Good.FOOD) == 0, "the closest should fill first")
	_run_until(sim, func() -> bool: return sim.idle_count() == 100, 200)
	check_eq(near.amount(B.Good.FOOD), 200, "barrels in the near one")
	check_eq(far.amount(B.Good.FOOD), 200, "barrels in the far one")
	check_eq(beach.amount(B.Good.FOOD), B.START_FOOD + 250 - 400, "barrels there was no room for")
	check(not Crews.needs_people(sim, beach), "it asks for people when there is no room")
	check_eq(sim.total_on_ground(B.Good.FOOD), 0, "barrels dropped on the way")


func test_people_can_be_called_off_moving() -> void:
	var sim := _colony()
	var beach := sim.buildings[0]
	_finished_storehouse(sim, sim.map.landing - Vector2i(6, 0))
	_staff(sim, beach, 10)
	_run(sim, 0.4)
	check_eq(_send(sim, beach, []), "", "calling them off")
	_run(sim, 1)
	var left := beach.amount(B.Good.FOOD)
	check(left > 0 and left < B.START_FOOD, "%d barrels left when they were called off" % left)
	_run(sim, 4)
	check_eq(beach.amount(B.Good.FOOD), left, "barrels left after four more days")
	check_eq(_everywhere(sim, B.Good.FOOD), B.START_FOOD, "food lost or made")
	check_eq(sim.total_on_ground(B.Good.FOOD), 0, "food dropped on the way")


func test_a_tree_gives_its_timber_bit_by_bit() -> void:
	var sim := _colony()
	var camp := _camp(sim, sim.map.landing - Vector2i(10, 0))
	_mark(sim, camp)
	_staff(sim, camp, 1)
	_run_until(sim, func() -> bool: return camp.amount(B.Good.TIMBER) > 0, 10)
	check(camp.amount(B.Good.TIMBER) > 0 and sim.trees_felled == 0, "the first load should come before the tree falls")
	_run_until(sim, func() -> bool: return sim.trees_felled == 1, 60)
	check_eq(sim.trees_felled, 1, "trees felled")
	check(absi(sim.loads_cut - B.TIMBER_PER_TREE) <= 2, "%d loads from one tree" % sim.loads_cut)
	_run(sim, 20)
	check_eq(_everywhere(sim, B.Good.TIMBER), sim.loads_cut, "timber lost or made")


func test_timber_already_on_a_site_is_used_there() -> void:
	var sim := _colony()
	var camp := _camp(sim, sim.map.landing - Vector2i(12, 0))
	var spot := _place(sim, sim.map.landing - Vector2i(6, 0)).cell
	sim.apply_command({"type": "cancel_building", "id": sim.buildings[2].id})
	Hauling.add_pile(sim, spot, B.Good.TIMBER, 7)
	Hauling.add_pile(sim, spot + Vector2i(1, 1), B.Good.TIMBER, 50)
	_staff(sim, camp, 5)
	for i in 30:
		sim.tick()
	var doing := Crews.work_under_way(sim, camp)  # They want an axe first.
	check_eq(doing["carrying"] + doing["fetching tools"], 5, "people off to fetch axes and logs")
	var store := _place_at(sim, Defs.STOREHOUSE, spot)
	check_eq(store.delivered, 40, "timber used where it lay")
	for key in sim.piles:
		check(not store.rect().has_point(Vector2i(key.x, key.y)), "timber left in the way")
	_run(sim, 25)
	check_eq(store.delivered, 40, "timber on site later")
	check_eq(_everywhere(sim, B.Good.TIMBER), 57 + sim.loads_cut, "the rest, and what they cut since")


func test_buildings_need_good_ground() -> void:
	var sim := _colony()
	check(Construction.placement_problem(sim, Defs.STOREHOUSE, sim.map.landing) != "", "on the landing place")
	check(Construction.placement_problem(sim, Defs.STOREHOUSE, Vector2i(WorldMap.SIZE - 3, 10)) != "", "in the sea")
	check(Construction.placement_problem(sim, Defs.STOREHOUSE, Vector2i(-1, 10)) != "", "off the map")
	check(Construction.placement_problem(sim, Defs.LANDING, Vector2i(5, 5)) != "", "a second landing place")


func test_cancelling_a_site() -> void:
	var sim := _colony()
	var camp := _camp(sim, sim.map.landing - Vector2i(12, 0), 30)
	var store := _place(sim, sim.map.landing - Vector2i(6, 0))
	_staff(sim, store, 40)
	_run_until(sim, func() -> bool: return store.delivered >= 10, 40)
	check(store.delivered >= 10, "no timber reached the site")
	check_eq(sim.apply_command({"type": "cancel_building", "id": store.id}), "", "cancelling")
	# Its people carry the lumber off before they go.
	check(not sim.workers_at(store.id).is_empty(), "nobody is left to clear it")
	_run_until(sim, func() -> bool: return sim.buildings.size() == 2, 10)
	_run(sim, 1)
	check_eq(sim.buildings.size(), 2, "buildings left")
	check_eq(sim.idle_count(), 100, "idle afterwards")
	check_eq(camp.amount(B.Good.TIMBER) + sim.buildings[0].amount(B.Good.TIMBER), 30, "timber lost or made")
	check(
		sim.apply_command({"type": "cancel_building", "id": sim.buildings[0].id}) != "",
		"the landing place can't be cancelled"
	)


func test_cancelling_a_camp_spares_its_trees() -> void:
	var sim := _colony()
	var camp := _place(sim, sim.map.landing - Vector2i(10, 0), Defs.LUMBER_CAMP)
	_mark(sim, camp)
	sim.apply_command({"type": "cancel_building", "id": camp.id})
	check_eq(sim.map.marked.size(), 0, "marks left behind")


func test_goods_dropped_on_a_site_are_not_built_over() -> void:
	var sim := _colony()
	var store := _place(sim, sim.map.landing - Vector2i(6, 0))
	_supply(sim, store)
	store.work = int(store.def()["work"]) - 400
	_staff(sim, store, 40)
	_run_until(sim, func() -> bool: return Crews.work_under_way(sim, store)["building"] > 0, 5)
	Hauling.add_pile(sim, store.cell, B.Good.FOOD, 3)
	_run_until(sim, func() -> bool: return store.done, 10)
	check(store.done, "not finished")
	check_eq(_everywhere(sim, B.Good.FOOD), B.START_FOOD + 3, "food")
	for key in sim.piles:
		check(sim.map.is_walkable(Vector2i(key.x, key.y)), "goods are shut in under the building")


func test_finishing_a_building_traps_nobody() -> void:
	for seed_value in 10:
		var sim := _colony(seed_value)
		var store := _place(sim, sim.map.landing - Vector2i(4, 0))
		_supply(sim, store)
		_staff(sim, store, 40)
		_run_until(sim, func() -> bool: return store.done, 40)
		check(store.done, "seed %d: not finished" % seed_value)
		for day in 5:
			_run(sim, 1)
			for settler in sim.settlers:
				if not sim.map.is_walkable(settler.cell()):
					check(false, "seed %d: %s is stuck in a wall" % [seed_value, settler.name])


func test_buildings_are_numbered() -> void:
	var sim := _colony()
	var near := sim.map.landing - Vector2i(8, 0)
	var titles: Array[String] = []
	for i in 3:
		titles.append(_place(sim, near, Defs.BUNKHOUSE).title())
	check_eq(titles, ["Bunkhouse", "Bunkhouse 2", "Bunkhouse 3"] as Array[String], "titles")


# --- Food --------------------------------------------------------------------


## A kitchen that is built, with nobody at it, this many meals ready and plenty
## of wood.
func _kitchen(sim: Colony, near: Vector2i, meals := 0, wood := 500) -> Building:
	var fire := _place(sim, near, Defs.COOK_FIRE)
	sim.apply_command({"type": "dev_finish", "id": fire.id})
	fire.cooked = meals * B.MEAL
	fire.add(B.Good.TIMBER, wood - fire.amount(B.Good.TIMBER))
	return fire


## Takes away all the food that isn't at a kitchen.
func _empty_the_stores(sim: Colony) -> void:
	for building in sim.buildings:
		if building.is_food_store():
			for good in B.FOODS:
				building.add(good, -building.amount(good))


## How many people have eaten in the last so many days.
func _fed_lately(sim: Colony, days: float) -> int:
	return sim.settlers.filter(func(each: Settler) -> bool:
		return each.since_meal < days * B.TICKS_PER_DAY
	).size()


## Every barrel there has been, whatever became of it.
func _barrels(sim: Colony) -> int:
	return _everywhere(sim, B.Good.FOOD) + _everywhere(sim, B.Good.CATCH) + sim.barrels_cooked + sim.barrels_gone_bad + sim.catch_gone_bad + sim.barrels_eaten_cold


func test_hard_work_takes_twice_the_food() -> void:
	var sim := _hungry_colony()
	_empty_the_stores(sim)
	var store := _place(sim, sim.map.landing - Vector2i(6, 0))
	_supply(sim, store)
	store.work = -int(store.def()["work"])  # So that it lasts long enough.
	_staff(sim, store, 30)
	var nobody: Array[int] = []
	var guess := Construction.food_to_build(sim, store, nobody)
	for settler in sim.settlers:
		settler.burned = 0
		settler.since_meal = 0
	_run(sim, 10)
	var builder := sim.settler_by_id(sim.workers_at(store.id)[0])
	var idler := sim.settler_by_id(sim.workers_at(0)[0])
	check_eq(idler.effort(), 1.0, "effort of someone idle")
	check(builder.effort() > 1.95, "effort of a builder %.2f" % builder.effort())
	check(builder.portion(B.Ration.FULL) > idler.portion(B.Ration.FULL) * 1.5, "a builder should eat about twice as much")
	_run(sim, 3)  # Any longer without food and they would weaken.
	# What the window says the work costs is what it does cost.
	guess -= Construction.food_to_build(sim, store, nobody)
	var extra := 0
	for id in sim.workers_at(store.id):
		extra += sim.settler_by_id(id).burned - sim.settler_by_id(id).since_meal
	var spent := extra / float(B.BARREL)
	check(guess > 3.0 and absf(guess - spent) < 1.2, "guessed %.1f barrels, spent %.1f" % [guess, spent])


func test_people_eat_when_they_are_hungry() -> void:
	var sim := _hungry_colony(5)
	var fire := _kitchen(sim, sim.map.landing - Vector2i(6, 0), 600)
	var camp := _camp(sim, sim.map.landing - Vector2i(14, 0))
	_mark(sim, camp)
	_staff(sim, camp, 5)
	var team := sim.workers_at(camp.id)
	var most_away := 0
	var fellings := 0
	for i in 30 * B.TICKS_PER_DAY:
		sim.tick()
		var eating := sim.settlers.filter(func(each: Settler) -> bool: return each.task == Settler.Task.EAT).size()
		most_away = maxi(most_away, eating)
		fellings += int(Crews.work_under_way(sim, camp)["felling trees"] > 0) if i > B.TICKS_PER_DAY else 0
	check(most_away > 0 and most_away < 35, "%d people went to eat at once" % most_away)
	check_eq(sim.workers_at(camp.id), team, "people at the camp")
	check(fellings > 27 * B.TICKS_PER_DAY, "nobody was felling for %.1f days" % (29 - fellings / float(B.TICKS_PER_DAY)))
	check_eq(Food.count_hungry(sim), 0, "people hungry with plenty to eat")
	check_eq(_fed_lately(sim, 12), 100, "people who have eaten lately")
	# Hard work brings them back twice as often.
	for id in team:
		check(sim.settler_by_id(id).since_meal < 7 * B.TICKS_PER_DAY, "a woodcutter last ate %.1f days ago" % (sim.settler_by_id(id).since_meal / float(B.TICKS_PER_DAY)))
	var eaten := 600 - fire.cooked / float(B.MEAL)
	check(eaten > 350 and eaten < 480, "ate %.0f meals in a month" % eaten)


func test_people_work_on_when_there_is_nothing_to_eat() -> void:
	var sim := _hungry_colony()
	_empty_the_stores(sim)
	_kitchen(sim, sim.map.landing - Vector2i(6, 0))
	var camp := _camp(sim, sim.map.landing - Vector2i(14, 0))
	_mark(sim, camp)
	_staff(sim, camp, 5)
	_run(sim, 9)
	check_eq(Crews.work_under_way(sim, camp)["eating"], 0, "people at a kitchen with no meals")
	check(Crews.work_under_way(sim, camp)["felling trees"] + Crews.work_under_way(sim, camp)["carrying"] >= 4, "they stopped work: %s" % Crews.work_under_way(sim, camp))


func test_a_few_meals_feed_a_few_people() -> void:
	var sim := _hungry_colony()
	_empty_the_stores(sim)
	var fire := _kitchen(sim, sim.map.landing - Vector2i(6, 0), 30)
	_run(sim, 12)
	var fed := _fed_lately(sim, 12)
	check(fed >= 18 and fed <= 32, "30 meals fed %d" % fed)
	check(fire.cooked >= 0 and fire.cooked < 2 * B.MEAL, "%d left over" % fire.cooked)
	check(Food.count_hungry(sim) > 0, "the rest aren't hungry")


func test_people_eat_cold_food_without_a_cook_fire() -> void:
	var days: Array[float] = []
	var barrels: Array[int] = []
	for cooks: bool in [false, true]:
		var sim := _hungry_colony()
		if cooks:
			_staff(sim, _kitchen(sim, sim.map.landing - Vector2i(6, 0)), 4)
		days.append(Food.days_of_food(sim))
		_run(sim, 40)
		check_eq(sim.dead.size(), 0, "deaths, with cooks: %s" % cooks)
		check_eq(Food.count_hungry(sim), 0, "hungry, with cooks: %s" % cooks)
		check_eq(_barrels(sim), B.START_FOOD, "barrels, with cooks: %s" % cooks)
		check((sim.barrels_eaten_cold == 0) == cooks, "%d barrels eaten cold, with cooks: %s" % [sim.barrels_eaten_cold, cooks])
		barrels.append(sim.barrels_eaten_cold + sim.barrels_cooked)
	check(absf(days[1] / days[0] - 1.4) < 0.03, "food said to last %s days" % [days])
	check(barrels[0] > 65 and barrels[0] > barrels[1], "barrels used: %s" % [barrels])


func test_cold_food_is_for_when_the_cooks_cannot_manage() -> void:
	# With no firewood they can't cook, and nobody goes hungry for it.
	var sim := _hungry_colony()
	var fire := _kitchen(sim, sim.map.landing - Vector2i(6, 0), 0, 0)
	_staff(sim, fire, 4)
	_run(sim, 20)
	check(Kitchens.lacks_wood(sim, fire), "they found firewood somewhere")
	check_eq(Food.count_hungry(sim), 0, "hungry with barrels in store")
	check(sim.barrels_eaten_cold > 20, "%d barrels eaten cold" % sim.barrels_eaten_cold)

	# Seed corn is left alone, and fishing or trade isn't raided on the way in.
	_empty_the_stores(sim)
	sim.buildings[0].opened = 0
	sim.apply_command({"type": "dev_stock", "good": B.Good.SEED, "count": 5})
	_run(sim, 20)
	check_eq(sim.total_stored(B.Good.SEED), 5, "seed corn")
	check(Food.count_hungry(sim) > 80, "they ate something")


## People sent far from any food take some along, and eat it where they work.
func test_far_off_they_eat_what_they_brought() -> void:
	var sim := _hungry_colony()
	sim.apply_command({"type": "dev_stock", "good": B.Good.TIMBER, "count": 100})
	var near := _place(sim, sim.map.landing - Vector2i(6, 0), Defs.BUNKHOUSE)
	check(not Food.is_far_from_food(sim, near), "it is by the landing place")
	sim.apply_command({"type": "cancel_building", "id": near.id})
	var at := Colony.NOWHERE
	sim.apply_command({"type": "dev_reveal"})
	for cell in WorldMap.cells_in(Rect2i(sim.map.landing, Vector2i.ONE).grow(40)):
		var gap := WorldMap.distance(cell, sim.map.landing)
		if gap > 25.0 and (at == Colony.NOWHERE or gap < WorldMap.distance(at, sim.map.landing)) and Construction.placement_problem(sim, Defs.BUNKHOUSE, cell) == "":
			at = cell
	check(at != Colony.NOWHERE, "there is room far off")
	var far := _place_at(sim, Defs.BUNKHOUSE, at)
	_staff(sim, far, 8)
	_supply(sim, far)
	check(Food.is_far_from_food(sim, far), "there is nothing to eat near it")
	var crew := sim.workers_at(far.id)
	_run_until(sim, func() -> bool: return crew.all(func(id: int) -> bool: return sim.settler_by_id(id).packed > 0), 2)
	check(crew.all(func(id: int) -> bool: return sim.settler_by_id(id).packed == B.PACKS), "they take food along")
	var saved := Colony.new()
	saved.from_dict(JSON.parse_string(JSON.stringify(sim.to_dict())))
	check_eq(saved.settler_by_id(crew[0]).packed, B.PACKS, "saved with it")
	var eats_there := 0
	var went_home := 0
	for i in 12 * B.TICKS_PER_DAY:
		sim.tick()
		for id in crew:
			var each := sim.settler_by_id(id)
			eats_there += int(each.meal == 1 and WorldMap.distance(each.cell(), far.cell) < 12.0)
			went_home += int(each.meal == 1 and WorldMap.distance(each.cell(), far.cell) >= 12.0)
	check(eats_there >= 12 and went_home <= 2, "%d meals there, and %d after walking back" % [eats_there, went_home])

	# Once they have no work there, they eat what is left before anything else.
	var one := sim.settler_by_id(crew[0])
	one.packed = 100
	_free(sim, [one.id])
	one.burned = B.EAT_AFTER
	Food.go_to_eat(sim, one)
	check_eq(one.packed, 0, "what is left of it")


func test_people_use_the_closest_kitchen_with_food() -> void:
	var sim := _hungry_colony()
	var near := _kitchen(sim, sim.map.landing - Vector2i(4, 0), 20)
	var far := _kitchen(sim, sim.map.landing - Vector2i(14, 0), 300)
	_run(sim, 13)
	check_eq(_fed_lately(sim, 12), 100, "people fed between two kitchens")
	check(near.cooked < 2 * B.MEAL, "the near kitchen has %d left" % near.cooked)
	check(far.cooked < 240 * B.MEAL, "nobody went on to the far kitchen")


func test_rations_make_food_last() -> void:
	var eaten: Array[float] = []
	var hungry: Array[int] = []
	var morale: Array[int] = []
	for cut: bool in [false, true]:
		var sim := _hungry_colony()
		var fire := _kitchen(sim, sim.map.landing - Vector2i(6, 0), 2000)
		if cut:
			check(sim.apply_command({"type": "cut_rations", "on": true}).contains("storehouse"), "rations were cut with no storehouse")
		_finished_storehouse(sim, sim.map.landing - Vector2i(14, 0))
		check_eq(sim.apply_command({"type": "cut_rations", "on": cut}), "", "setting rations")
		var lasts := Food.days_of_meals(sim)
		_run(sim, 45)
		eaten.append(2000 - fire.cooked / float(B.MEAL))
		hungry.append(Food.count_hungry(sim))
		morale.append(_average(sim))
		var guess := 2000.0 / lasts * 45
		check(absf(guess - eaten.back()) < guess * 0.25, "said they would eat %.0f, and ate %.0f" % [guess, eaten.back()])
	check(eaten[1] < eaten[0] * 0.9, "ate %s" % [eaten])
	check_eq(hungry[0], 0, "hungry on full rations")
	check(hungry[1] > 30, "hungry on each ration: %s" % [hungry])
	check(morale[0] > morale[1] + 5, "morale on each ration: %s" % [morale])


func test_idle_people_gather_at_the_storehouses() -> void:
	var sim := _colony()
	var near := func(cell: Vector2i) -> int:
		return sim.settlers.filter(func(settler: Settler) -> bool:
			return settler.site == 0 and WorldMap.distance(settler.cell(), cell) < 9.0
		).size()
	_run(sim, 8)
	check(near.call(sim.map.landing) > 95, "only %d wait at the landing place" % near.call(sim.map.landing))

	var stores: Array[Building] = []
	for spot: Vector2i in [Vector2i(14, 12), Vector2i(14, -12), Vector2i(26, 0)]:
		stores.append(_finished_storehouse(sim, sim.map.landing - spot))
		_run(sim, 14)
		for store in stores:
			var here: int = sim.settlers.filter(func(each: Settler) -> bool:
				return each.gathers_at == store.id and WorldMap.distance(each.cell(), store.cell) < 9.0
			).size()
			var share := 100.0 / stores.size()
			check(absf(here - share) < 15.0, "%d of %d gather at %s" % [here, 100, store.title()])

	# They stay put when others come and go.
	var camp := _camp(sim, sim.map.landing - Vector2i(8, 0))
	_mark(sim, camp)
	var before := {}
	for settler in sim.settlers:
		before[settler.id] = settler.gathers_at
	_staff(sim, camp, 3)
	_run(sim, 8)
	var moved := 0
	for settler in sim.settlers:
		moved += int(settler.site == 0 and settler.gathers_at != before[settler.id])
	check(moved <= 3, "%d people changed storehouse because three got jobs" % moved)


func test_cooks_fetch_and_cook() -> void:
	var sim := _hungry_colony()
	var fire := _kitchen(sim, sim.map.landing - Vector2i(6, 0))
	check(Crews.needs_people(sim, fire), "a kitchen with nobody should ask for cooks")
	_staff(sim, fire, 4)
	_run(sim, 9)
	check(Food.meals_ready(sim) > 42, "only %d meals after nine days" % Food.meals_ready(sim))
	for i in 20 * B.TICKS_PER_DAY:
		sim.tick()
		if fire.amount(B.Good.FOOD) > 12:
			check(false, "the kitchen holds too much")
			break
	check(fire.cooked < (B.MOST_MEALS + B.MEALS_PER_BARREL) * B.MEAL, "cooked more than there is room for")
	check(Food.meals_ready(sim) >= B.MOST_MEALS - 20, "stopped cooking at %d" % Food.meals_ready(sim))
	check_eq(_barrels(sim), B.START_FOOD, "barrels")
	check_eq(sim.workers_at(fire.id).size(), 4, "cooks")


## A fishing stage that is built, at the spot nearest the landing place.
func _dock(sim: Colony) -> Building:
	var dock := _place(sim, sim.map.landing, Defs.FISHING_STAGE)
	sim.apply_command({"type": "dev_finish", "id": dock.id})
	return dock


func test_there_are_fishing_spots_on_every_shore() -> void:
	for seed_value in 30:
		var sim := _colony(seed_value)
		var spots := sim.map.fish.keys()
		check(spots.size() >= 4, "map %d has %d spots" % [seed_value, spots.size()])
		var near := spots.any(func(cell: Vector2i) -> bool: return WorldMap.distance(cell, sim.map.landing) <= B.FIRST_SPOT.y)
		check(near, "map %d has no spot near the landing place" % seed_value)
		var close := spots.filter(func(cell: Vector2i) -> bool:
			return WorldMap.distance(cell, sim.map.landing) <= B.NEAR_SHORE
		).size()
		check(close >= 3 and close <= B.NEAR_SPOTS, "map %d has %d spots within reach" % [seed_value, close])
		check(spots.size() - close >= 3, "map %d has %d spots further off" % [seed_value, spots.size() - close])
		for cell: Vector2i in spots:
			check(sim.map.is_water(cell), "map %d: a spot on land" % seed_value)
			for other: Vector2i in spots:
				check(cell == other or WorldMap.distance(cell, other) >= B.SPOTS_APART, "map %d: spots too close" % seed_value)
		for cell in WorldMap.cells_in(WHOLE_MAP):
			if Construction.placement_problem(sim, Defs.FISHING_STAGE, cell) == "":
				var spot := Construction.plan_building(sim, Defs.FISHING_STAGE, cell).spot
				check(WorldMap.distance(spot, cell) < 6.0, "a stage at %s fishing at %s" % [cell, spot])


func test_fishing() -> void:
	var sim := _colony()
	check(Construction.placement_problem(sim, Defs.FISHING_STAGE, sim.map.landing - Vector2i(8, 0)) != "", "fishing inland")
	var dock := _dock(sim)
	_staff(sim, dock, 6)
	_run(sim, 30)
	var caught := sim.barrels_caught
	# It has to bring in clearly more than the fishers eat.
	var eaten := 6 * 30 * B.TICKS_PER_DAY / float(B.BARREL)
	check(caught > eaten * 4.0, "caught %d and ate %.1f" % [caught, eaten])
	check_eq(_barrels(sim), B.START_FOOD + caught, "barrels")

	# With nowhere better, the catch goes to the landing place.
	check(sim.buildings[0].amount(B.Good.CATCH) + sim.catch_gone_bad > caught - 7, "the catch isn't at the landing place")
	check(dock.amount(B.Good.CATCH) < 6, "the catch is piling up on the stage")

	# With a storehouse, it goes there instead, until that is full.
	var store := _place(sim, sim.map.landing - Vector2i(5, 0))
	sim.apply_command({"type": "dev_finish", "id": store.id})
	_run(sim, 10)
	check(store.food() >= 3, "only %d barrels in the storehouse" % store.food())
	store.add(B.Good.FOOD, store.room())
	var beach := sim.buildings[0].food()
	_run(sim, 10)
	check_eq(store.slots_taken(), 200, "barrels in a full storehouse")
	check(sim.buildings[0].food() > beach, "a full storehouse stopped the fishing")


func test_fishing_too_hard_empties_a_spot() -> void:
	var left: Array[float] = []
	var caught: Array[int] = []
	for count: int in [2, 6]:
		var sim := _colony()
		sim.tick_count = 79 * B.TICKS_PER_DAY  # 1 August, when the sturgeon have gone.
		var dock := _dock(sim)
		_staff(sim, dock, count)
		check_eq(Fishing.fish_left(sim, dock), 1.0, "fish at first")
		sim.map.fish[dock.spot] = 8 * B.FISH  # As if it had been fished for a while.
		_run(sim, 100)
		left.append(Fishing.fish_left(sim, dock))
		caught.append(sim.barrels_caught)
		var told := sim.news.any(func(item: Dictionary) -> bool: return item["kind"] == "fished_out")
		check_eq(told, count == 6, "whether %d people fished it out, and were sent home" % count)
		# Leaving a spot alone lets it recover.
		_send(sim, dock, [])
		_run(sim, 250)
		check(Fishing.fish_left(sim, dock) > 0.9, "only %.2f back after a rest" % Fishing.fish_left(sim, dock))
	check(left[0] > 0.4, "two people left %.2f" % left[0])
	check(left[1] < left[0], "six people left %.2f, and two %.2f" % [left[1], left[0]])
	check(caught[1] < caught[0] * 5 / 2, "six people caught %d, two caught %d" % [caught[1], caught[0]])


func test_fish_breed_best_when_half_full() -> void:
	var sim := _colony()
	var spot: Vector2i = sim.map.fish.keys()[0]
	var bred: Array[int] = []
	for share: float in [0.0, 0.1, 0.5, 0.9, 1.0]:
		var before := int(B.MOST_FISH * share)
		sim.map.fish[spot] = before
		sim.map.breed_fish()
		bred.append(sim.map.fish[spot] - before)
	check(absi(bred[2] * 7 - B.FISH_A_WEEK) < 50, "half full breeds %d a week" % (bred[2] * 7))
	check(bred[0] > 0 and bred[0] < bred[1] and bred[1] < bred[2] and bred[3] < bred[2], "bred %s" % [bred])
	check_eq(bred[4], 0, "a full spot grew")


func test_cooking_burns_wood() -> void:
	var sim := _colony()
	var fire := _kitchen(sim, sim.map.landing - Vector2i(6, 0), 0, B.START_FIREWOOD)
	_staff(sim, fire, 4)
	_run(sim, 12)
	check_eq(sim.barrels_cooked, B.START_FIREWOOD * B.BARRELS_PER_LOAD, "barrels cooked on the first wood")
	check(Kitchens.lacks_wood(sim, fire), "the kitchen should say it has no wood")
	check_eq(sim.total_stored(B.Good.TIMBER), 0, "firewood counted as timber for building")

	# With a camp, the cooks fetch what they need and no more.
	_camp(sim, sim.map.landing - Vector2i(12, 0), 20)
	_run(sim, 8)
	check(sim.barrels_cooked > 12, "cooked %d barrels" % sim.barrels_cooked)
	check(not Kitchens.lacks_wood(sim, fire), "still no wood")
	check(fire.amount(B.Good.TIMBER) <= B.MOST_FIREWOOD, "too much wood at the fire")
	check_eq(_everywhere(sim, B.Good.TIMBER), 20 + B.START_FIREWOOD + fire.delivered, "timber")
	check_eq(sim.loads_burned, sim.barrels_cooked / B.BARRELS_PER_LOAD, "loads burned")


func test_cooks_only_burn_what_is_not_set_aside() -> void:
	var sim := _colony()
	var fire := _kitchen(sim, sim.map.landing - Vector2i(6, 0), 0, 0)
	var camp := _camp(sim, sim.map.landing - Vector2i(12, 0), 40)
	var store := _place(sim, sim.map.landing - Vector2i(9, 4))
	_staff(sim, fire, 2)
	_run(sim, 4)
	check_eq(Construction.lumber_to_spare(sim), 0, "lumber to spare")
	check_eq(camp.amount(B.Good.TIMBER), 40, "lumber the cooks left alone")
	check(Kitchens.lacks_wood(sim, fire), "the kitchen should say it has no wood")
	check(Construction.is_all_set_aside(sim), "it doesn't know why")
	_staff(sim, store, 40)
	_run_until(sim, func() -> bool: return store.delivered == 40, 30)
	check_eq(store.delivered, 40, "lumber the builders got")
	camp.add(B.Good.TIMBER, 5)
	_run(sim, 2)
	check(fire.amount(B.Good.TIMBER) > 0 or sim.loads_burned > 0, "the cooks got no wood")


func test_cooks_only_use_stores() -> void:
	var sim := _colony()
	var fire := _kitchen(sim, sim.map.landing - Vector2i(6, 0))
	sim.apply_command({"type": "dev_stock", "good": B.Good.FOOD, "count": -1000})
	var dock := _dock(sim)
	dock.add(B.Good.CATCH, 9)
	_staff(sim, fire, 4)
	_run(sim, 4)
	check_eq(dock.amount(B.Good.CATCH), 9, "barrels left on the stage")
	check(Kitchens.lacks_food(sim, fire), "the kitchen should say it has no food")


func test_food_spoils() -> void:
	var lost: Array[int] = []
	for place: String in ["beach", "rain", "dry storehouse", "damp storehouse"]:
		var sim := _hungry_colony()
		sim.settlers.clear()
		var food := sim.buildings[0]
		if place == "rain":
			sim.apply_command({"type": "dev_weather", "hold": Weather.Hold.RAIN})
		elif place.ends_with("storehouse"):
			var store := Construction.plan_building(sim, Defs.STOREHOUSE, Vector2i(5, 5))
			store.done = true
			store.damp = B.DAMPEST if place.begins_with("damp") else 0
			store.add(B.Good.FOOD, B.START_FOOD)
			food.stock.clear()
			sim.buildings.append(store)
			food = store
		_run(sim, B.SPOIL_FROM - 0.1)
		check_eq(sim.barrels_gone_bad, 0, "barrels gone bad in the first days, %s" % place)
		_run(sim, 30)
		lost.append(sim.barrels_gone_bad)
		check_eq(food.amount(B.Good.FOOD) + sim.barrels_gone_bad, B.START_FOOD, "barrels, %s" % place)
	check(lost[1] > lost[0] * 1.5, "rain spoiled %d, dry weather %d" % [lost[1], lost[0]])
	check(lost[2] < lost[0] / 6, "a storehouse lost %d, the beach %d" % [lost[2], lost[0]])
	check(lost[3] > lost[2] * 4, "damp ground lost %d, dry ground %d" % [lost[3], lost[2]])


func test_marsh_makes_the_ground_damp() -> void:
	var sim := _colony()
	var driest := 99
	var dampest := -1
	for cell in WorldMap.cells_in(WHOLE_MAP):
		if sim.map.in_bounds(cell + Vector2i(3, 2)) and Construction.placement_problem(sim, Defs.STOREHOUSE, cell) == "":
			var plan := Construction.plan_building(sim, Defs.STOREHOUSE, cell)
			var marsh := 0
			for spot in WorldMap.cells_in(plan.rect().grow(B.DAMP_REACH)):
				if sim.map.in_bounds(spot) and sim.map.terrain_at(spot) == WorldMap.Terrain.MARSH:
					marsh += 1
			check_eq(plan.damp, mini(marsh, B.DAMPEST), "damp at %s" % cell)
			driest = mini(driest, plan.damp)
			dampest = maxi(dampest, plan.damp)
	check_eq(driest, 0, "the driest spot")
	check_eq(dampest, B.DAMPEST, "the dampest spot")


func test_hunger_weakens_then_kills() -> void:
	var sim := _hungry_colony()
	_empty_the_stores(sim)
	_run(sim, 6)
	check_eq(Food.count_hungry(sim), 0, "people hungry after 6 days")
	_run(sim, 11)
	check_eq(Food.count_hungry(sim), 100, "people hungry after 17 days")
	check_eq(sim.dead.size(), 0, "dead after 17 days")
	_run(sim, 13)
	check(sim.settlers[0].is_starving(), "someone who hasn't eaten for 30 days should be starving")
	_run_until(sim, func() -> bool: return sim.dead.size() > 0, 40)
	check(sim.day() > 30 and sim.day() < 60, "the first death was on day %d" % sim.day())
	check_eq(sim.news.back()["kind"], "death", "the news")
	_run(sim, 20)
	check_eq(sim.settlers.size(), 0, "people left")
	check_eq(sim.dead.size(), 100, "people who have died")
	_run(sim, 1)


func _average(sim: Colony) -> int:
	return Morale.average_morale(sim)


func test_food_brings_people_back() -> void:
	var sim := _hungry_colony()
	sim.apply_command({"type": "dev_hunger", "days": 20})
	sim.apply_command({"type": "dev_morale", "percent": 5})
	_kitchen(sim, sim.map.landing - Vector2i(6, 0), 900)
	_run(sim, 45)
	check_eq(Food.count_hungry(sim), 0, "people still hungry")
	check(_average(sim) > 60, "morale after six weeks of hot meals is %d" % _average(sim))
	check_eq(sim.dead.size(), 0, "deaths")


func test_a_death_leaves_no_loose_ends() -> void:
	var sim := _hungry_colony()
	var camp := _camp(sim, sim.map.landing - Vector2i(12, 0), 40)
	var fire := _kitchen(sim, sim.map.landing - Vector2i(6, 6), 300)
	_staff(sim, fire, 4)
	var store := _place(sim, sim.map.landing - Vector2i(6, 0))
	_staff(sim, store, 30)
	var loaded := func() -> bool:
		return sim.workers_at(store.id).filter(func(id: int) -> bool:
			return sim.settler_by_id(id).carrying == B.Good.TIMBER
		).size() > 4
	_run_until(sim, loaded, 10)
	var gone: Array[int] = []
	for id in sim.workers_at(store.id):
		var settler := sim.settler_by_id(id)
		if settler.carrying == B.Good.TIMBER:
			settler.hunger = B.DEAD_AT
			gone.append(id)
	check(gone.size() > 3, "nobody was carrying anything")
	_run(sim, 1)
	check_eq(sim.dead.size(), gone.size(), "people who died")
	for id in gone:
		check_eq(sim.settler_by_id(id), null, "someone who died")
	check_eq(sim.workers_at(store.id).size(), 30, "people at the site, once idle ones have come")
	_run(sim, 12)
	check_eq(_everywhere(sim, B.Good.TIMBER), 540, "timber lost or made")
	check(camp.done, "the camp")


# --- Weather and testing orders ----------------------------------------------


func test_it_rains_about_one_day_in_six() -> void:
	var wet := 0
	var total := 0
	for seed_value in 6:
		var weather := Weather.new()
		var rng := RandomNumberGenerator.new()
		rng.seed = seed_value
		weather.setup(rng)
		var spell := 0
		for i in 400 * B.TICKS_PER_DAY:
			var was_raining := weather.raining
			var warned := weather.rain_coming()
			weather.tick(rng)
			wet += int(weather.raining)
			total += 1
			spell += 1
			if weather.raining != was_raining:
				var limits := B.RAIN_DAYS if was_raining else B.DRY_DAYS
				var days := spell / float(B.TICKS_PER_DAY)
				check(days >= limits.x and days <= limits.y, "a spell of %.1f days" % days)
				check(was_raining or warned, "it rained without warning")
				spell = 0
	var share := wet / float(total)
	check(share > 0.12 and share < 0.21, "it rained %.2f of the time" % share)


func test_rain_slows_building_and_nothing_else() -> void:
	var done := {}
	for hold: Weather.Hold in [Weather.Hold.DRY, Weather.Hold.RAIN]:
		var sim := _colony()
		sim.apply_command({"type": "dev_weather", "hold": Weather.Hold.DRY})
		var camp := _camp(sim, sim.map.landing - Vector2i(12, 0), 20)
		_mark(sim, camp, Rect2i(camp.cell - Vector2i(5, 5), Vector2i(11, 11)))
		_staff(sim, camp, 5)
		var store := _place(sim, sim.map.landing - Vector2i(6, 0))
		_staff(sim, store, 30)
		_supply(sim, store)
		_run_until(sim, func() -> bool: return Crews.work_under_way(sim, store)["building"] > 20, 10)
		_run(sim, 1)
		sim.apply_command({"type": "dev_weather", "hold": hold})
		var before := store.work
		var cut := sim.loads_cut
		_run(sim, 3)
		check(Crews.work_under_way(sim, store)["building"] > 20, "they stopped building")
		done[hold] = [store.work - before, sim.loads_cut - cut]
	var share: float = 100.0 * done[Weather.Hold.RAIN][0] / done[Weather.Hold.DRY][0]
	check(absf(share - B.RAIN_BUILDS) < 3.0, "%.0f%% as much was built in the rain" % share)
	check_eq(done[Weather.Hold.RAIN][1], done[Weather.Hold.DRY][1], "loads cut in the rain")


func test_lumber_is_all_brought_before_building() -> void:
	var sim := _colony()
	sim.buildings[0].add(B.Good.TIMBER, 40)
	var store := _place(sim, sim.map.landing + sim.map.inland() * 14)
	_staff(sim, store, 10)
	var coming := func() -> int: return store.delivered + sim.on_the_way(store, B.Good.TIMBER)
	for i in 20 * B.TICKS_PER_DAY:
		sim.tick()
		if store.work > 0:
			break
	check(store.work > 0, "nothing was built")
	check_eq(coming.call(), 40, "lumber there or on the way when building starts")


func test_holding_the_weather() -> void:
	var sim := _colony(1, true)
	sim.apply_command({"type": "dev_weather", "hold": Weather.Hold.RAIN})
	_run(sim, 30)
	check(sim.weather.raining, "the rain didn't hold")
	sim.apply_command({"type": "dev_weather", "hold": Weather.Hold.NONE})
	check(sim.weather.raining, "letting go shouldn't change the weather")
	_run(sim, 4)
	check(not sim.weather.raining, "the rain never ended")
	sim.apply_command({"type": "dev_bring_rain"})
	check(sim.weather.rain_coming() and not sim.weather.raining, "there should be a warning first")
	_run(sim, 1.1)
	check(sim.weather.raining, "the rain didn't come")


func test_adding_and_taking_away_stores() -> void:
	var sim := _colony()
	var add := func(good: B.Good, count: int) -> String:
		return sim.apply_command({"type": "dev_stock", "good": good, "count": count})
	check_eq(add.call(B.Good.TIMBER, -10), "", "taking timber when there is none")
	check_eq(sim.total_stored(B.Good.TIMBER), 0, "timber after taking what wasn't there")
	var camp := _camp(sim, sim.map.landing - Vector2i(12, 0))
	check_eq(add.call(B.Good.TIMBER, 30), "", "adding timber")
	check_eq(sim.buildings[0].amount(B.Good.TIMBER), 30, "timber at the landing place")
	add.call(B.Good.FOOD, 50)
	check_eq(sim.total_stored(B.Good.FOOD), B.START_FOOD + 50, "food")
	add.call(B.Good.FOOD, -1000)
	check_eq(sim.total_stored(B.Good.FOOD), 0, "food after taking it all")

	# Nothing may be taken that someone is on their way to fetch.
	var store := _place(sim, sim.map.landing - Vector2i(4, 4))
	_staff(sim, store, 40)
	_run_until(sim, func() -> bool: return sim.on_the_way(store, B.Good.TIMBER) >= 10, 3)
	add.call(B.Good.TIMBER, -1000)
	for i in 8 * B.TICKS_PER_DAY:
		sim.tick()
		if sim.buildings[0].amount(B.Good.TIMBER) < 0:
			check(false, "the landing place owes timber")
			break
	check_eq(sim.total_stored(B.Good.TIMBER), 0, "timber left")

	sim.apply_command({"type": "dev_axes", "count": 5})
	check_eq(Tools.total(sim, B.Good.AXE), B.START_AXES + 5, "axes after adding five")
	_mark(sim, camp)
	_staff(sim, camp, 5)
	sim.apply_command({"type": "dev_axes", "count": -100})
	check_eq(Tools.total(sim, B.Good.AXE), 5, "axes left once only those in use remain")


func test_finishing_sites_at_once() -> void:
	var sim := _busy_colony(5)
	var carrying := func() -> bool:
		return sim.buildings.any(func(site: Building) -> bool:
			return not site.done and sim.on_the_way(site, B.Good.TIMBER) > 0
		)
	for site in sim.buildings:  # Their own trees would give them all they need.
		if not site.done:
			_run(sim, 4)
	_run_until(sim, carrying, 20)
	check(carrying.call(), "nobody is bringing timber, so this tests too little")
	var sites := sim.buildings.filter(func(site: Building) -> bool: return not site.done)
	check(sites.size() >= 3, "too few sites to test with")
	var one: Building = sites[0]
	check_eq(sim.apply_command({"type": "dev_finish", "id": one.id}), "", "finishing one")
	check(one.done and not sites[1].done, "it should finish that one only")
	check_eq(sim.apply_command({"type": "dev_finish", "id": 0}), "", "finishing the rest")
	for building in sim.buildings:
		check(building.done, "%s isn't finished" % building.title())
		check(Woodcutting.trees_for(sim, null, building.rect()).is_empty(), "trees under the %s" % building.title())
	_run(sim, 15)
	for building in sim.buildings:
		var timber := building.amount(B.Good.TIMBER)
		var burns := building.job() == Defs.Job.COOK
		check(building.keeps(B.Good.TIMBER) or burns or timber == 0, "timber in the %s" % building.title())
	for settler in sim.settlers:
		check(sim.map.is_walkable(settler.cell()), "%s is stuck in a wall" % settler.name)
	check(sim.apply_command({"type": "dev_finish", "id": 0}) != "", "finished the same sites twice")


# --- Same in, same out -------------------------------------------------------


## Three sites going at once, with people drawn from the idle as they free up.
func _busy_colony(seed_value: int) -> Colony:
	var sim := _colony(seed_value, true)
	var camp := _place(sim, sim.map.landing - Vector2i(24, 0), Defs.LUMBER_CAMP)
	_send(sim, camp, Crews.suggest_workers(sim, camp))
	_mark(sim, camp, Rect2i(sim.map.landing - Vector2i(32, 8), Vector2i(16, 16)))
	for spot: Vector2i in [Vector2i(6, 0), Vector2i(10, 4), Vector2i(10, 8)]:
		var kind: String = [Defs.STOREHOUSE, Defs.BUNKHOUSE, Defs.WELL][spot.y / 4]
		var site := _place(sim, sim.map.landing - spot, kind)
		_send(sim, site, Crews.suggest_workers(sim, site))
	var fire := _place(sim, sim.map.landing - Vector2i(4, 5), Defs.COOK_FIRE)
	_send(sim, fire, Crews.suggest_workers(sim, fire))
	return sim


func test_same_seed_and_orders_give_the_same_result() -> void:
	var first := _busy_colony(5)
	var second := _busy_colony(5)
	_run(first, 50)
	_run(second, 50)
	check(first.buildings.filter(func(each: Building) -> bool: return each.done).size() >= 4, "nothing was finished, so this tests too little")
	check(first.weather.ticks_left > 0, "the weather never changes")
	check(_fed_lately(first, 25) > 20, "nobody ate, so this tests too little")
	check(first.to_json() == second.to_json(), "two identical runs came apart")
	var other := _busy_colony(6)
	_run(other, 50)
	check(first.to_json() != other.to_json(), "different seeds gave the same run")


## A loaded game must carry on exactly as the original would have.
func test_saving_and_loading_changes_nothing() -> void:
	for days: float in [0.0, 3.3, 8.7, 14.2, 21.6, 33.1]:
		var sim := _busy_colony(5)
		_run(sim, days)
		var loaded := Colony.new()
		loaded.from_dict(JSON.parse_string(sim.to_json()))
		check(loaded.to_json() == sim.to_json(), "differs on loading at day %.1f" % days)
		_run(sim, 10)
		_run(loaded, 10)
		check(loaded.to_json() == sim.to_json(), "drifts after loading at day %.1f" % days)


## Several people can cut one tree, if there are no others.
func test_woodcutters_share_a_tree() -> void:
	var sim := _colony()
	var camp := _place(sim, sim.map.landing - Vector2i(12, 4), Defs.LUMBER_CAMP)
	sim.apply_command({"type": "dev_finish", "id": camp.id})
	var trees := WorldMap.cells_in(Rect2i(camp.cell, Vector2i.ONE).grow(8)).filter(func(cell: Vector2i) -> bool: return sim.map.trees.has(cell))
	_mark(sim, camp, Rect2i(trees[0], Vector2i.ONE))
	_staff(sim, camp, 5)
	var most := 0
	for tick in 12 * B.TICKS_PER_DAY:
		sim.tick()
		most = maxi(most, sim.settlers.filter(func(each: Settler) -> bool: return each.is_working() and each.task == Settler.Task.CHOP and each.target == trees[0]).size())
	check(most > 1 and most <= B.FELL_TOGETHER, "%d worked at one tree" % most)
	check(not sim.map.trees.has(trees[0]), "it still stands")
	check(sim.loads_cut >= B.TIMBER_PER_TREE, "only %d loads came off it" % sim.loads_cut)
