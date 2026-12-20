extends "res://tests/test_colony.gd"
## What can be built when, and paying for it. Shares the helpers of the other
## colony tests, but only runs its own.

const Calendar := preload("res://scripts/sim/calendar.gd")
const Expedition := preload("res://scripts/sim/expedition.gd")
const Neighbors := preload("res://scripts/sim/neighbors.gd")


func _runs(method_name: String) -> bool:
	return method_name.begins_with("test_order_")


## The colony as a player gets it, except that it doesn't rain and nobody eats.
func _fresh(seed_value := 1) -> Colony:
	var sim := Colony.new()
	sim.setup(seed_value)
	sim.apply_command({"type": "dev_weather", "hold": Weather.Hold.DRY})
	sim.apply_command({"type": "dev_needs", "on": false})
	return sim


## An allowed spot for a building near the landing place.
func _spot(sim: Colony, kind: String) -> Vector2i:
	for reach in WorldMap.SIZE:
		for cell in WorldMap.cells_in(Rect2i(sim.map.landing - Vector2i(8, 0), Vector2i.ONE).grow(reach)):
			if sim.map.in_bounds(cell) and sim.placement_problem(kind, cell) == "":
				return cell
	return Colony.NOWHERE


## Starts a building as a player would, paying for it. Returns what went wrong.
func _start(sim: Colony, kind: String) -> String:
	return sim.apply_command(_order(sim, kind, _spot(sim, kind)))


## Sends twenty people to explore and has them back at once.
func _explore(sim: Colony, goal: Expedition.Goal) -> void:
	var people: Array[int] = []
	for settler in sim.settlers:
		if settler.site == 0 and people.size() < 20:
			people.append(settler.id)
	var parties: Array[Dictionary] = [{"goal": goal, "people": people}]
	check_eq(sim.apply_command({"type": "explore", "parties": parties}), "", "exploring")
	sim.apply_command({"type": "dev_return"})


func _cost(kind: String) -> int:
	return Defs.DEFS[kind]["timber"]


func _news(sim: Colony, kind: String) -> Array:
	return sim.news.filter(func(item: Dictionary) -> bool: return item["kind"] == kind)


func _finish_all(sim: Colony) -> void:
	sim.apply_command({"type": "dev_finish", "id": 0})


func test_order_what_unlocks_what() -> void:
	var sim := _fresh()
	_lend(sim, 500)
	_lend_corn(sim, 10)
	var after := {Defs.FISHING_STAGE: Defs.Unlock.FISH, Defs.TRADING_POST: Defs.Unlock.TOWN}
	for kind: String in after:
		check_eq(sim.waits_for(kind), after[kind], "what a %s waits for" % kind)
		check(_start(sim, kind) != "", "a %s was started at the landing" % kind)
	for kind: String in [Defs.FIELD, Defs.COTTAGE, Defs.CHURCH, Defs.COOK_FIRE, Defs.WELL]:
		check(_start(sim, kind).contains("yet"), "a %s was started at the landing" % kind)

	# A cook fire, once people have eaten enough cold food to want one.
	sim.barrels_eaten_cold = B.COLD_BEFORE_COOKING - 1
	_run(sim, 1)
	check(_start(sim, Defs.COOK_FIRE).contains("yet"), "a cook fire before it is wanted")
	sim.barrels_eaten_cold = B.COLD_BEFORE_COOKING
	_run(sim, 1)
	check_eq(_news(sim, "unlocked").back()["by"], Defs.Unlock.COLD_FOOD, "the news about cooking")
	check_eq(_start(sim, Defs.COOK_FIRE), "", "a cook fire at the landing")
	sim.barrels_eaten_cold = 0
	check_eq(sim.waits_for(Defs.COOK_FIRE), Defs.Unlock.NONE, "what a cook fire waits for once it has been wanted")
	check_eq(_start(sim, Defs.LUMBER_CAMP), "", "a camp at the landing")
	check_eq(_start(sim, Defs.STOREHOUSE), "", "a storehouse with no camp finished")

	_finish_all(sim)
	for kind: String in after:
		check(_start(sim, kind) != "", "a %s with only a camp" % kind)
	_explore(sim, Expedition.Goal.NORTH)
	check_eq(_start(sim, Defs.FISHING_STAGE), "", "a fishing stage once fish are found")
	check(_start(sim, Defs.TRADING_POST).contains("yet"), "a trading post before the town is found")
	_explore(sim, Expedition.Goal.TOWN)
	check_eq(_start(sim, Defs.TRADING_POST), "", "a trading post once the town is found")
	check_eq(_start(sim, Defs.LUMBER_CAMP), "", "a second camp")
	_finish_all(sim)

	# Corn alone doesn't unlock fields. Buying it does.
	check(_start(sim, Defs.FIELD).contains("yet"), "a field was started before any corn was bought")
	sim.apply_command({"type": "dev_visit"})
	_run_until(sim, func() -> bool: return sim.neighbors.visit == Neighbors.Visit.HERE, 10)
	sim.apply_command({"type": "trade", "seeds": 1, "barrels": 1, "axes": 0, "gift": false})
	check_eq(sim.seed_bought, 1, "seed bought")
	_run(sim, 1)
	check_eq(_news(sim, "unlocked").back()["by"], Defs.Unlock.SEED, "the news after buying corn")
	check_eq(_start(sim, Defs.FIELD), "", "a field once corn has been bought")
	_finish_all(sim)
	check_eq(_start(sim, Defs.COTTAGE), "", "a cottage after the storehouse")
	check_eq(_start(sim, Defs.CHURCH), "", "a church after the storehouse")
	check_eq(_news(sim, "unlocked").map(func(item: Dictionary) -> int: return item["by"]), [
		Defs.Unlock.COLD_FOOD, Defs.Unlock.STOREHOUSE, Defs.Unlock.SEED,
	], "what the player was told of")

	# Once a store has been built, cottages stay, even if it is taken down.
	for store in sim.buildings.filter(func(each: Building) -> bool: return each.kind == Defs.STOREHOUSE):
		store.stock.clear()
		check_eq(sim.apply_command({"type": "dismantle", "id": store.id}), "", "taking down the storehouse")
	check_eq(sim.waits_for(Defs.COTTAGE), Defs.Unlock.NONE, "what a cottage waits for with no storehouse left")


