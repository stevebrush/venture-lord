extends "res://tests/test_colony.gd"
## Taking buildings down, and emptying storehouses first. Shares the helpers of the
## other colony tests, but only runs its own.

const Claims := preload("res://scripts/sim/claims.gd")
const Crop := preload("res://scripts/sim/crop.gd")
const Farming := preload("res://scripts/sim/farming.gd")


func _runs(method_name: String) -> bool:
	return method_name.begins_with("test_dismantle_")


func _finished(sim: Colony, kind: String, near: Vector2i) -> Building:
	var building := _place(sim, near, kind)
	sim.apply_command({"type": "dev_finish", "id": building.id})
	return building


func _take_down(sim: Colony, building: Building) -> String:
	return sim.apply_command({"type": "dismantle", "id": building.id})


func _everywhere(sim: Colony, good: int) -> int:
	var total := sim.total_on_ground(good) + sim.total_carried(good)
	for building in sim.buildings:
		total += building.amount(good)
	return total


func test_dismantle_each_kind() -> void:
	var sim := _colony()
	sim.apply_command({"type": "dev_unlock", "on": true})
	sim.apply_command({"type": "dev_reveal"})
	_lend_seed(sim, 3)
	for kind: String in Defs.CAN_BUILD:
		var near := sim.map.landing - Vector2i(9, 0)
		if kind == Defs.KITCHEN:
			_finished(sim, Defs.WELL, near)
		var building := _finished(sim, kind, near if kind != Defs.FISHING_STAGE else sim.map.landing)
		if kind == Defs.GRAVEYARD:
			check_eq(_take_down(sim, building), "The dead lie there.", "taking down a graveyard")
			continue
		var cell := building.cell
		if building.takes_workers():
			_staff(sim, building, 2)
			_run(sim, 1)
		if kind == Defs.OUTPOST:
			check_eq(_take_down(sim, building), "Move everything out first.", "taking down a full outpost")
			building.stock.clear()
		var before := _everywhere(sim, B.Good.TIMBER)
		check_eq(_take_down(sim, building), "", "taking down a %s" % kind)
		check(sim.building_by_id(building.id) == null, "the %s is still there" % kind)
		check_eq(_everywhere(sim, B.Good.TIMBER) - before, int(Defs.DEFS[kind]["timber"]) / 2, "lumber from a %s" % kind)
		check_eq(sim.idle_count(), 100, "idle once the %s is gone" % kind)
		check(sim.map.is_walkable(cell), "nobody can walk where the %s was" % kind)
		check(sim.map.reachable(sim.map.landing - Vector2i(1, 0), cell), "no way to where the %s was" % kind)
		if kind != Defs.FISHING_STAGE:
			check(Construction.placement_problem(sim, kind, cell) == "", "another %s can't go there: %s" % [kind, Construction.placement_problem(sim, kind, cell)])
		_run(sim, 2)


func _lend_seed(sim: Colony, barrels: int) -> void:
	sim.apply_command({"type": "dev_stock", "good": B.Good.SEED, "count": barrels})


func test_dismantle_what_cant_be() -> void:
	var sim := _colony()
	check(_take_down(sim, sim.buildings[0]) != "", "the landing place was taken down")
	check(sim.apply_command({"type": "dismantle", "id": 99}) != "", "nothing was taken down")
	var site := _place(sim, sim.map.landing - Vector2i(8, 0), Defs.BUNKHOUSE)
	check(_take_down(sim, site).contains("Abandon"), "an unfinished bunkhouse was taken down")
	var store := _finished(sim, Defs.STOREHOUSE, sim.map.landing - Vector2i(8, 8))
	store.add(B.Good.SEED, 1)
	check(_take_down(sim, store).contains("Move everything out"), "a storehouse was taken down with seed in it")
	store.add(B.Good.SEED, -1)
	check_eq(_take_down(sim, store), "", "taking down an empty one")


