extends "res://tests/test_case.gd"

const B := preload("res://scripts/sim/balance.gd")
const Building := preload("res://scripts/sim/building.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Settler := preload("res://scripts/sim/settler.gd")
const Weather := preload("res://scripts/sim/weather.gd")
const WorldMap := preload("res://scripts/sim/world_map.gd")

const WHOLE_MAP := Rect2i(0, 0, WorldMap.SIZE, WorldMap.SIZE)


# --- Helpers -----------------------------------------------------------------


## Unless asked for the real thing, it never rains and nobody needs to eat, so
## that those don't upset the timings.
func _colony(seed_value := 1, real := false) -> Colony:
	var sim := Colony.new()
	sim.setup(seed_value)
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
	var plan := sim.plan_building(kind, cell)
	var workers: Array[int] = []
	for settler in sim.settlers:
		if workers.size() < plan.workers_min() and settler.site == 0:
			if settler.skill == B.Skill.NONE:
				workers.append(settler.id)
	var trees: Array[Vector2i] = []
	if kind == Defs.LUMBER_CAMP:
		trees = sim.trees_for(plan, WHOLE_MAP).slice(0, 1)
	return {
		"type": "place_building", "kind": kind, "cell": cell, "workers": workers, "trees": trees,
	}


## Places a building, then empties it, so a test can choose who is there and
## what they cut.
func _place_at(sim: Colony, kind: String, cell: Vector2i) -> Building:
	check_eq(sim.apply_command(_order(sim, kind, cell)), "", "placing a %s" % kind)
	var building := sim.building_at(cell)
	_send(sim, building, [])
	if kind == Defs.LUMBER_CAMP:
		_mark(sim, building, WHOLE_MAP, false)
	return building


## Places an empty building on the allowed spot closest to `near`.
func _place(sim: Colony, near: Vector2i, kind := Defs.STOREHOUSE) -> Building:
	var cells := WorldMap.cells_in(WHOLE_MAP)
	cells.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		var gap_a := WorldMap.distance(a, near)
		var gap_b := WorldMap.distance(b, near)
		return gap_a < gap_b or (gap_a == gap_b and a < b)
	)
	for cell in cells:
		if sim.placement_problem(kind, cell) == "":
			return _place_at(sim, kind, cell)
	check(false, "no room for a %s" % kind)
	return null


func _clear(sim: Colony, site: Building) -> void:
	for cell in WorldMap.cells_in(site.rect()):
		if sim.map.trees.has(cell):
			sim.map.fell_tree(cell)


## Clears a site and gives it all its timber, so only the building is left.
func _supply(sim: Colony, site: Building) -> void:
	_clear(sim, site)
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


## All goods of a kind, wherever they are, counting timber built into things.
func _everywhere(sim: Colony, good: int) -> int:
	var total := sim.total_stored(good) + sim.total_on_ground(good) + sim.total_carried(good)
	if good == B.Good.TIMBER:
		for building in sim.buildings:
			total += building.delivered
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
	var before := sim.to_json()
	var cell := sim.map.landing - Vector2i(6, 0)
	var order := _order(sim, Defs.STOREHOUSE, cell)
	var team: Array[int] = order["workers"]
	check_eq(team.size(), 10, "people in the order")
	order["workers"] = team.slice(0, 9)
	check(sim.apply_command(order) != "", "a storehouse was started with nine")
	order["workers"] = [] as Array[int]
	check(sim.apply_command(order) != "", "a storehouse was started with nobody")
	check(sim.to_json() == before, "the colony changed after orders that failed")
	order["workers"] = team
	check_eq(sim.apply_command(order), "", "placing it with ten")
	check_eq(sim.workers_at(sim.building_at(cell).id), team, "people at the new site")


func test_a_camp_needs_trees_people_and_axes_before_it_is_placed() -> void:
	var sim := _colony()
	var before := sim.to_json()
	var cell := _place(_colony(), sim.map.landing - Vector2i(10, 0), Defs.LUMBER_CAMP).cell
	var plan := sim.plan_building(Defs.LUMBER_CAMP, cell)
	var team := sim.suggest_workers(plan)
	var trees := sim.trees_for(plan, Rect2i(cell - Vector2i(4, 4), Vector2i(9, 9)))
	check(trees.size() > 5, "too few trees to test with")
	var order := _order(sim, Defs.LUMBER_CAMP, cell)
	for missing: Array in [[team, []], [[], trees], [[], []], [team, [cell]]]:
		order["workers"] = Array(missing[0], TYPE_INT, "", null)
		order["trees"] = Array(missing[1], TYPE_VECTOR2I, "", null)
		check(sim.apply_command(order) != "", "a camp was started with %s" % [missing])
	check(sim.to_json() == before, "the colony changed after orders that failed")

	# With both, the people who lay it out go straight on to those trees.
	order["workers"] = team
	order["trees"] = trees
	check_eq(sim.apply_command(order), "", "placing it with people and trees")
	var camp := sim.building_at(cell)
	check_eq(sim.marked_count(camp.id), trees.size(), "trees marked for it")
	team.sort()
	_run_until(sim, func() -> bool: return sim.trees_felled > 0, 20)
	check(camp.done and sim.trees_felled > 0, "no tree was felled")
	check_eq(sim.workers_at(camp.id), team, "people at the camp once they are cutting")


func test_sending_people_to_a_site() -> void:
	var sim := _colony()
	var store := _place(sim, sim.map.landing - Vector2i(6, 0))
	check(sim.needs_people(store), "an empty site needs people")
	check(_staff(sim, store, 9) != "", "nine is too few for a storehouse")
	check(_staff(sim, store, 16) != "", "sixteen is too many")
	check_eq(sim.workers_at(store.id).size(), 0, "people sent by orders that failed")
	check_eq(_staff(sim, store, 10), "", "ten is enough")
	check(not sim.needs_people(store), "a staffed site needs nobody")
	check_eq(sim.idle_count(), 90, "idle")

	# Sending a list sets exactly who is there.
	var fewer := sim.workers_at(store.id)
	fewer[0] = 99 if not fewer.has(99) else 98
	check_eq(_send(sim, store, fewer), "", "swapping one person")
	check_eq(sim.workers_at(store.id).size(), 10, "people after swapping one")
	check(sim.settler_by_id(fewer[0]).site == store.id, "the new one isn't there")

	# Taking someone from another site moves them.
	var cottage := _place(sim, sim.map.landing - Vector2i(6, 6), Defs.COTTAGE)
	check_eq(_send(sim, cottage, fewer.slice(0, 3)), "", "taking three from the storehouse")
	check_eq(sim.workers_at(store.id).size(), 7, "people left at the storehouse")
	check_eq(sim.workers_at(cottage.id).size(), 3, "people at the cottage")
	check_eq(_send(sim, store, []), "", "sending everyone home")
	check_eq(sim.idle_count(), 97, "idle afterwards")
	check(_send(sim, sim.buildings[0], fewer) != "", "the landing place has no work")


