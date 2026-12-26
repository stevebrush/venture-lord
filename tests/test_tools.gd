extends "res://tests/test_colony.gd"
## Axes and fish hooks, and food that goes bad. Shares the helpers of the other colony
## tests, but only runs its own.

const Health := preload("res://scripts/sim/health.gd")
const Tasks := preload("res://scripts/sim/tasks.gd")


func _runs(method_name: String) -> bool:
	return method_name.begins_with("test_tools_") or method_name.begins_with("test_bad_food_")


func _holding(sim: Colony, tool: B.Good) -> int:
	return sim.settlers.filter(func(each: Settler) -> bool: return each.tool == tool).size()


func test_tools_are_fetched_and_brought_back() -> void:
	var sim := _colony()
	check_eq(Tools.total(sim, B.Good.AXE), B.START_AXES, "axes to begin with")
	check_eq(sim.buildings[0].amount(B.Good.AXE), B.START_AXES, "where they are")
	var camp := _camp(sim, sim.map.landing - Vector2i(12, 0))
	_mark(sim, camp)
	_staff(sim, camp, 5)
	check_eq(Tools.spare(sim, B.Good.AXE), B.START_AXES - 5, "axes to spare as soon as they are sent")
	var began := sim.trees_felled + sim.loads_cut
	for i in 3 * B.TICKS_PER_DAY:
		sim.tick()
		for settler in sim.settlers:
			if settler.task == Settler.Task.CHOP and settler.tool != B.Good.AXE:
				check(false, "%s is felling with bare hands" % settler.name)
		if Tools.total(sim, B.Good.AXE) != B.START_AXES:
			check(false, "%d axes at tick %d" % [Tools.total(sim, B.Good.AXE), i])
			break
	check_eq(_holding(sim, B.Good.AXE), 5, "people with an axe")
	check_eq(sim.buildings[0].amount(B.Good.AXE), B.START_AXES - 5, "axes left at the landing place")
	_run(sim, 4)
	check(sim.loads_cut > began, "nothing was cut")

	# Once there is a storehouse, that is where they go back to.
	var store := _place(sim, sim.map.landing - Vector2i(9, 4))
	sim.apply_command({"type": "dev_finish", "id": store.id})
	_free(sim, sim.workers_at(camp.id))
	_run_until(sim, func() -> bool: return store.amount(B.Good.AXE) == 5, 6)
	check_eq(store.amount(B.Good.AXE), 5, "axes back in the storehouse")
	check_eq(_holding(sim, B.Good.AXE), 0, "people still holding one")
	check_eq(Tools.spare(sim, B.Good.AXE), B.START_AXES, "axes to spare again")


## The way to the landing place and back is long, so they take what they need the first time.
func test_tools_are_fetched_before_building() -> void:
	var sim := _colony()
	var camp := _place(sim, sim.map.landing + sim.map.inland() * 14, Defs.LUMBER_CAMP)
	_staff(sim, camp, 5)
	_run_until(sim, func() -> bool: return camp.work > 0, 10)
	check(camp.work > 0 and not camp.done, "the camp isn't being built")
	for id in sim.workers_at(camp.id):
		var who := sim.settler_by_id(id)
		check(who.tool == B.Good.AXE or who.task != Settler.Task.BUILD, "%s builds without an axe" % who.name)
	_run_until(sim, func() -> bool: return camp.done, 20)
	check_eq(_holding(sim, B.Good.AXE), 5, "people with an axe when the camp is done")

	# Without enough to go round, the place still gets built.
	var other := _place(sim, sim.map.landing + sim.map.inland() * 8, Defs.LUMBER_CAMP)
	_staff(sim, other, 5)
	sim.buildings[0].stock[B.Good.AXE] = 0
	_run_until(sim, func() -> bool: return other.done, 20)
	check(other.done, "nobody builds a camp once there are no axes")


