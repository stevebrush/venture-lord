extends "res://tests/test_cards.gd"
## People whom the player hires in Survival, for a watch house, a workshop or a sick house.

const Crime := preload("res://scripts/sim/crime.gd")
const Discipline := preload("res://scripts/sim/discipline.gd")
const Repairs := preload("res://scripts/sim/repairs.gd")
const Shifts := preload("res://scripts/sim/shifts.gd")
const Staff := preload("res://scripts/sim/staff.gd")


func _runs(method_name: String) -> bool:
	return method_name.begins_with("test_staff_")


func _town() -> Colony:
	var sim := _survival()
	sim.apply_command({"type": "dev_reveal"})
	sim.unlock_all = true
	sim.ship.landings.clear()
	sim.apply_command({"type": "dev_stock", "good": B.Good.TIMBER, "count": 300})
	return sim


func _built(sim: Colony, kind: String, cells: int) -> Building:
	var made := _place(sim, sim.map.landing + sim.map.inland() * cells, Defs.SICK_TENT if kind == Defs.SICK_HOUSE else kind)
	sim.apply_command({"type": "dev_finish", "id": made.id})
	made.kind = kind  # Nobody builds a sick house but from a tent.
	return made


func _hire(sim: Colony, place: Building) -> String:
	return sim.apply_command({"type": "hire", "id": place.id})


func test_staff_hiring() -> void:
	var sim := _town()
	var shop := _built(sim, Defs.WORKSHOP, 8)
	_run(sim, 4)
	check(sim.workers_at(shop.id).is_empty(), "somebody came unasked")
	check(Crews.needs_people(sim, shop), "nothing says that nobody is hired")
	for i in Staff.places(shop):
		check_eq(_hire(sim, shop), "", "hiring")
	check(_hire(sim, shop) != "", "more than there is room for")
	var ids := sim.workers_at(shop.id)
	_run(sim, 10)
	check_eq(sim.workers_at(shop.id), ids, "who works there after ten days")
	for id in ids:
		var settler := sim.settler_by_id(id)
		check(settler.home == shop.id and settler.hunger == 0, "%s has no bed or meals" % settler.name)
	check(sim.apply_command({"type": "open_place", "id": shop.id, "on": false}) != "", "it can be closed")
	var loaded := Colony.new()
	loaded.from_dict(JSON.parse_string(sim.to_json()))
	_run(sim, 2)
	_run(loaded, 2)
	check(loaded.to_json() == sim.to_json(), "not the same after loading")
	for i in ids.size():
		check_eq(sim.apply_command({"type": "let_go", "id": shop.id}), "", "letting one go")
	check(sim.workers_at(shop.id).is_empty() and not Crews.needs_people(sim, shop), "it asks for people again")
	check(ids.all(func(id: int) -> bool: return sim.settler_by_id(id).home != shop.id), "they still sleep there")


## A barrel a week each, and they go when there is none.
func test_staff_pay() -> void:
	var sim := _town()
	var shop := _built(sim, Defs.WORKSHOP, 8)
	_hire(sim, shop)
	_hire(sim, shop)
	sim.needs_off = true  # So that nobody else eats.
	var food := sim.total_food()
	for day in Staff.WEEK:
		Staff.new_day(sim)
	check_eq(food - sim.total_food(), 2, "a week's pay for two")
	for store in sim.buildings:
		for good: int in store.stock.keys():
			if store.food() > 0:
				store.add(good, -store.amount(good))
	sim.news.clear()
	for day in Staff.WEEK:
		Staff.new_day(sim)
	check(sim.workers_at(shop.id).is_empty(), "they work for nothing")
	check(sim.news.any(func(item: Dictionary) -> bool: return item["kind"] == "staff_unpaid"), "nobody says why they left")


## Someone who dies leaves a place, and the player is told.
func test_staff_lost() -> void:
	var sim := _town()
	var ward := _built(sim, Defs.SICK_HOUSE, 8)
	_hire(sim, ward)
	sim.settlers.erase(sim.settler_by_id(sim.workers_at(ward.id)[0]))
	sim.revision += 1
	sim.news.clear()
	Staff.new_day(sim)
	check(sim.news.any(func(item: Dictionary) -> bool: return item["kind"] == "staff_lost"), "nobody says so")
	check(Crews.needs_people(sim, ward), "no sign over it")


## Carpenters go to a building however far off it is, and watchmen round all the stores.
func test_staff_goes_anywhere() -> void:
	var sim := _town()
	var shop := _built(sim, Defs.WORKSHOP, 6)
	var watch := _built(sim, Defs.WATCH_HOUSE, 9)
	var far := _built(sim, Defs.STOREHOUSE, 34)
	far.add(B.Good.FOOD, 40)
	_hire(sim, shop)
	_hire(sim, watch)
	Repairs.break_down(sim, far)
	_run_until(sim, func() -> bool: return not far.broken and far.watched_on > 0, 25)
	check(not far.broken, "nobody fixed it")
	check(far.watched_on > 0, "the watch never went there")
	check(not Staff.rounds(shop).is_empty() and not Staff.rounds(watch).is_empty(), "no footsteps")
	# They catch only whom they are near enough to see.
	var man := sim.settler_by_id(sim.workers_at(watch.id)[0])
	man.pos = far.middle()
	check_eq(Discipline.guard_of(sim, far), watch, "a store with a watchman by it")
	man.pos = Vector2(watch.cell)
	check_eq(Discipline.guard_of(sim, far), null, "one with nobody near")


## One that falls in sends them back to town.
func test_staff_ruin() -> void:
	var sim := _town()
	var watch := _built(sim, Defs.WATCH_HOUSE, 9)
	_hire(sim, watch)
	var id := sim.workers_at(watch.id)[0]
	Repairs.break_down(sim, watch)
	check_eq(sim.settler_by_id(id).site, watch.id, "where one of them belongs while it is broken")
	Repairs.fall_in(sim, watch)
	check(sim.settler_by_id(id).site != watch.id and sim.settler_by_id(id).home != watch.id, "they stay in a ruin")