func test_the_likeliest_people_come_first() -> void:
	var sim := _colony()
	var store := _place(sim, sim.map.landing - Vector2i(6, 0))
	var camp := _place(sim, sim.map.landing - Vector2i(10, 0), Defs.LUMBER_CAMP)
	var order := sim.candidates(store)
	check_eq(order.size(), B.START_SETTLERS, "people to choose from")
	var carpenters: int = B.START_SKILLS[B.Skill.CARPENTER]
	var woodsmen: int = B.START_SKILLS[B.Skill.WOODSMAN]
	for i in order.size():
		var expected := B.Skill.NONE
		if i < carpenters:
			expected = B.Skill.CARPENTER
		elif i >= order.size() - woodsmen:
			expected = B.Skill.WOODSMAN
		check_eq(sim.settler_by_id(order[i]).skill, expected, "skill of number %d" % i)
	check_eq(sim.settler_by_id(sim.candidates(camp)[0]).skill, B.Skill.WOODSMAN, "first for a camp")

	# Those already there come before everyone, and those busy elsewhere last.
	var team := order.slice(20, 30)
	_send(sim, store, team)
	check_eq(_sorted(sim.candidates(store).slice(0, 10)), _sorted(team), "first for the storehouse")
	check_eq(_sorted(sim.candidates(camp).slice(-10)), _sorted(team), "last for the camp")


func test_suggestions_leave_busy_people_alone() -> void:
	var sim := _colony()
	var camps: Array[Building] = []
	for i in 5:
		camps.append(_place(sim, sim.map.landing - Vector2i(8, 0), Defs.LUMBER_CAMP))
	var first := sim.suggest_workers(camps[0])
	check_eq(first.size(), 5, "people suggested for a camp")
	_send(sim, camps[0], first)
	for id in first:
		check_eq(sim.settler_by_id(id).skill, B.Skill.WOODSMAN, "skill of who was suggested")
	for i in range(1, 4):
		var next := sim.suggest_workers(camps[i])
		for id in next:
			check_eq(sim.settler_by_id(id).site, 0, "where someone suggested is now")
		_send(sim, camps[i], next)
	check(sim.suggest_workers(camps[4]).is_empty(), "suggested people with no axes left")

	# When hardly anyone is idle, it suggests only those.
	var store := _place(sim, sim.map.landing - Vector2i(6, 6))
	for settler in sim.settlers:
		if settler.site == 0 and sim.idle_count() > 4:
			settler.site = store.id
	sim.axes = 100
	check_eq(sim.suggest_workers(camps[4]).size(), 4, "people suggested with four idle")


func _sorted(ids: Array[int]) -> Array[int]:
	var copy := ids.duplicate()
	copy.sort()
	return copy


func test_carpenters_build_faster() -> void:
	var took: Array[float] = []
	for skilled: bool in [false, true]:
		var sim := _colony()
		var cottage := _place(sim, sim.map.landing - Vector2i(6, 0), Defs.COTTAGE)
		_supply(sim, cottage)
		if skilled:
			_send(sim, cottage, sim.suggest_workers(cottage))
		else:
			_staff(sim, cottage, 5)
		var guess := sim.days_to_build(cottage, sim.workers_at(cottage.id))
		if not skilled:
			check_eq(guess, sim.days_for(cottage, 5), "two ways to work out the same thing")
		_run_until(sim, func() -> bool: return cottage.done, 40)
		took.append(sim.tick_count / float(B.TICKS_PER_DAY))
		check(absf(took.back() - guess) < 3.0, "guessed %.1f days, took %.1f" % [guess, took.back()])
	check(took[1] < took[0] * 0.75, "carpenters %.1f days, others %.1f" % [took[1], took[0]])


# --- Lumber camps ------------------------------------------------------------


func test_a_camp_is_laid_out_and_then_fells_its_trees() -> void:
	var sim := _colony()
	var camp := _place(sim, sim.map.landing - Vector2i(10, 0), Defs.LUMBER_CAMP)
	check(not sim.map.trees.has(camp.cell), "the camp went on top of a tree")
	_staff(sim, camp, 5)
	var team := sim.workers_at(camp.id)
	_mark(sim, camp, Rect2i(camp.cell - Vector2i(4, 4), Vector2i(9, 9)))
	var wanted := sim.marked_count(camp.id)
	var outside := sim.map.trees.size() - wanted
	check(wanted > 5, "too few trees marked to test with")
	while not camp.done and sim.day() < 10:
		sim.tick()
		check(sim.trees_felled == 0, "a tree was felled before the camp was ready")
	check_eq(sim.workers_at(camp.id), team, "people once the camp is ready")
	check(not sim.needs_trees(camp), "a camp with trees asked for more")
	_run_until(sim, func() -> bool: return camp.amount(B.Good.TIMBER) == wanted * 3, 90)
	check_eq(sim.trees_felled, wanted, "trees felled")
	check_eq(sim.map.trees.size(), outside, "trees left alone")
	check_eq(camp.amount(B.Good.TIMBER), wanted * B.TIMBER_PER_TREE, "timber at the camp")
	check_eq(sim.total_on_ground(B.Good.TIMBER), 0, "timber left lying")

	# The same people wait by the camp, and carry on once there is more to cut.
	_run(sim, 6)
	check_eq(sim.workers_at(camp.id), team, "people once the trees are gone")
	check(sim.needs_trees(camp), "a camp with people and no trees should ask for some")
	for id in team:
		var gap := WorldMap.distance(sim.settler_by_id(id).cell(), camp.cell)
		check(gap < 9.0, "someone is waiting %.1f tiles from the camp" % gap)
	var more := Rect2i(camp.cell - Vector2i(8, 8), Vector2i(17, 17))
	_mark(sim, camp, more)
	check(not sim.needs_trees(camp), "still asking for trees")
	_run(sim, 10)
	check(sim.trees_felled > wanted, "nobody went back to cutting")

	# With nobody there, it asks for people.
	_send(sim, camp, [])
	check(sim.needs_people(camp), "a camp with trees and nobody there needs people")
	check(not sim.needs_trees(camp), "an empty camp asked for trees")
	_mark(sim, camp, WHOLE_MAP, false)
	check(not sim.needs_people(camp), "a camp with no trees needs nobody")