func test_tools_limit_who_can_work() -> void:
	var sim := _colony()
	_lend(sim, 100)
	var dock := _dock(sim)
	sim.apply_command({"type": "dev_stock", "good": B.Good.HOOKS, "count": 4 - B.START_HOOKS})
	check_eq(Tools.total(sim, B.Good.HOOKS), 4, "fish hooks left")
	check_eq(Crews.workers_max(sim, dock), 4, "people who could fish")
	var problem := _staff(sim, dock, 6)
	check(problem.contains("fish hooks"), "six were sent with four sets of hooks: '%s'" % problem)
	check_eq(_staff(sim, dock, 4), "", "sending four")
	_run(sim, 12)
	check_eq(_holding(sim, B.Good.HOOKS), 4, "people with hooks")
	check(sim.barrels_caught > 0, "nothing was caught")


func test_tools_are_left_where_someone_falls() -> void:
	var sim := _colony()
	var camp := _camp(sim, sim.map.landing - Vector2i(12, 0))
	_mark(sim, camp)
	_staff(sim, camp, 5)
	_run_until(sim, func() -> bool: return _holding(sim, B.Good.AXE) == 5, 4)
	var team := sim.workers_at(camp.id)
	Health.die(sim, sim.settler_by_id(team[0]), "a test")
	Health.fall_sick(sim, sim.settler_by_id(team[1]), Settler.Cause.WATER)
	check_eq(_holding(sim, B.Good.AXE), 4, "axes still in hand, one of them in a sick man's")
	check_eq(sim.total_on_ground(B.Good.AXE), 1, "axes on the ground")
	check_eq(Tools.total(sim, B.Good.AXE), B.START_AXES, "axes in all")
	# Whoever takes their place picks up the closest.
	_send(sim, camp, Crews.suggest_workers(sim, camp))
	check_eq(sim.workers_at(camp.id).size(), 5, "people at the camp again")
	_run_until(sim, func() -> bool: return _holding(sim, B.Good.AXE) == 5, 4)
	check_eq(_holding(sim, B.Good.AXE), 5, "axes in hand again")
	var loaded := Colony.new()
	loaded.from_dict(JSON.parse_string(sim.to_json()))
	_run(sim, 3)
	_run(loaded, 3)
	check(loaded.to_json() == sim.to_json(), "drifts after loading")


func test_tools_go_with_the_barrels() -> void:
	var sim := _colony()
	var store := _place(sim, sim.map.landing - Vector2i(7, 0))
	sim.apply_command({"type": "dev_finish", "id": store.id})
	sim.buildings[0].add(B.Good.FOOD, 128 - B.START_FOOD)  # So that there is a slot for everything.
	sim.buildings[0].add(B.Good.SEED, 5)
	_staff(sim, sim.buildings[0], 10)
	_run_until(sim, func() -> bool: return sim.workers_at(sim.buildings[0].id).is_empty(), 12)
	check_eq(sim.buildings[0].slots_taken(), 0, "things left on the beach")
	check_eq(store.amount(B.Good.SEED), 5, "seed corn in the storehouse")
	check_eq(store.amount(B.Good.AXE), B.START_AXES, "axes in the storehouse")
	check_eq(store.amount(B.Good.HOOKS), B.START_HOOKS, "fish hooks in the storehouse")
	check_eq(store.amount(B.Good.MUSKET), B.START_MUSKETS, "muskets in the storehouse")


func test_tools_take_slots_like_barrels() -> void:
	var sim := _colony()
	var beach := sim.buildings[0]
	var store := _place(sim, sim.map.landing - Vector2i(7, 0))
	sim.apply_command({"type": "dev_finish", "id": store.id})
	store.add(B.Good.FOOD, 100)
	store.add(B.Good.SEED, 10)
	store.add(B.Good.AXE, 7)
	check_eq(store.room(), 200 - 117, "slots left")
	check(beach.room() > 100000, "the landing place has a limit")
	check_eq(Hauling.to_move(sim), Vector2i(83, 0), "what there is room for, barrels first")
	store.add(B.Good.FOOD, -100)
	check_eq(Hauling.to_move(sim), Vector2i(183, 0), "what there is room for with less in there")

	# Movers never put in more than fits, whatever else is on its way.
	_staff(sim, beach, 10)
	for i in 12 * B.TICKS_PER_DAY:
		sim.tick()
		if store.room() < 0:
			check(false, "%d slots too many are taken" % -store.room())
			break
	check(store.room() <= B.LOAD[B.Good.FOOD], "%d slots were left empty" % store.room())
	check(beach.amount(B.Good.AXE) > 0, "every axe went in, with no room for them")
	check_eq(Tools.total(sim, B.Good.AXE), B.START_AXES + 7, "axes in all")


