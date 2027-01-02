extends "res://tests/test_cards.gd"
## A watch house, a workshop and a sick house, whose people the game counts out by the work there is.

const Crime := preload("res://scripts/sim/crime.gd")
const Needs := preload("res://scripts/sim/needs.gd")
const Repairs := preload("res://scripts/sim/repairs.gd")
const Shifts := preload("res://scripts/sim/shifts.gd")
const Trails := preload("res://scripts/sim/trails.gd")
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


func _count(sim: Colony, place: Building) -> int:
	return sim.workers_at(place.id).size()


## They come by themselves, as many as there is work for, and some go when there is less.
func test_staff_as_many_as_it_takes() -> void:
	var sim := _town()
	var shop := _built(sim, Defs.WORKSHOP, 8)
	var watch := _built(sim, Defs.WATCH_HOUSE, 12)
	_run(sim, 2)
	check_eq([_count(sim, shop), _count(sim, watch)], [1, 1], "in a small town")
	check(not Staff.is_overrun(sim, shop) and not Staff.is_overrun(sim, watch), "too much for them")
	for i in 30:
		var home := _fake(sim, Defs.BUNKHOUSE, i)
		home.inspect_every = 20
	check_eq(Staff.wanted(sim, shop), 3, "for thirty buildings, every twenty days")
	for i in 5:
		_fake(sim, Defs.STOREHOUSE, 40 + i).add(B.Good.FOOD, 10)
	check_eq(Staff.wanted(sim, watch), 3, "for six stores")
	_run(sim, 1)
	check_eq(_count(sim, watch), 3, "on watch")
	check(sim.workers_at(watch.id).all(func(id: int) -> bool: return not sim.settler_by_id(id).is_woman), "women on watch")
	for home in sim.buildings:
		home.inspect_every = 10
	check(Staff.is_overrun(sim, shop) or Staff.wanted(sim, shop) == 4, "every ten days takes only %d" % Staff.wanted(sim, shop))
	for i in 10:
		_fake(sim, Defs.BUNKHOUSE, 60 + i).inspect_every = 10
	check(Staff.is_overrun(sim, shop), "nothing is too much for one workshop")
	var second := _built(sim, Defs.WORKSHOP, 21)  # Closer to all of those.
	check(not Staff.is_overrun(sim, shop) and Staff.is_overrun(sim, second), "the clock isn't over the one that is behind")
	var both := Staff.served(sim, shop).size() + Staff.served(sim, second).size()
	check_eq(both, Repairs.looked_after(sim).size(), "looked after by one or the other")
	var loaded := Colony.new()
	loaded.from_dict(JSON.parse_string(sim.to_json()))
	check(loaded.to_json() == sim.to_json(), "not the same after loading")
	check_eq(sim.apply_command({"type": "open_place", "id": watch.id, "on": false}), "", "closing it")
	check_eq(_count(sim, watch), 0, "after closing it")


## Something that only counts, and takes no room.
func _fake(sim: Colony, kind: String, i: int) -> Building:
	var made := Building.new()
	made.id = 900 + i
	made.kind = kind
	made.cell = sim.map.landing + sim.map.inland() * 20
	made.done = true
	made.built_on = sim.day()
	made.inspected_on = sim.day()
	sim.buildings.append(made)
	sim.revision += 1
	return made


## Nurses come for those who lie there.
func test_staff_nurses() -> void:
	var sim := _town()
	var ward := _built(sim, Defs.SICK_HOUSE, 8)
	_run(sim, 1)
	check(_count(sim, ward) == 0 and not Crews.needs_people(sim, ward), "somebody nurses nobody")
	for i in 5:
		var one := sim.settlers[i]
		one.sick = 20
		one.task = Settler.Task.VISIT
		one.seeks = Needs.Need.CARE
		one.to_id = ward.id
	sim.revision += 1
	check_eq(Staff.wanted(sim, ward), 2, "for five")


## They work shifts like anyone, and others take their places.
func test_staff_shifts() -> void:
	var sim := _town()
	_built(sim, Defs.COOK_FIRE, 5)
	var watch := _built(sim, Defs.WATCH_HOUSE, 9)
	sim.needs_off = false
	var who: Dictionary[int, bool] = {}
	var empty := 0
	for i in 20 * B.TICKS_PER_DAY:
		sim.tick()
		if i > 2 * B.TICKS_PER_DAY:
			empty += int(_count(sim, watch) == 0)
		for id in sim.workers_at(watch.id):
			who[id] = true
	print("  %d people, and nobody for %d of 18 days" % [who.size(), empty / B.TICKS_PER_DAY])
	check(who.size() >= 3, "only %d ever worked there" % who.size())
	check(empty < 4 * B.TICKS_PER_DAY, "it stood empty for %d ticks" % empty)


## Carpenters go to a building however far off it is, and watchmen round all the stores.
func test_staff_goes_anywhere() -> void:
	var sim := _town()
	_built(sim, Defs.WORKSHOP, 6)
	var watch := _built(sim, Defs.WATCH_HOUSE, 9)
	var far := _built(sim, Defs.STOREHOUSE, 26)
	far.add(B.Good.FOOD, 40)
	Repairs.break_down(sim, far)
	_run_until(sim, func() -> bool: return not far.broken and far.watched_on > 0, 25)
	check(not far.broken, "nobody fixed it")
	check(far.watched_on > 0, "the watch never went there")
	check(_count(sim, watch) > 0, "nobody is on watch")
	# They catch only whom they are near enough to see.
	var man := sim.settler_by_id(sim.workers_at(watch.id)[0])
	man.pos = far.middle()
	check_eq(Discipline.guard_of(sim, far), watch, "a store with a watchman by it")
	man.pos = Vector2(watch.cell)
	check_eq(Discipline.guard_of(sim, far), null, "one with nobody near")