func test_woodsmen_fell_faster() -> void:
	var felled: Array[int] = []
	for skilled: bool in [false, true]:
		var sim := _colony()
		var camp := _camp(sim, sim.map.landing - Vector2i(10, 0))
		_mark(sim, camp)
		if skilled:
			_send(sim, camp, sim.suggest_workers(camp))
		else:
			_staff(sim, camp, 5)
		_run(sim, 25)
		felled.append(sim.trees_felled)
	check(felled[1] > felled[0] * 1.2, "woodsmen felled %d, others %d" % [felled[1], felled[0]])


func test_each_camp_cuts_only_its_own_trees() -> void:
	var sim := _colony()
	var first := _camp(sim, sim.map.landing - Vector2i(8, -6))
	var second := _camp(sim, sim.map.landing - Vector2i(8, 6))
	_mark(sim, first, Rect2i(first.cell - Vector2i(5, 3), Vector2i(8, 8)))
	_mark(sim, second, Rect2i(second.cell - Vector2i(5, 3), Vector2i(8, 8)))
	var for_second := sim.marked_count(second.id)
	check(sim.marked_count(first.id) > 0 and for_second > 0, "no trees to test with")
	_staff(sim, first, 5)
	_run(sim, 60)
	check_eq(sim.marked_count(first.id), 0, "trees left for the first camp")
	check_eq(sim.marked_count(second.id), for_second, "trees left for the second camp")


func test_a_camp_cannot_take_another_camps_trees() -> void:
	var sim := _colony()
	var first := _camp(sim, sim.map.landing - Vector2i(8, -6))
	var second := _camp(sim, sim.map.landing - Vector2i(8, 6))
	var woods := Rect2i(second.cell - Vector2i(5, 3), Vector2i(8, 8))
	_mark(sim, second, woods)
	var count := sim.marked_count(second.id)
	check(count > 0, "no trees to test with")
	check(_mark(sim, first, woods).contains("lumber camp 2"), "it should say whose trees they are")
	check_eq(sim.marked_count(first.id), 0, "trees the first camp took")

	# Over a wider area it gets the rest, and can't unmark the other camp's.
	check_eq(_mark(sim, first, woods.grow(3)), "", "marking trees around them")
	check(sim.marked_count(first.id) > 0, "the first camp got no trees at all")
	check_eq(sim.marked_count(second.id), count, "trees the second camp has left")
	_mark(sim, first, WHOLE_MAP, false)
	check_eq(sim.marked_count(second.id), count, "trees after the first camp unmarks its own")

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
	check(near.amount(B.Good.TIMBER) > 0, "nothing was brought in")
	check_eq(far.amount(B.Good.TIMBER), 0, "timber carried past the nearest camp")


func test_axes_limit_the_camps() -> void:
	var sim := _colony()
	var camps: Array[Building] = []
	for i in 5:
		camps.append(_place(sim, sim.map.landing - Vector2i(8, 0), Defs.LUMBER_CAMP))
	for i in 4:
		check_eq(_staff(sim, camps[i], 5), "", "camp %d" % i)
	check_eq(sim.workers_max(camps[4]), 0, "room at a fifth camp")
	check(_staff(sim, camps[4], 1) != "", "a twenty-first axe appeared")
	# Moving people who already have axes is fine.
	check_eq(_send(sim, camps[4], sim.workers_at(camps[0].id)), "", "moving a whole camp")
	check_eq(sim.workers_max(camps[0]), 0, "room at the camp they left")
	check_eq(sim.axes_free(), 0, "axes free")
	check_eq(sim.axes_free(camps[4]), 5, "axes a camp holds itself")
	check_eq(sim.axes_free(camps[0], sim.workers_at(camps[1].id)), 5, "axes people would bring")
	_send(sim, camps[1], [])
	check_eq(sim.axes_free(), 5, "axes free once five come home")


func test_a_lumber_camp_needs_open_ground() -> void:
	var sim := _colony()
	for cell in sim.map.trees:
		if sim.placement_problem(Defs.COTTAGE, cell) == "":
			check(sim.placement_problem(Defs.LUMBER_CAMP, cell) != "", "a camp at %s" % cell)
			return
	check(false, "no tree to test with")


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
	_mark(sim, camp, Rect2i(tree, Vector2i.ONE), false)
	_run(sim, 1)
	check_eq(sim.map.cuts.get(tree, 0), 300, "chopping done so far")
	_mark(sim, camp, Rect2i(tree, Vector2i.ONE))
	var start := sim.tick_count
	_run_until(sim, func() -> bool: return sim.trees_felled > 0, 30)
	check(sim.tick_count - start < B.CHOP_TICKS, "started again from nothing")


## Where the player builds has to matter.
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


func test_people_supply_build_and_fill_a_storehouse() -> void:
	var sim := _colony()
	var camp := _camp(sim, sim.map.landing - Vector2i(12, 0), 40)
	var store := _place(sim, sim.map.landing - Vector2i(6, 0))
	_clear(sim, store)
	_staff(sim, store, 15)
	var started_with := 0
	while not store.done and sim.day() < 60:
		sim.tick()
		if started_with == 0 and store.work > 0:
			started_with = store.delivered
		if store.work > store.work_allowed():
			check(false, "built more than the timber allows")
			break
	check(store.done, "storehouse not finished, stage %d" % sim.stage(store))
	check(started_with > 0 and started_with < 30, "started with %d loads" % started_with)
	check_eq(camp.amount(B.Good.TIMBER), 10, "timber left at the camp")
	check_eq(sim.stage(store), Colony.Stage.STOCK, "stage once it is built")
	check_eq(sim.workers_at(store.id).size(), 15, "people while it is being filled")
	_run_until(sim, func() -> bool: return sim.idle_count() == 100, 30)
	_run(sim, 3)
	check_eq(sim.idle_count(), 100, "idle afterwards")
	check_eq(store.amount(B.Good.FOOD), B.START_FOOD, "food moved off the beach")
	check_eq(_everywhere(sim, B.Good.FOOD), B.START_FOOD, "food lost or made")
	check_eq(_everywhere(sim, B.Good.TIMBER), 40, "timber lost or made")