func test_dismantle_homes_and_fields() -> void:
	var sim := _colony()
	var bunkhouse := _finished(sim, Defs.BUNKHOUSE, sim.map.landing - Vector2i(8, 0))
	_run(sim, 1)
	check_eq(Housing.housed(sim), int(Defs.DEFS[Defs.BUNKHOUSE]["homes"]), "housed")
	_take_down(sim, bunkhouse)
	check_eq(Housing.housed(sim), 0, "housed with no bunkhouse")
	_run(sim, 1)

	# Seed waiting in a field can be planted somewhere else.
	sim.apply_command({"type": "dev_unlock", "on": true})
	sim.apply_command({"type": "dev_reveal"})
	_lend_seed(sim, 1)
	var field := _finished(sim, Defs.FIELD, sim.map.landing - Vector2i(10, 0))
	_lend_seed(sim, -10)
	field.add(B.Good.SEED, 1)
	check_eq(Farming.seed_to_spare(sim), 0, "seed to spare while it is in the field")
	_take_down(sim, field)
	check_eq(Farming.seed_to_spare(sim), 1, "seed to spare once the field is given up")
	var next := _finished(sim, Defs.FIELD, sim.map.landing - Vector2i(14, 8))
	_staff(sim, next, 5)
	_run(sim, 15)
	check_eq(next.crop.state, Crop.State.GROWING, "corn from the old field's seed")
	_take_down(sim, next)
	check_eq(_everywhere(sim, B.Good.SEED), 0, "seed from a field that was growing")


func test_dismantle_emptying_a_storehouse() -> void:
	for has_another: bool in [true, false]:
		var told := "with another storehouse" if has_another else "with only the landing place"
		var sim := _colony()
		var store := _finished(sim, Defs.STOREHOUSE, sim.map.landing - Vector2i(8, 0))
		var other: Building = _finished(sim, Defs.STOREHOUSE, sim.map.landing - Vector2i(8, 8)) if has_another else sim.buildings[0]
		var had := other.food()
		store.add(B.Good.FOOD, 30)
		store.add(B.Good.CORN, 10)
		store.add(B.Good.SEED, 3)
		var all := sim.total_food()
		check_eq(sim.apply_command({"type": "empty_store", "id": store.id, "on": true}), "", "emptying it, %s" % told)
		check(Crews.needs_people(sim, store), "it doesn't ask for anyone to empty it")
		check_eq(_staff(sim, store, 6), "", "sending six")
		check(_take_down(sim, store) != "", "it was taken down too soon")
		_run_until(sim, func() -> bool: return sim.workers_at(store.id).is_empty(), 60)
		check_eq(store.slots_taken(), 0, "barrels left inside, %s" % told)
		check_eq(other.food() - had + sim.barrels_spoiled, 40, "food moved, %s" % told)
		check_eq(sim.total_food() + sim.barrels_gone_bad, all, "food lost or made, %s" % told)
		check_eq(other.amount(B.Good.SEED), 3, "seed moved, %s" % told)
		check_eq(sim.idle_count(), 100, "idle once it is empty, %s" % told)
		check(not Crews.needs_people(sim, store), "it still asks for people")

		# Nobody fills it again, unless it is taken back into use.
		check(Hauling.closest_storehouse(sim, sim.buildings[0], Claims.of(sim), 1) != store, "food is still sent to it")
		sim.apply_command({"type": "empty_store", "id": store.id, "on": false})
		check(store.job() == Defs.Job.NONE and store.workers_full() == 40, "it isn't a storehouse again")
		check_eq(_take_down(sim, store), "", "taking it down, %s" % told)