func test_tools_left_on_the_beach_can_be_moved_alone() -> void:
	var sim := _colony()
	var beach := sim.buildings[0]
	beach.add(B.Good.FOOD, -beach.amount(B.Good.FOOD))
	var store := _place(sim, sim.map.landing - Vector2i(7, 0))
	sim.apply_command({"type": "dev_finish", "id": store.id})
	check_eq(Hauling.to_move(sim), Vector2i(0, B.START_AXES + B.START_HOOKS + B.START_MUSKETS), "tools to move")
	check(not Crews.needs_people(sim, beach), "it asks for people, though tools keep")
	check_eq(_staff(sim, beach, 5), "", "sending people for them")
	_run_until(sim, func() -> bool: return sim.workers_at(beach.id).is_empty(), 12)
	check_eq(store.slots_taken(), B.START_AXES + B.START_HOOKS + B.START_MUSKETS, "tools in the storehouse")


func test_tools_go_back_to_the_beach_when_the_store_is_full() -> void:
	var sim := _colony()
	var camp := _camp(sim, sim.map.landing - Vector2i(12, 0))
	_mark(sim, camp)
	_staff(sim, camp, 5)
	_run_until(sim, func() -> bool: return _holding(sim, B.Good.AXE) == 5, 4)
	var store := _place(sim, sim.map.landing - Vector2i(9, 4))
	sim.apply_command({"type": "dev_finish", "id": store.id})
	store.add(B.Good.SEED, 198)  # Nobody eats that.
	_free(sim, sim.workers_at(camp.id))
	_run_until(sim, func() -> bool: return sim.buildings[0].amount(B.Good.AXE) + store.amount(B.Good.AXE) == B.START_AXES, 6)
	check_eq(store.amount(B.Good.AXE), 2, "axes in the last two slots")
	check_eq(sim.buildings[0].amount(B.Good.AXE), B.START_AXES - 2, "axes at the landing place")


func test_bad_food_comes_before_none() -> void:
	var sim := _hungry_colony()
	var beach := sim.buildings[0]
	_run(sim, 25)
	check(sim.barrels_gone_bad > 5, "only %d barrels have gone bad" % sim.barrels_gone_bad)
	check(beach.amount(B.Good.BAD) <= 2, "%d bad barrels were left where they were" % beach.amount(B.Good.BAD))
	check(sim.news.any(func(item: Dictionary) -> bool: return item["kind"] == "food_bad"), "nobody said so")
	var ate_bad := sim.settlers.filter(func(each: Settler) -> bool: return each.ate > 0).size()
	check_eq(ate_bad, 0, "people who ate it with better to be had")
	check_eq(sim.barrels_gone_bad, beach.amount(B.Good.BAD) + sim.barrels_spoiled, "bad barrels accounted for")

	# With nothing else, they eat it. It tastes bad, and makes them ill.
	beach.add(B.Good.FOOD, -beach.amount(B.Good.FOOD))
	beach.add(B.Good.BAD, 60)
	var tainted := _taint(sim)
	_run(sim, 14)
	ate_bad = sim.settlers.filter(func(each: Settler) -> bool: return each.ate > 0).size()
	check(ate_bad > 50, "only %d ate what there was" % ate_bad)
	check(_taint(sim) > tainted + 300, "it did them no harm: %d, from %d" % [_taint(sim), tainted])
	var complaining := sim.settlers.filter(func(each: Settler) -> bool: return Morale.complaints(sim, each).has(B.Complaint.BAD_FOOD)).size()
	check(complaining > 30, "only %d complain" % complaining)