func test_a_sites_own_people_clear_its_trees() -> void:
	var sim := _colony()
	var spot := Colony.NOWHERE
	for cell in WorldMap.cells_in(WHOLE_MAP):
		var trees := 0
		for under in WorldMap.cells_in(Rect2i(cell, Vector2i(2, 2))):
			trees += int(sim.map.trees.has(under))
		if trees == 4 and sim.placement_problem(Defs.COTTAGE, cell) == "":
			spot = cell
			break
	check(spot != Colony.NOWHERE, "no wooded spot to test with")
	var cottage := _place_at(sim, Defs.COTTAGE, spot)
	check_eq(sim.stage(cottage), Colony.Stage.TREES, "first stage")
	check_eq(sim.marked_count(cottage.id), 4, "trees the site is to clear")
	# No lumber camp anywhere, but its own four trees are all it needs.
	_staff(sim, cottage, 5)
	_run(sim, 60)
	check(cottage.done, "cottage not finished, stage %d" % sim.stage(cottage))
	check_eq(sim.trees_felled, 4, "trees felled")
	check_eq(cottage.delivered, 12, "timber used")
	check_eq(sim.total_on_ground(B.Good.TIMBER), 0, "timber left over")
	check_eq(sim.homes(), 5, "people housed")
	check_eq(sim.idle_count(), 100, "idle afterwards")


func test_a_camp_cannot_take_or_spare_a_sites_trees() -> void:
	var sim := _colony()
	var camp := _camp(sim, sim.map.landing - Vector2i(6, 0))
	_mark(sim, camp)
	var tree: Vector2i = sim.map.trees.keys()[0]
	for cell in sim.map.trees:
		if sim.placement_problem(Defs.COTTAGE, cell) == "":
			tree = cell
			break
	var cottage := _place_at(sim, Defs.COTTAGE, tree)
	var trees := sim.marked_count(cottage.id)
	check(trees > 0, "the site took none of the camp's trees")
	_mark(sim, camp)
	_mark(sim, camp, WHOLE_MAP, false)
	check_eq(sim.marked_count(cottage.id), trees, "the site's trees")
	check_eq(sim.marked_count(camp.id), 0, "the camp's trees")


func test_fetching_never_brings_too_much() -> void:
	for seed_value in 6:
		var sim := _colony(seed_value)
		_camp(sim, sim.map.landing - Vector2i(12, 0), 60)
		var store := _place(sim, sim.map.landing - Vector2i(7, 0))
		_staff(sim, store, 15)
		_run_until(sim, func() -> bool: return store.delivered >= 30, 40)
		_run(sim, 3)
		check_eq(store.delivered, 30, "seed %d: timber on site" % seed_value)
		check_eq(_everywhere(sim, B.Good.TIMBER), 60 + sim.trees_felled * 3, "seed %d: timber" % seed_value)


func test_building_goes_as_far_as_the_timber_allows() -> void:
	var sim := _colony()
	var store := _place(sim, sim.map.landing - Vector2i(6, 0))
	_supply(sim, store)
	_staff(sim, store, 15)
	var total: int = store.def()["work"]

	store.delivered = 0
	_run(sim, 3)
	check_eq(store.work, 0, "work done with no timber")
	check_eq(sim.stage(store), Colony.Stage.TIMBER, "stage with no timber")
	store.delivered = 6
	_run(sim, 8)
	check_eq(store.work, total / 5, "work done with a fifth of the timber")
	check_eq(sim.work_under_way(store)["waiting"], 15, "people waiting")
	store.delivered = 30
	_run(sim, 25)
	check(store.done, "not finished with all the timber")


func test_building_stops_without_enough_people() -> void:
	var sim := _colony()
	var store := _place(sim, sim.map.landing - Vector2i(6, 0))
	_supply(sim, store)
	_staff(sim, store, 10)
	var team := sim.workers_at(store.id)
	_run(sim, 5)
	check(store.work > 0, "ten people did nothing")
	check_eq(sim.people_short(store), 0, "people short with ten there")

	# Take three away for another job, so there are seven.
	var cottage := _place(sim, sim.map.landing - Vector2i(6, 6), Defs.COTTAGE)
	_send(sim, cottage, team.slice(0, 3))
	var before := store.work
	_run(sim, 5)
	check_eq(store.work, before, "work done by seven people")
	check_eq(sim.people_short(store), 3, "people short")
	check(sim.needs_people(store), "the site should ask for people")

	# It picks up again where it left off.
	_send(sim, store, team)
	check(not sim.needs_people(store), "the site is still asking for people")
	_run_until(sim, func() -> bool: return store.done, 60)
	check(store.done, "not finished once everyone was back")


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


func test_a_full_storehouse_takes_no_more_food() -> void:
	var sim := _colony()
	sim.buildings[0].add(B.Good.FOOD, 70)
	var store := _finished_storehouse(sim)
	_run_until(sim, func() -> bool: return sim.idle_count() == 100, 60)
	_run(sim, 3)
	check_eq(store.amount(B.Good.FOOD), int(store.def()["food_capacity"]), "food under cover")
	check_eq(sim.buildings[0].amount(B.Good.FOOD), 50, "food left on the beach")


## A storehouse just built, with its people about to start filling it.
func _finished_storehouse(sim: Colony) -> Building:
	var store := _place(sim, sim.map.landing - Vector2i(6, 0))
	_supply(sim, store)
	store.work = int(store.def()["work"]) - 1
	_staff(sim, store, 15)
	_run_until(sim, func() -> bool: return store.done, 10)
	check(store.done, "storehouse not finished")
	return store


func test_filling_a_storehouse_can_be_stopped() -> void:
	var sim := _colony()
	var store := _finished_storehouse(sim)
	_run(sim, 0.5)
	check_eq(sim.apply_command({"type": "cancel_building", "id": store.id}), "", "stopping")
	check(store.done and sim.buildings.has(store), "the storehouse is gone")
	check_eq(sim.idle_count(), 100, "idle afterwards")
	_run(sim, 4)
	check(sim.buildings[0].amount(B.Good.FOOD) > 0, "they went on filling it")
	check_eq(_everywhere(sim, B.Good.FOOD), B.START_FOOD, "food lost or made")
	check_eq(sim.total_on_ground(B.Good.FOOD), 0, "food dropped on the way")
	check(sim.apply_command({"type": "cancel_building", "id": store.id}) != "", "it was cancelled twice")