func test_order_wells_wait_for_foul_water() -> void:
	var sim := _fresh()
	sim.apply_command({"type": "dev_needs", "on": true})
	sim.unlocked[Defs.Unlock.COLD_FOOD] = true
	_start(sim, Defs.COOK_FIRE)
	_finish_all(sim)
	_staff(sim, sim.buildings.back(), 4)
	_run(sim, 25)
	check_eq(sim.waits_for(Defs.WELL), Defs.Unlock.BAD_WATER, "a well is offered in May")
	_run_until(sim, func() -> bool: return sim.waits_for(Defs.WELL) == Defs.Unlock.NONE, 60)
	check(Calendar.date(sim.day())["month"] == 6, "wells were offered on %s" % Calendar.text(sim.day()))
	check(sim.count_sick() == 0, "people were sick before a well was offered")
	_run(sim, 1)
	check_eq(_news(sim, "unlocked").back()["by"], Defs.Unlock.BAD_WATER, "the news about wells")


func _lend_corn(sim: Colony, barrels: int) -> void:
	sim.apply_command({"type": "dev_stock", "good": B.Good.SEED, "count": barrels})


func test_order_lumber_is_paid_up_front() -> void:
	var sim := _fresh()
	check_eq(sim.lumber_to_spare(), B.START_LUMBER, "lumber from the ship")
	check_eq(_start(sim, Defs.LUMBER_CAMP), "", "the first camp")
	var left := B.START_LUMBER - _cost(Defs.LUMBER_CAMP)
	check_eq(sim.lumber_to_spare(), left, "lumber as soon as the camp is started")
	_finish_all(sim)
	check_eq(sim.lumber_to_spare(), left, "lumber once it is finished")
	check_eq(_start(sim, Defs.STOREHOUSE), "", "a storehouse, with what the ship left")
	left -= _cost(Defs.STOREHOUSE)
	check_eq(sim.lumber_to_spare(), left, "lumber after the storehouse")

	# It is still lying at the landing place, but it is spoken for.
	check(sim.total_stored(B.Good.TIMBER) > left, "the lumber left the landing place too soon")
	check(_start(sim, Defs.STOREHOUSE).contains("need 40 lumber, and have %d" % left), "the same lumber was spent twice")

	# The price never changes.
	_lend(sim, 200)
	sim.apply_command({"type": "dev_unlock", "on": true})
	for kind: String in [Defs.COOK_FIRE, Defs.LUMBER_CAMP, Defs.FISHING_STAGE]:
		for i in 3:
			var before := sim.lumber_to_spare()
			check_eq(_start(sim, kind), "", "starting %s number %d" % [kind, i + 1])
			check_eq(before - sim.lumber_to_spare(), _cost(kind), "the price of %s number %d" % [kind, i + 1])
			_finish_all(sim)