## Whatever is taken down, and whenever, people carry on and nothing is lost.
func test_dismantle_at_random() -> void:
	var gone := {}
	var interrupted := 0
	for seed_value in 8:
		var sim := _hungry_colony(seed_value)
		sim.apply_command({"type": "dev_unlock", "on": true})
		sim.apply_command({"type": "dev_reveal"})
		sim.apply_command({"type": "dev_stock", "good": B.Good.FOOD, "count": 600})
		_lend_seed(sim, 12)
		var dice := RandomNumberGenerator.new()
		dice.seed = seed_value + 900
		for i in 90:
			var roll := dice.randf()
			if roll < 0.35:
				var kinds: Array = Defs.CAN_BUILD
				if i % 3 == 0:  # One that hasn't been taken down yet, so that all of them are.
					var left := kinds.filter(func(each: String) -> bool: return not gone.has(each))
					kinds = kinds if left.is_empty() else left
				var kind: String = kinds[dice.randi_range(0, kinds.size() - 1)]
				var near := sim.map.landing - Vector2i(dice.randi_range(0, 16), dice.randi_range(-14, 14))
				if kind == Defs.FISHING_STAGE:  # There are only a few places for one.
					near = sim.map.fish.keys()[dice.randi_range(0, sim.map.fish.size() - 1)]
				if kind == Defs.KITCHEN:  # It has to have a well by it.
					for well in sim.buildings:
						near = well.cell if well.kind == Defs.WELL and well.done else near
				for reach in 10:
					var cell := near + Vector2i(dice.randi_range(-reach, reach), dice.randi_range(-reach, reach))
					if sim.map.in_bounds(cell) and Construction.placement_problem(sim, kind, cell, false, i % 4) == "":
						var order := _order(sim, kind, cell)
						order["facing"] = i % 4
						_start_unpaid(sim, order)
						break
			elif roll < 0.5:
				sim.apply_command({"type": "dev_finish", "id": 0})
			elif roll < 0.75:
				var building: Building = sim.buildings[dice.randi_range(0, sim.buildings.size() - 1)]
				if building.kind == Defs.STOREHOUSE and building.done:
					sim.apply_command({"type": "empty_store", "id": building.id, "on": dice.randf() < 0.8})
					_staff(sim, building, dice.randi_range(1, 10))
				var busy := sim.settlers.filter(func(each: Settler) -> bool:
					return each.is_busy() and building.id in [each.to_id, each.from_id]
				).size()
				if _take_down(sim, building) == "":
					gone[building.kind] = gone.get(building.kind, 0) + 1
					interrupted += busy
			else:
				var building: Building = sim.buildings[dice.randi_range(0, sim.buildings.size() - 1)]
				_send(sim, building, Crews.suggest_workers(sim, building))
			_run(sim, dice.randf_range(0.05, 1.2))
			for settler in sim.settlers:
				check(sim.map.is_walkable(settler.cell()), "map %d: %s is stuck in something" % [seed_value, settler.name])
				check(settler.site <= 0 or sim.building_by_id(settler.site) != null, "map %d: works nowhere" % seed_value)
				check(settler.home == 0 or sim.building_by_id(settler.home) != null, "map %d: lives nowhere" % seed_value)
				if settler.is_busy() and settler.task != Settler.Task.CHOP and settler.to_id != Settler.TO_HAND:
					check(sim.building_by_id(settler.to_id) != null, "map %d: going to what isn't there" % seed_value)
			for building in sim.buildings:
				for good: int in building.stock:
					check(building.amount(good) >= 0, "map %d: %d of good %d in the %s" % [seed_value, building.amount(good), good, building.title()])
		var loaded := Colony.new()
		loaded.from_dict(JSON.parse_string(sim.to_json()))
		_run(sim, 5)
		_run(loaded, 5)
		check(loaded.to_json() == sim.to_json(), "map %d: drifts after loading" % seed_value)
	for kind in Defs.CAN_BUILD:  # An outpost has to be emptied first, which takes a while.
		check(gone.has(kind) or kind in [Defs.GRAVEYARD, Defs.OUTPOST], "no %s was taken down: %s" % [kind, gone])
	check(interrupted > 100, "only %d people were in the middle of something" % interrupted)
	print("taken down ", gone, ", interrupting ", interrupted)