func test_timber_already_on_a_site_is_used_there() -> void:
	var sim := _colony()
	var camp := _camp(sim, sim.map.landing - Vector2i(12, 0))
	var spot := _place(sim, sim.map.landing - Vector2i(6, 0)).cell
	sim.apply_command({"type": "cancel_building", "id": sim.buildings[2].id})
	sim._add_pile(spot, B.Good.TIMBER, 7)
	sim._add_pile(spot + Vector2i(1, 1), B.Good.TIMBER, 40)
	_staff(sim, camp, 5)
	for i in 30:
		sim.tick()
	check_eq(sim.work_under_way(camp)["carrying"], 5, "people off to fetch the logs")
	var store := _place_at(sim, Defs.STOREHOUSE, spot)
	check_eq(store.delivered, 30, "timber used where it lay")
	for key in sim.piles:
		check(not store.rect().has_point(Vector2i(key.x, key.y)), "timber left in the way")
	_run(sim, 25)
	check_eq(store.delivered, 30, "timber on site later")
	check_eq(camp.amount(B.Good.TIMBER), 17, "the rest, brought to the camp")


func test_buildings_need_good_ground() -> void:
	var sim := _colony()
	check(sim.placement_problem(Defs.STOREHOUSE, sim.map.landing) != "", "on the landing place")
	check(sim.placement_problem(Defs.STOREHOUSE, Vector2i(46, 10)) != "", "in the sea")
	check(sim.placement_problem(Defs.STOREHOUSE, Vector2i(-1, 10)) != "", "off the map")
	check(sim.placement_problem(Defs.LANDING, Vector2i(5, 5)) != "", "a second landing place")


func test_cancelling_a_site() -> void:
	var sim := _colony()
	var camp := _camp(sim, sim.map.landing - Vector2i(12, 0), 30)
	var store := _place(sim, sim.map.landing - Vector2i(6, 0))
	_clear(sim, store)
	_staff(sim, store, 15)
	_run_until(sim, func() -> bool: return store.delivered >= 10, 40)
	check(store.delivered >= 10, "no timber reached the site")
	check_eq(sim.apply_command({"type": "cancel_building", "id": store.id}), "", "cancelling")
	check_eq(sim.buildings.size(), 2, "buildings left")
	check_eq(sim.idle_count(), 100, "idle afterwards")
	check_eq(_everywhere(sim, B.Good.TIMBER), 30, "timber lost or made")
	# There is nothing to cut, but a camp can still be sent to collect it.
	check_eq(_staff(sim, camp, 5), "", "sending people to collect the timber")
	_run(sim, 25)
	check_eq(camp.amount(B.Good.TIMBER), 30, "timber back at the camp")
	check_eq(sim.workers_at(camp.id).size(), 5, "people at the camp once it is collected")
	check(
		sim.apply_command({"type": "cancel_building", "id": sim.buildings[0].id}) != "",
		"the landing place can't be cancelled"
	)


func test_cancelling_a_wooded_site_spares_its_trees() -> void:
	var sim := _colony()
	for cell in sim.map.trees:
		if sim.placement_problem(Defs.COTTAGE, cell) == "":
			_place_at(sim, Defs.COTTAGE, cell)
			break
	var cottage := sim.buildings[1]
	_staff(sim, cottage, 5)
	_run(sim, 3)
	sim.apply_command({"type": "cancel_building", "id": cottage.id})
	check_eq(sim.map.marked.size(), 0, "marks left behind")
	var felled := sim.trees_felled
	_run(sim, 8)
	check_eq(sim.trees_felled, felled, "trees felled after cancelling")


func test_goods_dropped_on_a_site_are_not_built_over() -> void:
	var sim := _colony()
	var store := _place(sim, sim.map.landing - Vector2i(6, 0))
	_supply(sim, store)
	store.work = int(store.def()["work"]) - 400
	_staff(sim, store, 15)
	_run_until(sim, func() -> bool: return sim.work_under_way(store)["building"] > 0, 5)
	sim._add_pile(store.cell, B.Good.FOOD, 3)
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
		_staff(sim, store, 15)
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
		titles.append(_place(sim, near, Defs.COTTAGE).title())
	check_eq(titles, ["Cottage", "Cottage 2", "Cottage 3"] as Array[String], "titles")


# --- Food --------------------------------------------------------------------


## A kitchen that is built, with nobody at it, and this many meals ready.
func _kitchen(sim: Colony, near: Vector2i, meals := 0) -> Building:
	var fire := _place(sim, near, Defs.COOK_FIRE)
	sim.apply_command({"type": "dev_finish", "id": fire.id})
	fire.cooked = meals * B.MEAL
	return fire


func _ring(sim: Colony) -> String:
	return sim.apply_command({"type": "ring_bell"})


func _run_dinner(sim: Colony) -> void:
	check_eq(_ring(sim), "", "ringing the bell")
	_run_until(sim, func() -> bool: return sim.diners_left() == 0, 10)
	check_eq(sim.diners_left(), 0, "people still waiting for dinner")


## Every barrel there has been, whatever became of it.
func _barrels(sim: Colony) -> int:
	return _everywhere(sim, B.Good.FOOD) + sim.barrels_cooked + sim.barrels_spoiled


func test_hard_work_takes_twice_the_food() -> void:
	var sim := _hungry_colony()
	var store := _place(sim, sim.map.landing - Vector2i(6, 0))
	_supply(sim, store)
	_staff(sim, store, 10)
	var nobody: Array[int] = []
	var guess := sim.food_to_build(store, nobody)
	_run(sim, 10)
	var builder := sim.settler_by_id(sim.workers_at(store.id)[0])
	var idler := sim.settler_by_id(sim.workers_at(0)[0])
	check_eq(idler.effort(), 1.0, "effort of someone idle")
	check(builder.effort() > 1.95, "effort of a builder %.2f" % builder.effort())
	check(builder.appetite() > idler.appetite() * 1.8, "a builder should eat about twice as much")
	_run(sim, 10)
	check_eq(idler.appetite(), int(B.MEAL * 1.5), "the most someone resting can eat at once")
	# What the window says the work costs is what it does cost.
	guess -= sim.food_to_build(store, nobody)
	var extra := 0
	for id in sim.workers_at(store.id):
		extra += sim.settler_by_id(id).burned - sim.settler_by_id(id).since_meal
	var spent := extra / float(B.BARREL)
	check(guess > 3.0 and absf(guess - spent) < 0.8, "guessed %.1f barrels, spent %.1f" % [guess, spent])