## A camp costs no lumber, so however badly it goes there is a way to get more.
func test_order_there_is_always_a_way_to_get_lumber() -> void:
	var sim := _fresh()
	var fires := 0
	sim.unlocked[Defs.Unlock.COLD_FOOD] = true
	while _start(sim, Defs.COOK_FIRE) == "":
		fires += 1
	check_eq(fires, B.START_LUMBER / _cost(Defs.COOK_FIRE), "cook fires")
	check(sim.lumber_problem(Defs.COOK_FIRE).begins_with("You need 10 lumber"), "why there can't be another")
	_finish_all(sim)
	for building in sim.buildings:
		if building.kind == Defs.COOK_FIRE:
			_staff(sim, building, 4)
	_lend(sim, -sim.lumber_to_spare())
	_run(sim, 12)
	check_eq(sim.lumber_to_spare(), 0, "lumber left")
	for i in 4:
		check_eq(_start(sim, Defs.LUMBER_CAMP), "", "camp number %d, with no lumber at all" % (i + 1))
	_run(sim, 25)
	check(sim.loads_cut > 0, "no lumber was cut")


func test_order_lumber_lying_about_can_be_used() -> void:
	var sim := _fresh()
	_lend(sim, -B.START_LUMBER)
	sim.unlocked[Defs.Unlock.COLD_FOOD] = true
	sim._add_pile(sim.map.landing - Vector2i(3, 2), B.Good.TIMBER, _cost(Defs.COOK_FIRE))
	check_eq(sim.lumber_to_spare(), _cost(Defs.COOK_FIRE), "lumber on the ground")
	check_eq(_start(sim, Defs.COOK_FIRE), "", "a cook fire paid for with it")
	_run(sim, 12)
	check(sim.buildings.back().done, "nobody fetched it")


func test_order_no_site_waits_for_lumber() -> void:
	for seed_value in 4:
		var sim := _fresh(seed_value)
		sim.apply_command({"type": "dev_unlock", "on": true})
		_start(sim, Defs.LUMBER_CAMP)
		_finish_all(sim)
		_start(sim, Defs.COOK_FIRE)
		_finish_all(sim)
		_staff(sim, sim.buildings.back(), 4)
		_lend(sim, 60 - sim.lumber_to_spare())
		for kind: String in [Defs.STOREHOUSE, Defs.TRADING_POST]:
			check_eq(_start(sim, kind), "", "map %d: starting a %s" % [seed_value, kind])
			var site: Building = sim.buildings.back()
			_send(sim, site, sim.suggest_workers(site))
		# Nobody cuts any more, and the kitchen wants all it can get.
		_free(sim, sim.workers_at(sim.buildings[1].id))
		_run(sim, 45)
		for building in sim.buildings:
			check(building.done, "map %d: the %s was never finished" % [seed_value, building.title()])


func test_order_lumber_adds_up() -> void:
	for seed_value in 6:
		var sim := _fresh(seed_value)
		sim.apply_command({"type": "dev_needs", "on": true})
		sim.apply_command({"type": "dev_unlock", "on": true})
		var dice := RandomNumberGenerator.new()
		dice.seed = seed_value + 50
		var spent := 0
		for i in 120:
			if dice.randf() < 0.25:
				var kind: String = Defs.CAN_BUILD[dice.randi_range(0, 4)]
				if sim.waits_for(kind) == Defs.Unlock.NONE and _spot(sim, kind) != Colony.NOWHERE:
					spent += _cost(kind) if _start(sim, kind) == "" else 0
			elif dice.randf() < 0.1:
				var site: Building = sim.buildings[dice.randi_range(0, sim.buildings.size() - 1)]
				if not site.done and sim.apply_command({"type": "cancel_building", "id": site.id}) == "":
					spent -= _cost(site.kind)
			elif dice.randf() < 0.1:
				_free(sim, [dice.randi_range(0, 99), dice.randi_range(0, 99)])
			_run(sim, dice.randf_range(0.05, 0.6))
			var firewood := sim.loads_burned
			for building in sim.buildings:
				if building.job() == Defs.Job.COOK:
					firewood += building.amount(B.Good.TIMBER) - B.START_FIREWOOD
			for settler in sim.settlers:
				var to := sim.building_by_id(settler.to_id)
				if settler.good == B.Good.TIMBER and to != null and to.job() == Defs.Job.COOK:
					firewood += settler.load
			var spare := sim.lumber_to_spare()
			check(spare >= 0, "map %d: more lumber set aside than there is, by %d" % [seed_value, -spare])
			check_eq(spare, B.START_LUMBER + sim.loads_cut - spent - firewood, "map %d, step %d: lumber to spare" % [seed_value, i])


func test_order_saves() -> void:
	var sim := _fresh(2)
	_start(sim, Defs.LUMBER_CAMP)
	_run(sim, 5)
	_start(sim, Defs.STOREHOUSE)
	var loaded := Colony.new()
	loaded.from_dict(JSON.parse_string(sim.to_json()))
	check(loaded.to_json() == sim.to_json(), "differs on loading")
	check_eq(loaded.lumber_to_spare(), sim.lumber_to_spare(), "lumber to spare after loading")
	_run(sim, 10)
	_run(loaded, 10)
	check(loaded.to_json() == sim.to_json(), "drifts after loading")