## Whoever gets well with a load in their hands puts it down, and can still be given an axe.
func test_tools_are_fetched_after_a_load_is_put_down() -> void:
	for gets_well: bool in [true, false]:
		var sim := _colony()
		var settler := sim.settlers[0]
		settler.task = Settler.Task.HAUL
		settler.carrying = B.Good.FOOD
		settler.good = B.Good.FOOD
		settler.load = 1
		settler.to_id = sim.buildings[0].id
		settler.sick = 5
		var lying := sim.total_on_ground(B.Good.FOOD)
		if gets_well:
			Health.get_well(sim, settler)
		else:
			settler.clear_task()  # Whatever else might leave them so.
			settler.load = 1
			settler.sick = 0
			Tasks.update(sim, settler)
		check_eq(settler.carrying, B.Good.NONE, "what they still carry, once well %s" % gets_well)
		check_eq(sim.total_on_ground(B.Good.FOOD), lying + 1, "barrels put down, once well %s" % gets_well)


## The player can see which kind of food it is that goes bad.
func test_bad_food_is_told_apart() -> void:
	var sim := _colony()
	_empty_the_stores(sim)
	var beach := sim.buildings[0]
	sim.tick_count = B.SPOIL_FROM * B.TICKS_PER_DAY
	beach.add(B.Good.CATCH, 60)
	for good: B.Good in [B.Good.FOOD, B.Good.CORN]:  # Corn is the last to go, once there is no other.
		beach.add(good, 60)
		for i in 6 * B.TICKS_PER_DAY:
			Food.spoil(sim, beach)
		if good == B.Good.FOOD:
			check(beach.amount(B.Good.BAD) > 0, "no food went bad")
			beach.add(B.Good.FOOD, -beach.amount(B.Good.FOOD))
	beach.add(B.Good.FOOD, 40)
	for good: B.Good in B.FRESH:
		var bad: B.Good = B.ROTTEN[good]
		check(beach.amount(bad) > 0 and beach.amount(good) + beach.amount(bad) <= 60, "kind %d: %d good and %d bad" % [good, beach.amount(good), beach.amount(bad)])
	check(beach.amount(B.Good.BAD_CATCH) > beach.amount(B.Good.BAD) * 2, "the catch doesn't go first")
	check_eq(sim.apply_command({"type": "clear_bad", "id": beach.id}), "", "clearing it")
	check_eq([beach.bad(), beach.food()], [0, beach.fresh()], "bad barrels left, and barrels")


## With plenty to eat people throw out what has gone bad. When there is little, they keep it.
func test_bad_food_is_thrown_out_unless_food_is_short() -> void:
	for plenty: bool in [true, false]:
		var sim := _colony()
		_empty_the_stores(sim)
		sim.buildings[0].add(B.Good.FOOD, 400 if plenty else 10)
		sim.buildings[0].add(B.Good.BAD, 6)
		check_eq(Food.days_of_food(sim) >= B.KEEPS_BAD_BELOW, plenty, "whether there is plenty")
		Food.new_day(sim)
		check_eq(sim.buildings[0].bad(), 0 if plenty else 6, "bad barrels left, with plenty %s" % plenty)


## Food only goes bad in stores, and what the cooks have stays as it was when they fetched it.
func test_bad_food_never_comes_of_a_cook_fire() -> void:
	var sim := _colony()
	sim.tick_count = B.SPOIL_FROM * B.TICKS_PER_DAY
	var beach := sim.buildings[0]
	for kind: String in [Defs.COOK_FIRE, Defs.KITCHEN]:
		var fire: Building = Construction.add_building(sim, kind, beach.cell + sim.map.inland() * 12)
		fire.done = true
		var held := {B.Good.CATCH: 4, B.Good.FOOD: 4, B.Good.BAD: 3}
		for good: B.Good in held:
			fire.add(good, held[good])
		for i in 60 * B.TICKS_PER_DAY:
			Food.spoil(sim, fire)
		for good: B.Good in held:
			check_eq(fire.amount(good), held[good], "%s: barrels of kind %d after 60 days" % [kind, good])
		check_eq(Food.lost_a_day(sim, fire, true) + Food.lost_a_day(sim, fire, false), 0.0, "what is said to go bad there")