func test_dinner() -> void:
	var sim := _hungry_colony()
	check(_ring(sim) != "", "the bell rang with no kitchen")
	var fire := _kitchen(sim, sim.map.landing - Vector2i(6, 0))
	check(_ring(sim) != "", "the bell rang with no meals ready")
	fire.cooked = 200 * B.MEAL
	var camp := _camp(sim, sim.map.landing - Vector2i(14, 0))
	_mark(sim, camp)
	_staff(sim, camp, 5)
	_run(sim, 7)
	var team := sim.workers_at(camp.id)
	var wanted := sim.meals_wanted()
	check(wanted > 130 and wanted < 160, "%d meals wanted after about nine days" % wanted)
	check_eq(_ring(sim), "", "ringing the bell")
	check(_ring(sim) != "", "the bell rang twice for one dinner")
	for i in 40:
		sim.tick()
	check(sim.work_under_way(camp)["at dinner"] + sim.work_under_way(camp)["carrying"] >= 4, "woodcutters ignored the bell")
	var cuts := sim.map.cuts.size()
	check(cuts > 0, "half-cut trees were forgotten")
	_run_until(sim, func() -> bool: return sim.diners_left() == 0, 10)
	check_eq(sim.dinner_fed, 100, "people fed")
	check_eq(sim.dinner_missed, 0, "people who went without")
	check_eq(sim.news.back(), {"kind": "dinner", "fed": 100, "missed": 0}, "the news")
	var eaten := 200 - fire.cooked / float(B.MEAL)
	# They get a little hungrier on the way there.
	check(eaten > wanted - 1 and eaten < wanted + 15, "ate %.1f meals, and wanted %d" % [eaten, wanted])
	for settler in sim.settlers:
		check(settler.hunger < 4 * B.TICKS_PER_DAY, "%s is still hungry" % settler.name)
	_run(sim, 2)
	check_eq(sim.workers_at(camp.id), team, "people at the camp after dinner")
	check(sim.work_under_way(camp)["felling trees"] > 0, "nobody went back to work")


func test_the_last_to_arrive_go_without() -> void:
	var sim := _hungry_colony()
	var fire := _kitchen(sim, sim.map.landing - Vector2i(6, 0), 30)
	_run(sim, 7)
	_run_dinner(sim)
	check(sim.dinner_missed > 50, "%d went without" % sim.dinner_missed)
	check_eq(sim.dinner_fed + sim.dinner_missed, 100, "people accounted for")
	check_eq(fire.cooked, 0, "food left over")
	check_eq(_ring(sim), "No meals are ready yet.", "ringing again at once")


func test_people_wait_while_there_is_food_to_cook() -> void:
	var sim := _hungry_colony()
	var fire := _kitchen(sim, sim.map.landing - Vector2i(6, 0), 5)
	fire.add(B.Good.FOOD, 12)
	_staff(sim, fire, 4)
	_run(sim, 7)
	fire.cooked = 20 * B.MEAL
	_run_dinner(sim)
	check(sim.dinner_missed < 40, "%d went without while there was food to cook" % sim.dinner_missed)
	check(sim.tick_count - sim.last_bell > B.TICKS_PER_DAY, "it should have taken them a while")

	# But not for ever, and not for nothing.
	sim.apply_command({"type": "dev_stock", "good": B.Good.FOOD, "count": -1000})
	_run(sim, 7)
	fire.stock.clear()
	fire.cooked = 5 * B.MEAL
	_run_dinner(sim)
	check(sim.dinner_missed > 80, "%d went without" % sim.dinner_missed)
	check(sim.tick_count - sim.last_bell < 4 * B.TICKS_PER_DAY, "dinner dragged on")


func test_people_use_the_closest_kitchen_with_food() -> void:
	var sim := _hungry_colony()
	var near := _kitchen(sim, sim.map.landing - Vector2i(4, 0), 20)
	var far := _kitchen(sim, sim.map.landing - Vector2i(14, 0), 200)
	_run(sim, 7)
	_run_dinner(sim)
	check_eq(sim.dinner_fed, 100, "people fed between two kitchens")
	check(near.cooked < 2 * B.MEAL, "the near kitchen has %d left" % near.cooked)
	check(far.cooked < 140 * B.MEAL, "nobody went on to the far kitchen")


func test_the_bell_can_ring_by_itself() -> void:
	var sim := _hungry_colony()
	_kitchen(sim, sim.map.landing - Vector2i(6, 0), 900)
	sim.apply_command({"type": "set_bell", "every": 5})
	_run(sim, 23)
	check_eq(sim.news_count, 4, "dinners in 23 days")
	sim.apply_command({"type": "set_bell", "every": 0})
	_run(sim, 10)
	check_eq(sim.news_count, 4, "dinners after going back to ringing by hand")


func test_cooks_fetch_and_cook() -> void:
	var sim := _hungry_colony()
	var fire := _kitchen(sim, sim.map.landing - Vector2i(6, 0))
	check(sim.needs_people(fire), "a kitchen with nobody should ask for cooks")
	_staff(sim, fire, 4)
	_run(sim, 9)
	check(sim.meals_ready() > 60, "only %d meals after nine days" % sim.meals_ready())
	for i in 20 * B.TICKS_PER_DAY:
		sim.tick()
		if fire.amount(B.Good.FOOD) > 12:
			check(false, "the kitchen holds too much")
			break
	check(fire.cooked < (B.MOST_MEALS + B.MEALS_PER_BARREL) * B.MEAL, "cooked more than there is room for")
	check(sim.meals_ready() >= B.MOST_MEALS, "stopped cooking at %d" % sim.meals_ready())
	check_eq(_barrels(sim), B.START_FOOD, "barrels")
	check_eq(sim.workers_at(fire.id).size(), 4, "cooks")