## A shift starts at the building, and walking uses it up, so nobody sets out for what they couldn't get to. But what has broken
## down is fixed, however far off it is.
func test_staff_walking_takes_time() -> void:
	var sim := _town()
	_built(sim, Defs.COOK_FIRE, 5)
	sim.needs_off = false
	var shop := _built(sim, Defs.WORKSHOP, 7)
	var far := _built(sim, Defs.BUNKHOUSE, 62)
	far.inspected_on = -50
	_run_until(sim, func() -> bool: return _count(sim, shop) > 0, 5)
	var one := sim.settler_by_id(sim.workers_at(shop.id)[0])
	_run_until(sim, func() -> bool: return one.reported and one.task != Settler.Task.REPORT, 4)
	check(shop.rect().grow(2).has_point(one.cell()), "their shift didn't start at the workshop")
	one.shift = 3 * B.TICKS_PER_DAY
	check(not Staff.has_time(sim, one, far), "there is time to walk for five days")
	check(Staff.has_time(sim, one, sim.buildings[0]), "there is no time for what is close")
	_run(sim, 12)
	check(far.inspected_on < 0, "somebody inspected it")
	Repairs.break_down(sim, far)
	_run_until(sim, func() -> bool: return not far.broken, 40)
	check(not far.broken, "nobody fixed it")


## The walks that the player sees.
func test_staff_trails() -> void:
	var sim := _town()
	var shop := _built(sim, Defs.WORKSHOP, 8)
	for cells: int in [14, 20, 26, 50]:
		_built(sim, Defs.BUNKHOUSE, cells)
	var all := Trails.of(sim, shop)
	var trips: Array[float] = all["trips"]
	check_eq(trips.size(), Staff.served(sim, shop).size(), "a walk to each")
	check(trips.max() > Staff.TOO_FAR and trips.min() < Staff.NEAR, "they take from %.1f to %.1f days" % [trips.min(), trips.max()])
	check_eq(Trails.sum_up(trips, Defs.WORKSHOP)["far"], 1, "too far")
	var days: Dictionary[Vector2i, float] = all["days"]
	for cell in days:
		check(sim.map.is_walkable(cell), "a walk through %s" % cell)
	var second := _built(sim, Defs.WORKSHOP, 44)
	check(Trails.of(sim, shop)["trips"].size() < trips.size(), "a second one takes nothing off the first")
	check(Trails.of(sim, second)["trips"].max() < Staff.TOO_FAR, "the far one is still too far")
	# The sick take twice as long to walk as far.
	var tent := _built(sim, Defs.SICK_TENT, 32)
	check(Trails.of(sim, tent)["trips"].size() >= 4, "no walks to a sick tent")


## What is still being built counts for where to put one, but nobody is sent there yet.
func test_staff_trails_to_sites() -> void:
	var sim := _town()
	_built(sim, Defs.BUNKHOUSE, 14)
	for kind: String in [Defs.WORKSHOP, Defs.WATCH_HOUSE, Defs.SICK_TENT]:
		var plan := Building.new()
		plan.kind = kind
		plan.cell = sim.map.landing + sim.map.inland() * 8
		var before: int = Trails.of(sim, plan)["trips"].size()
		var site := _place(sim, sim.map.landing + sim.map.inland() * 20, Defs.STOREHOUSE if kind == Defs.WATCH_HOUSE else Defs.BUNKHOUSE)
		check(not site.done, "it stands already")
		check_eq(Trails.of(sim, plan)["trips"].size(), before + 1, "walks from a %s, with one to a site" % kind)
		check(kind == Defs.SICK_TENT or not Staff.served(sim, plan).has(site), "a %s looks after a site" % kind)
		var second := _place(sim, sim.map.landing + sim.map.inland() * 24, kind)
		check_eq(Staff.will_serve(sim, plan).has(site) if kind != Defs.SICK_TENT else Trails.of(sim, plan)["trips"].size() > before, false, "one being built closer by doesn't take it")
		sim.buildings.erase(site)
		sim.buildings.erase(second)
		sim.revision += 1


## One that breaks down sends them back to town.
func test_staff_ruin() -> void:
	var sim := _town()
	var watch := _built(sim, Defs.WATCH_HOUSE, 9)
	_run(sim, 1)
	check(_count(sim, watch) > 0, "nobody came")
	Repairs.break_down(sim, watch)
	check_eq(_count(sim, watch), 0, "while it is broken")
	Repairs.fall_in(sim, watch)
	check_eq(_count(sim, watch), 0, "in a ruin")


## Cooks walk to the closest food, lumber and water.
func test_staff_trails_of_cooks() -> void:
	var sim := _town()
	var fire := _built(sim, Defs.COOK_FIRE, 20)
	var before := Trails.of(sim, fire)["trips"].max() as float
	var store := _built(sim, Defs.STOREHOUSE, 26)
	store.add(B.Good.FOOD, 20)
	var walks := Trails.of(sim, fire)
	check_eq(walks["trips"].size(), 3, "walks to food, lumber and water")
	check(Kitchens.fetches_from(sim, fire).has(store.rect()), "they pass by the closest food")
	check(walks["trips"].min() < before, "a storehouse near makes no walk shorter")