## What the window says goes bad in a day is what does.
func test_bad_food_comes_as_fast_as_is_told() -> void:
	var sim := _colony()
	_empty_the_stores(sim)
	var beach := sim.buildings[0]
	beach.add(B.Good.FOOD, 1000)
	check_eq(Food.lost_a_day(sim, beach, false), 0.0, "what goes bad in the first days")
	sim.tick_count = B.SPOIL_FROM * B.TICKS_PER_DAY
	var told := Food.lost_a_day(sim, beach, false)
	for i in 2 * B.TICKS_PER_DAY:
		Food.spoil(sim, beach)
	check(absf(beach.amount(B.Good.BAD) - told * 2) <= 1.5, "%d went bad in two days, and %.1f a day was told" % [beach.amount(B.Good.BAD), told])


func test_bad_food_keeps_people_alive_longer() -> void:
	var lived := {}
	for keeps: bool in [true, false]:
		var sim := _colony()
		sim.apply_command({"type": "dev_needs", "on": true})
		_empty_the_stores(sim)
		sim.buildings[0].add(B.Good.FOOD, 20)
		sim.buildings[0].add(B.Good.BAD, 15)
		if not keeps:
			sim.apply_command({"type": "clear_bad", "id": sim.buildings[0].id})
		lived[keeps] = 0
		for i in 60 * B.TICKS_PER_DAY:
			sim.tick()
			lived[keeps] += sim.settlers.size()
	check(lived[true] > lived[false] + 200 * B.TICKS_PER_DAY, "ticks lived: %s" % lived)


func _taint(sim: Colony) -> int:
	var total := 0
	for settler in sim.settlers:
		total += settler.tainted
	return total / sim.settlers.size()


func test_bad_food_is_less_bad_cooked() -> void:
	var harm := {}
	for is_cooked: bool in [false, true]:
		var sim := _hungry_colony()
		_empty_the_stores(sim)
		sim.buildings[0].add(B.Good.BAD, 80)
		if is_cooked:
			var fire := _kitchen(sim, sim.map.landing - Vector2i(6, 0))
			_staff(sim, fire, 4)
		_run(sim, 16)
		harm[is_cooked] = sim.settlers.map(func(each: Settler) -> int: return each.ate).max()
	check_eq(harm[false], B.BAD_COLD, "eaten cold")
	check(harm[true] > 0 and harm[true] <= B.BAD_COOKED, "eaten cooked: %d" % harm[true])


func test_bad_food_spreads_until_it_is_thrown_out() -> void:
	var left := {}
	for keeps: bool in [true, false]:
		var sim := _colony()
		sim.apply_command({"type": "dev_needs", "on": true})
		for settler in sim.settlers:  # Only the food is to be watched.
			settler.site = 0
		for i in 40 * B.TICKS_PER_DAY:
			sim.tick()  # Nobody eats, so nobody throws anything out unasked.
			if not keeps:
				sim.apply_command({"type": "clear_bad", "id": sim.buildings[0].id})
			for settler in sim.settlers:
				settler.burned = 0
				settler.hunger = 0
		left[keeps] = sim.buildings[0].amount(B.Good.FOOD)
		check(keeps or sim.buildings[0].amount(B.Good.BAD) <= 3, "%d bad barrels kept" % sim.buildings[0].amount(B.Good.BAD))
	print("fresh left after 40 days, by whether bad food is kept: %s" % left)
	check(left[false] > left[true] + 25, "fresh barrels left: %s" % left)