func test_fishing() -> void:
	var sim := _colony()
	check(sim.placement_problem(Defs.FISHING_STAGE, sim.map.landing - Vector2i(8, 0)) != "", "fishing inland")
	var dock := _place(sim, sim.map.landing + Vector2i(0, 6), Defs.FISHING_STAGE)
	sim.apply_command({"type": "dev_finish", "id": dock.id})
	_staff(sim, dock, 6)
	_run(sim, 20)
	var caught := sim.barrels_caught
	# It has to bring in clearly more than the fishers eat.
	var eaten := 6 * 20 * B.TICKS_PER_DAY / float(B.BARREL)
	check(caught > eaten * 4.0, "caught %d and ate %.1f" % [caught, eaten])
	_run(sim, 40)
	check(dock.amount(B.Good.FOOD) <= 20, "the stage holds too much")
	check_eq(_barrels(sim), B.START_FOOD + sim.barrels_caught, "barrels")

	# With a storehouse, they carry the catch to it.
	var store := _place(sim, sim.map.landing - Vector2i(5, 0))
	sim.apply_command({"type": "dev_finish", "id": store.id})
	sim.apply_command({"type": "dev_stock", "good": B.Good.FOOD, "count": -1000})
	dock.add(B.Good.FOOD, 9 - dock.amount(B.Good.FOOD))
	_run(sim, 6)
	check(store.amount(B.Good.FOOD) >= 6, "only %d barrels in the storehouse" % store.amount(B.Good.FOOD))


func test_food_spoils() -> void:
	var lost: Array[int] = []
	for place: String in ["beach", "rain", "dry storehouse", "damp storehouse"]:
		var sim := _hungry_colony()
		sim.settlers.clear()
		var food := sim.buildings[0]
		if place == "rain":
			sim.apply_command({"type": "dev_weather", "hold": Weather.Hold.RAIN})
		elif place.ends_with("storehouse"):
			var store := sim.plan_building(Defs.STOREHOUSE, Vector2i(5, 5))
			store.done = true
			store.damp = B.DAMPEST if place.begins_with("damp") else 0
			store.add(B.Good.FOOD, B.START_FOOD)
			food.stock.clear()
			sim.buildings.append(store)
			food = store
		_run(sim, 30)
		lost.append(sim.barrels_spoiled)
		check_eq(food.amount(B.Good.FOOD) + sim.barrels_spoiled, B.START_FOOD, "barrels, %s" % place)
	check(lost[1] > lost[0] * 1.5, "rain spoiled %d, dry weather %d" % [lost[1], lost[0]])
	check(lost[2] < lost[0] / 6, "a storehouse lost %d, the beach %d" % [lost[2], lost[0]])
	check(lost[3] > lost[2] * 4, "damp ground lost %d, dry ground %d" % [lost[3], lost[2]])


func test_marsh_makes_the_ground_damp() -> void:
	var sim := _colony()
	var driest := 99
	var dampest := -1
	for cell in WorldMap.cells_in(WHOLE_MAP):
		if sim.map.in_bounds(cell + Vector2i(3, 2)) and sim.placement_problem(Defs.STOREHOUSE, cell) == "":
			var plan := sim.plan_building(Defs.STOREHOUSE, cell)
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
	_run(sim, 11)
	check_eq(sim.count_hungry(), 0, "people hungry after 11 days")
	_run(sim, 6)
	check_eq(sim.count_hungry(), 100, "people hungry after 17 days")
	check_eq(sim.dead.size(), 0, "dead after 17 days")
	_run(sim, 13)
	check(sim.settlers[0].is_weak(), "someone who hasn't eaten for 30 days should be weak")
	_run_until(sim, func() -> bool: return sim.dead.size() > 0, 40)
	check(sim.day() > 35 and sim.day() < 60, "the first death was on day %d" % sim.day())
	check_eq(sim.news.back()["kind"], "death", "the news")
	_run(sim, 20)
	check_eq(sim.settlers.size(), 0, "people left")
	check_eq(sim.dead.size(), 100, "people who have died")
	_run(sim, 1)


func test_food_brings_people_back() -> void:
	var sim := _hungry_colony()
	sim.apply_command({"type": "dev_hunger", "days": 20})
	sim.apply_command({"type": "dev_health", "percent": 40})
	_kitchen(sim, sim.map.landing - Vector2i(6, 0), 900)
	for week in 5:
		_run_dinner(sim)
		_run(sim, 7)
	check_eq(sim.count_hungry(), 0, "people still hungry")
	for settler in sim.settlers:
		if settler.health_percent() < 60:
			check(false, "%s is only at %d" % [settler.name, settler.health_percent()])
			break


func test_weak_people_work_at_half_speed() -> void:
	var done: Array[int] = []
	for health: int in [100, 30]:
		var sim := _colony()
		sim.apply_command({"type": "dev_health", "percent": health})
		var store := _place(sim, sim.map.landing - Vector2i(6, 0))
		_supply(sim, store)
		_staff(sim, store, 10)
		_run(sim, 8)
		done.append(store.work)
	check(absf(done[1] / float(done[0]) - 0.5) < 0.05, "weak %d, healthy %d" % [done[1], done[0]])


func test_a_death_leaves_no_loose_ends() -> void:
	var sim := _hungry_colony()
	var camp := _camp(sim, sim.map.landing - Vector2i(12, 0), 40)
	var fire := _kitchen(sim, sim.map.landing - Vector2i(6, 6), 300)
	_staff(sim, fire, 4)
	var store := _place(sim, sim.map.landing - Vector2i(6, 0))
	_clear(sim, store)
	_staff(sim, store, 10)
	_run_until(sim, func() -> bool: return sim.total_carried(B.Good.TIMBER) > 3, 10)
	_ring(sim)
	var gone: Array[int] = []
	for id in sim.workers_at(store.id):
		var settler := sim.settler_by_id(id)
		if settler.carrying == B.Good.TIMBER:
			settler.hunger = B.STARVING_AT
			settler.health = 1
			gone.append(id)
	check(gone.size() > 3, "nobody was carrying anything")
	_run(sim, 1)
	check_eq(sim.dead.size(), gone.size(), "people who died")
	for id in gone:
		check_eq(sim.settler_by_id(id), null, "someone who died")
	check(sim.people_short(store) > 0, "the site should be short of people")
	_run(sim, 12)
	check_eq(sim.diners_left(), 0, "dinner never ended")
	check_eq(_everywhere(sim, B.Good.TIMBER), 40, "timber lost or made")
	check(camp.done, "the camp")

	# If the last person to eat dies on the way, dinner still ends.
	_ring(sim)
	for settler in sim.settlers:
		settler.called = false
	var last := sim.settlers[0]
	last.called = true
	last.hunger = B.STARVING_AT
	last.health = 1
	sim.tick()
	check_eq(sim.news.back()["kind"], "dinner", "the news once the last diner is dead")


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


func test_rain_stops_building_and_nothing_else() -> void:
	var sim := _colony()
	var camp := _camp(sim, sim.map.landing - Vector2i(12, 0), 20)
	_mark(sim, camp, Rect2i(camp.cell - Vector2i(5, 5), Vector2i(11, 11)))
	_staff(sim, camp, 5)
	var store := _place(sim, sim.map.landing - Vector2i(6, 0))
	_clear(sim, store)
	_staff(sim, store, 12)
	var team := sim.workers_at(store.id)
	_run_until(sim, func() -> bool: return store.work > 0, 10)
	sim.apply_command({"type": "dev_weather", "hold": Weather.Hold.RAIN})
	var before := store.work
	var delivered := store.delivered
	var felled := sim.trees_felled
	_run(sim, 6)
	check_eq(store.work, before, "work done in the rain")
	check_eq(sim.work_under_way(store)["building"], 0, "people building in the rain")
	check_eq(sim.workers_at(store.id), team, "people who stayed at the site")
	check(store.delivered > delivered, "nobody fetched timber in the rain")
	check(sim.trees_felled > felled, "nobody cut trees in the rain")

	sim.apply_command({"type": "dev_weather", "hold": Weather.Hold.DRY})
	_run(sim, 2)
	check(store.work > before, "they didn't go back to building")

	# A camp waits for dry weather too.
	sim.apply_command({"type": "dev_weather", "hold": Weather.Hold.RAIN})
	var other := _place(sim, sim.map.landing - Vector2i(8, 8), Defs.LUMBER_CAMP)
	_staff(sim, other, 5)
	_run(sim, 4)
	check_eq(other.work, 0, "work done on a camp in the rain")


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
	check(add.call(B.Good.TIMBER, 10) != "", "timber was added with nowhere to keep it")
	check_eq(add.call(B.Good.TIMBER, -10), "", "taking timber when there is none")
	var camp := _camp(sim, sim.map.landing - Vector2i(12, 0))
	check_eq(add.call(B.Good.TIMBER, 30), "", "adding timber")
	check_eq(camp.amount(B.Good.TIMBER), 30, "timber at the camp")
	add.call(B.Good.FOOD, 50)
	check_eq(sim.total_stored(B.Good.FOOD), B.START_FOOD + 50, "food")
	add.call(B.Good.FOOD, -1000)
	check_eq(sim.total_stored(B.Good.FOOD), 0, "food after taking it all")

	# Nothing may be taken that someone is on their way to fetch.
	var store := _place(sim, sim.map.landing - Vector2i(4, 4))
	_clear(sim, store)
	_staff(sim, store, 15)
	_run_until(sim, func() -> bool: return sim.on_the_way(store, B.Good.TIMBER) >= 10, 3)
	add.call(B.Good.TIMBER, -1000)
	for i in 8 * B.TICKS_PER_DAY:
		sim.tick()
		if camp.amount(B.Good.TIMBER) < 0:
			check(false, "the camp owes timber")
			break
	check_eq(camp.amount(B.Good.TIMBER), 0, "timber left")

	sim.apply_command({"type": "dev_axes", "count": 5})
	check_eq(sim.axes, B.START_AXES + 5, "axes after adding five")
	_mark(sim, camp)
	_staff(sim, camp, 5)
	sim.apply_command({"type": "dev_axes", "count": -100})
	check_eq(sim.axes, 5, "axes left once only those in use remain")


func test_finishing_sites_at_once() -> void:
	var sim := _busy_colony(5)
	var carrying := func() -> bool:
		return sim.buildings.any(func(site: Building) -> bool:
			return not site.done and sim.on_the_way(site, B.Good.TIMBER) > 1
		)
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
		check_eq(sim.trees_on(building), 0, "trees under the %s" % building.title())
	_run(sim, 15)
	for building in sim.buildings:
		var timber := building.amount(B.Good.TIMBER)
		check(building.keeps(B.Good.TIMBER) or timber == 0, "timber in the %s" % building.title())
	for settler in sim.settlers:
		check(sim.map.is_walkable(settler.cell()), "%s is stuck in a wall" % settler.name)
	check(sim.apply_command({"type": "dev_finish", "id": 0}) != "", "finished the same sites twice")


# --- Same in, same out -------------------------------------------------------


## Three sites going at once, with people drawn from the idle as they free up.
func _busy_colony(seed_value: int) -> Colony:
	var sim := _colony(seed_value, true)
	var camp := _place(sim, sim.map.landing - Vector2i(13, 0), Defs.LUMBER_CAMP)
	_send(sim, camp, sim.suggest_workers(camp))
	_mark(sim, camp, Rect2i(sim.map.landing - Vector2i(18, 8), Vector2i(16, 16)))
	for spot: Vector2i in [Vector2i(6, 0), Vector2i(10, 4), Vector2i(10, 8)]:
		var kind := Defs.STOREHOUSE if spot.y == 0 else Defs.COTTAGE
		var site := _place(sim, sim.map.landing - spot, kind)
		_send(sim, site, sim.suggest_workers(site))
	var fire := _place(sim, sim.map.landing - Vector2i(4, 5), Defs.COOK_FIRE)
	_send(sim, fire, sim.suggest_workers(fire))
	sim.apply_command({"type": "set_bell", "every": 8})
	return sim


func test_same_seed_and_orders_give_the_same_result() -> void:
	var first := _busy_colony(5)
	var second := _busy_colony(5)
	_run(first, 40)
	_run(second, 40)
	check(first.homes() > 0, "nothing was finished, so this tests too little")
	check(first.weather.ticks_left > 0, "the weather never changes")
	check(first.news_count > 2, "no dinners, so this tests too little")
	check(first.to_json() == second.to_json(), "two identical runs came apart")
	var other := _busy_colony(6)
	_run(other, 40)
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
